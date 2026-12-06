/**
 * Fast string-based declaration scanner.
 * Replaces ts.createSourceFile() + AST walk with direct string scanning.
 * Produces the same Declaration[] shape that the processor expects.
 */
import type { Declaration } from '../types'
import type { SyntaxToken } from '../module-references'
import { projectBindingPattern } from '../binding-patterns'
import { functionCount } from '../call-signatures'
import { attachComputedKeyConstants } from '../computed-keys'
import { collectDeclarationValueReferences, isExternalModuleSource } from '../declaration-references'
import { attachEnumBodies, lowerEnumBody } from '../enum-declarations'
import { attachFunctionProperties } from '../function-properties'
import { createInitializerTypeReader } from '../initializer-type-spans'
import { canStartJsx, createJsxTagReader, isIdentChar, isIdentStart, isRegexStart as isRegexStartAt, skipRegexLiteral } from '../lexical'
import { decodeStringLiteral, parseImportEquals, scanModuleReferences, sourceSyntaxTokens, tokenizeDeclarationSyntax } from '../module-references'
import { isBigIntLiteral } from '../numeric-literals'
import { defaultedObjectBinding, defaultedObjectBindingParameter, normalizeDefaultParameterOrder } from '../parameters'
import { extractAllImportedItems } from '../processor/imports'
import { classFieldDefaultDoc, extractSatisfiesType, indentNestedType, inferCallType, inferFunctionBodyReturnType, inferFunctionType, inferGeneratorBodyReturnType, inferNarrowType, inferNewExpressionType, isFunctionExpression, isNumericLiteral, isRegexLiteral, isValidTopLevelTypeTail, leadingSourceComments, numericLiteralType, stripTrailingAsConst } from '../processor/type-inference'
import { createReturnTypeScope } from '../return-type-scope'
import { inferDeclarationCallTypes, inferDeclarationValueAliases } from '../value-inference'

// Character codes for fast comparison
const CH_SPACE = 32
const CH_TAB = 9
const CH_LF = 10
const CH_CR = 13
const CH_SLASH = 47
const CH_STAR = 42
const CH_SQUOTE = 39
const CH_DQUOTE = 34
const CH_BACKTICK = 96
const CH_BACKSLASH = 92
const CH_LBRACE = 123
const CH_RBRACE = 125
const CH_LPAREN = 40
const CH_RPAREN = 41
const CH_LBRACKET = 91
const CH_RBRACKET = 93
const CH_LANGLE = 60
const CH_RANGLE = 62
const CH_SEMI = 59
const CH_COLON = 58
const CH_EQUAL = 61
const CH_COMMA = 44

const scannedExternalModuleFacts = new WeakMap<Declaration[], boolean>()

/** Retrieve the external-module flag established while scanning `declarations`. */
export function getScannedExternalModule(declarations: Declaration[]): boolean | undefined {
  return scannedExternalModuleFacts.get(declarations)
}
const CH_DOT = 46
const CH_QUESTION = 63
const CH_HASH = 35
const CH_AT = 64
const CH_DOLLAR = 36

function isWhitespace(ch: number): boolean {
  return ch === CH_SPACE || ch === CH_TAB || ch === CH_LF || ch === CH_CR
}

/** A template literal with no substitutions, which tsc types as a string literal. */
function isPlainTemplateLiteral(text: string): boolean {
  if (text.length < 2 || text[0] !== '`' || text.at(-1) !== '`') return false
  for (let i = 1; i < text.length - 1; i++) {
    const char = text[i]
    if (char === '\\') { i++; continue }
    if (char === '`' || (char === '$' && text[i + 1] === '{')) return false
  }
  return true
}

/**
 * A string, substitution-free template, number, bigint or boolean literal:
 * the initializers whose `readonly` field tsc types as the literal itself.
 */
function isPrimitiveLiteralText(value: string): boolean {
  const text = value.trim()
  if (text === 'true' || text === 'false') return true
  if (isNumericLiteral(text) || isBigIntLiteral(text) || isPlainTemplateLiteral(text)) return true
  const quote = text[0]
  if ((quote !== '\'' && quote !== '"') || text.length < 2 || text.at(-1) !== quote) return false
  for (let i = 1; i < text.length - 1; i++) {
    const char = text[i]
    if (char === '\\') { i++; continue }
    if (char === quote) return false
  }
  return true
}

function isEntityNameText(value: string): boolean {
  let expectsStart = true
  for (let i = 0; i < value.length; i++) {
    const char = value.charCodeAt(i)
    if (char === CH_DOT) {
      if (expectsStart) return false
      expectsStart = true
    }
    else if (expectsStart) {
      if (!isIdentStart(char)) return false
      expectsStart = false
    }
    else if (!isIdentChar(char)) return false
  }
  return value.length > 0 && !expectsStart
}

/** Return the first index after a quoted initializer value. */
function findQuotedValueEnd(value: string, start: number, quote: number): number {
  let index = start + 1
  while (index < value.length) {
    const char = value.charCodeAt(index)
    if (char === CH_BACKSLASH) {
      index += 2
      continue
    }
    index++
    if (char === quote) break
  }
  return index
}

/** Check whether an annotation benefits from initializer-derived documentation. */
function isBroadAnnotation(type: string): boolean {
  if (type === 'any' || type === 'object' || type === 'unknown') return true
  if (type.startsWith('Record<') || type.startsWith('Array<')) return true
  return type.charCodeAt(0) === CH_LBRACE && type.includes('[') && type.includes(']:')
}

// Constructor parameter modifiers (hoisted to avoid per-call allocation)
const PARAM_MODIFIERS = ['public', 'protected', 'private', 'readonly', 'override'] as const

/**
 * Select the declaration scanner explicitly from the configured generation mode.
 * Kept for backwards compatibility with callers that pass a boolean mode flag.
 */
export function scanDeclarations(_source: string, _filename: string | undefined, _keepComments: boolean = true, _isolatedDeclarations: boolean = false): Declaration[] {
  return _isolatedDeclarations
    ? scanIsolatedDeclarations(_source, _filename, _keepComments)
    : scanSemanticDeclarations(_source, _filename, _keepComments)
}

/**
 * Scan an isolated-declarations source file.
 *
 * Explicit annotations are authoritative in this mode, so initializer values are
 * skipped instead of being parsed or used to narrow the public declaration type.
 */
export function scanIsolatedDeclarations(source: string, filename: string | undefined, keepComments: boolean = true): Declaration[] {
  return scanDeclarationsInternal(source, filename, keepComments, true)
}

/**
 * Scan a regular TypeScript source file and retain values needed by type inference.
 */
export function scanSemanticDeclarations(source: string, filename: string | undefined, keepComments: boolean = true, importedFunctions?: ReadonlySet<string>): Declaration[] {
  return scanDeclarationsInternal(source, filename, keepComments, false, false, importedFunctions)
}

/** Ambient block members bind implicitly; retain them without public-root pruning. */
export function scanAmbientDeclarationMembers(source: string, filename: string | undefined, keepComments = true): Declaration[] {
  return scanDeclarationsInternal(source, filename, keepComments, true, true)
}

/** Scan TypeScript source code without constructing a TypeScript AST. */
function scanDeclarationsInternal(_source: string, _filename: string | undefined, _keepComments: boolean, _isolatedDeclarations: boolean, retainAmbientMembers = false, importedFunctions?: ReadonlySet<string>): Declaration[] {
  const source = _source
  const keepComments = _keepComments
  const isolatedDeclarations = _isolatedDeclarations
  const len = source.length
  const readJsxTag = createJsxTagReader(source)
  const externalModule = isExternalModuleSource(source)
  const declarations: Declaration[] = []
  const nonExportedTypes = new Map<string, Declaration>()
  const privateTypeGroups = new Map<string, Declaration[]>()
  function retainNonExportedType(name: string, declaration: Declaration): void {
    const typeOnly = declaration.kind === 'interface' || declaration.kind === 'type'
    if (typeOnly) {
      const group = privateTypeGroups.get(name)
      if (group) group.push(declaration)
      else privateTypeGroups.set(name, [declaration])
    }
    const previous = nonExportedTypes.get(name)
    if (!typeOnly || !previous || previous.kind !== 'variable' && previous.kind !== 'function') nonExportedTypes.set(name, declaration)
  }
  const nonExportedFunctionGroups = new Map<string, Declaration[]>()
  const functionBodies = new Set<Declaration>()
  let pos = 0
  let readInitializerType: ReturnType<typeof createInitializerTypeReader> | undefined
  let classHelperCounter = 0
  const classFrames: Array<{ name: string, fields: Map<string, string>, pending: Array<() => void>, isStatic: boolean }> = []
  type ConstructorBinding = 'class' | 'value' | 'namespace'
  interface ConstructorNamespace { path: string, bindings: Map<string, ConstructorBinding>, exports: Set<string>, annotatedValues: Set<string>, ambient: boolean }
  const constructorNamespaces: ConstructorNamespace[] = []
  const activeConstructorNamespaces: ConstructorNamespace[] = []
  const constructorFields: Array<{ marker: string, initializer: string, classes: string[], namespaces: ConstructorNamespace[], binding: boolean }> = []
  let occupiedConstructorMarkers: Set<string> | undefined

  function deferClassInitializer(initializer: string, binding = false): string {
    let marker = `__dtsx_constructor_field_${constructorFields.length}__`
    if (occupiedConstructorMarkers === undefined) {
      occupiedConstructorMarkers = source.includes('__dtsx_constructor_field_')
        ? new Set(sourceSyntaxTokens(source).filter(token => token.kind === 'word').map(token => source.slice(token.start, token.end)).filter(name => name.startsWith('__dtsx_constructor_field_')))
        : new Set()
    }
    while (occupiedConstructorMarkers.has(marker)) marker += '_'
    constructorFields.push({ marker, initializer, classes: classFrames.map(frame => frame.name), namespaces: [...activeConstructorNamespaces], binding })
    return marker
  }

  function knownExpressionType(value: string): string | undefined {
    const field = /^this\.([\w$]+)$/.exec(value)
    if (field) {
      const frame = classFrames.at(-1)
      return frame?.fields.get(`${frame.isStatic ? 'static:' : ''}${field[1]}`)
    }
    const call = /^([\w$]+)\s*\(/.exec(value)
    if (!call || !value.endsWith(')')) return undefined
    const tokens = tokenizeDeclarationSyntax(value)
    let depth = 0
    for (let index = 1; index < tokens.length; index++) {
      const text = value.slice(tokens[index].start, tokens[index].end)
      if (text === '(') depth++
      else if (text === ')' && --depth === 0 && index !== tokens.length - 1) return undefined
    }
    const candidates = [...declarations, ...nonExportedTypes.values()].filter(item => item.kind === 'function' && item.name === call[1])
    if (candidates.length !== 1 || candidates[0].generics || functionCount(source, call[1]) !== 1) return undefined
    return candidates[0].returnType
  }

  function stripBalancedOuterParens(expression: string): string {
    let v = expression.trim()
    while (v.length >= 2 && v.charCodeAt(0) === 40 /* ( */ && v.charCodeAt(v.length - 1) === 41 /* ) */) {
      let depth = 0
      let balanced = true
      for (let i = 0; i < v.length - 1; i++) {
        const c = v.charCodeAt(i)
        if (c === 39 || c === 34 || c === 96) {
          i++
          while (i < v.length - 1) {
            if (v.charCodeAt(i) === 92) { i += 2; continue }
            if (v.charCodeAt(i) === c) break
            i++
          }
          continue
        }
        if (c === 40) depth++
        else if (c === 41) {
          depth--
          if (depth === 0) { balanced = false; break }
        }
      }
      if (!balanced) break
      v = v.slice(1, -1).trim()
    }
    return v
  }

  function scopedClassExpression(expression: string): string | undefined {
    const value = stripBalancedOuterParens(expression)
    const known = knownExpressionType(value)
    if (known) return known
    if (!value.startsWith('class')) return undefined
    const tokens = tokenizeDeclarationSyntax(value)
    if (tokens[0]?.kind !== 'word' || value.slice(tokens[0].start, tokens[0].end) !== 'class') return undefined
    let helper: string
    do { helper = `__dtsx_class_${classHelperCounter++}` } while (source.includes(helper))
    const token = tokens[1]
    const spelling = token ? value.slice(token.start, token.end) : ''
    const named = token?.kind === 'word' && !['extends', 'implements'].includes(spelling)
    const name = named ? spelling : `${helper}_value`
    const declarationSource = named ? `export ${value}` : `export class ${name} ${value.slice(5)}`
    const members = scanSemanticDeclarations(declarationSource, _filename, keepComments)
    const classDeclaration = members.find(item => item.kind === 'class')
    if (!classDeclaration) throw new Error('Cannot extract the class expression declaration')
    const tail = tokenizeDeclarationSyntax(declarationSource.slice(classDeclaration.end ?? declarationSource.length))
    if (tail.some(token => declarationSource.slice((classDeclaration.end ?? 0) + token.start, (classDeclaration.end ?? 0) + token.end) !== ';')) return undefined
    const text = members.map(item => item.text.replace(/^export\s+/, '').replace(/^declare\s+/, '')).join('\n')
    retainNonExportedType(helper, { kind: 'module', name: helper, text: `declare namespace ${helper} {\n${text}\n}`, moduleForm: 'namespace', isExported: false, start: pos, end: pos })
    return `typeof ${helper}.${name}`
  }

  function scopedMemberExpression(value: string, isStatic: boolean): string | undefined {
    const field = /^this\.(#?[\w$]+)$/.exec(value)
    if (field) return classFrames.at(-1)?.fields.get(`${isStatic ? 'static:' : ''}${field[1]}`)
    return scopedClassExpression(value)
  }

  function retainPrivateFunction(declaration: Declaration): void {
    const group = nonExportedFunctionGroups.get(declaration.name)
    if (group) group.push(declaration)
    else nonExportedFunctionGroups.set(declaration.name, [declaration])
    retainNonExportedType(declaration.name, declaration)
  }

  // Skip BOM (byte order mark)
  if (pos < len && source.charCodeAt(pos) === 0xFEFF)
    pos++

  // --- Primitive scanning helpers ---

  /** Slice source[start..end) with leading/trailing whitespace trimmed — single allocation */
  function sliceTrimmed(start: number, end: number): string {
    // Fast path: if endpoints are already non-whitespace, skip trim loops
    if (start < end) {
      const f = source.charCodeAt(start)
      const l = source.charCodeAt(end - 1)
      if (f !== CH_SPACE && f !== CH_TAB && f !== CH_LF && f !== CH_CR
        && l !== CH_SPACE && l !== CH_TAB && l !== CH_LF && l !== CH_CR) {
        return source.slice(start, end)
      }
    }
    while (start < end && isWhitespace(source.charCodeAt(start))) start++
    while (end > start && isWhitespace(source.charCodeAt(end - 1))) end--
    return source.slice(start, end)
  }

  const commentLineEnd = /[\r\n]/g
  function lineCommentEnd(from: number): number {
    commentLineEnd.lastIndex = from
    return commentLineEnd.exec(source)?.index ?? len
  }

  let lastTriviaEnd = -1
  let lastTriviaHadComment = false

  function skipWhitespaceAndComments(): void {
    // Fast exit: if current char is not whitespace and not '/', nothing to skip
    if (pos >= len) return
    const first = source.charCodeAt(pos)
    if (first !== CH_SPACE && first !== CH_TAB && first !== CH_LF && first !== CH_CR && first !== CH_SLASH) return

    const start = pos
    let sawComment = false
    while (pos < len) {
      const ch = source.charCodeAt(pos)
      if (ch === CH_SPACE || ch === CH_TAB || ch === CH_LF || ch === CH_CR) {
        pos++
        continue
      }
      if (ch === CH_SLASH && pos + 1 < len) {
        const next = source.charCodeAt(pos + 1)
        if (next === CH_SLASH) {
          // Line comment: leave its line terminator for ASI
          sawComment = true
          pos = lineCommentEnd(pos + 2)
          continue
        }
        if (next === CH_STAR) {
          // Block comment — use native indexOf for speed
          sawComment = true
          const end = source.indexOf('*/', pos + 2)
          pos = end === -1 ? len : end + 2
          continue
        }
      }
      break
    }
    lastTriviaHadComment = start === lastTriviaEnd ? (lastTriviaHadComment || sawComment) : sawComment
    lastTriviaEnd = pos
  }

  /** An expression without the comments that follow its last token. */
  function withoutTrailingComments(text: string): string {
    if (text.indexOf('//') === -1 && text.indexOf('/*') === -1) return text
    let codeEnd = 0
    let i = 0
    while (i < text.length) {
      const c = text.charCodeAt(i)
      if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
        i = findQuotedValueEnd(text, i, c)
        codeEnd = i
        continue
      }
      if (c === CH_BACKSLASH) {
        i += 2
        codeEnd = Math.min(i, text.length)
        continue
      }
      if (c === CH_SLASH && text.charCodeAt(i + 1) === CH_SLASH) {
        while (i < text.length && text.charCodeAt(i) !== CH_LF && text.charCodeAt(i) !== CH_CR) i++
        continue
      }
      if (c === CH_SLASH && text.charCodeAt(i + 1) === CH_STAR) {
        const close = text.indexOf('*/', i + 2)
        i = close === -1 ? text.length : close + 2
        continue
      }
      i++
      if (c > 32) codeEnd = i
    }
    return codeEnd < text.length ? text.slice(0, codeEnd).trimEnd() : text
  }

  /** Strip trailing comments from a line, preserving leading whitespace */
  function stripTrailingComment(line: string): string {
    const lineLen = line.length
    let inString = 0 // 0=none, quote char code when in string
    let end = lineLen
    for (let i = 0; i < lineLen; i++) {
      const c = line.charCodeAt(i)
      if (inString) {
        if (c === CH_BACKSLASH) { i++; continue }
        if (c === inString) inString = 0
        continue
      }
      if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
        inString = c
        continue
      }
      if (c === CH_SLASH && i + 1 < lineLen) {
        const next = line.charCodeAt(i + 1)
        if (next === CH_SLASH) {
          // Trim trailing whitespace before //
          end = i
          while (end > 0 && (line.charCodeAt(end - 1) === CH_SPACE || line.charCodeAt(end - 1) === CH_TAB)) end--
          return line.slice(0, end)
        }
        if (next === CH_STAR) {
          // Inline /* ... */ — find closing and replace with space
          const closeIdx = line.indexOf('*/', i + 2)
          if (closeIdx !== -1) {
            line = `${line.slice(0, i)} ${line.slice(closeIdx + 2)}`
            i-- // re-scan
            continue
          }
        }
      }
    }
    // Trim trailing whitespace
    end = lineLen
    while (end > 0 && (line.charCodeAt(end - 1) === CH_SPACE || line.charCodeAt(end - 1) === CH_TAB || line.charCodeAt(end - 1) === CH_CR)) end--
    return end < lineLen ? line.slice(0, end) : line
  }

  function skipString(quote: number): void {
    pos++ // skip opening quote
    const q = quote === CH_SQUOTE ? '\'' : '"'
    while (pos < len) {
      const idx = source.indexOf(q, pos)
      if (idx === -1) { pos = len; return }
      // Check for backslash escaping — count consecutive backslashes before quote
      let bs = 0
      let p = idx - 1
      while (p >= 0 && source.charCodeAt(p) === CH_BACKSLASH) { bs++; p-- }
      if (bs % 2 === 0) {
        // Not escaped — found closing quote
        pos = idx + 1
        return
      }
      pos = idx + 1 // Escaped quote, keep searching
    }
  }

  function skipTemplateLiteral(): void {
    pos++ // skip opening backtick
    // Stack of brace depths for nested ${...} expressions. Each entry is the
    // paren depth at which that ${ was opened; when we return to that depth
    // and see a matching '}' we pop back to template-string mode.
    // We use a simple counter per ${ of how many inner { we've seen so we can
    // match them and only close the expression on the final '}'.
    const exprBraceDepths: number[] = []
    while (pos < len) {
      const ch = source.charCodeAt(pos)

      if (exprBraceDepths.length === 0) {
        // Inside raw template string portion
        if (ch === CH_BACKSLASH) {
          pos += 2
          continue
        }
        if (ch === CH_BACKTICK) {
          pos++
          return
        }
        if (ch === CH_DOLLAR && pos + 1 < len && source.charCodeAt(pos + 1) === CH_LBRACE) {
          pos += 2
          exprBraceDepths.push(0)
          continue
        }
        pos++
        continue
      }

      // Inside a ${...} expression: skip strings, templates, comments,
      // and track balanced braces so we only close on the matching '}'.
      if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
        skipString(ch)
        continue
      }
      if (ch === CH_BACKTICK) {
        skipTemplateLiteral() // nested template literal
        continue
      }
      if (ch === CH_SLASH && pos + 1 < len) {
        const next = source.charCodeAt(pos + 1)
        if (next === CH_SLASH) {
          pos = lineCommentEnd(pos + 2)
          continue
        }
        if (next === CH_STAR) {
          const end = source.indexOf('*/', pos + 2)
          pos = end === -1 ? len : end + 2
          continue
        }
        // Regex literal inside `${...}` — without this branch, `/"/g`
        // dropped the scanner into skipString('"') and consumed past
        // the substitution's closing '}', skipping subsequent declarations.
        if (isRegexStart()) {
          skipRegex()
          continue
        }
        // Division operator
        pos++
        continue
      }
      if (ch === CH_LBRACE) {
        exprBraceDepths[exprBraceDepths.length - 1]++
        pos++
        continue
      }
      if (ch === CH_RBRACE) {
        const top = exprBraceDepths[exprBraceDepths.length - 1]
        if (top === 0) {
          // End of this ${...} expression
          exprBraceDepths.pop()
          pos++
          continue
        }
        exprBraceDepths[exprBraceDepths.length - 1] = top - 1
        pos++
        continue
      }
      pos++
    }
  }

  /** Skip past a string/comment/template literal if at one */
  let skippedCommentLineBreak = false
  function skipNonCode(): boolean {
    skippedCommentLineBreak = false
    const ch = source.charCodeAt(pos)
    if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
      skipString(ch)
      return true
    }
    if (ch === CH_BACKTICK) {
      skipTemplateLiteral()
      return true
    }
    if (ch === CH_SLASH && pos + 1 < len) {
      const next = source.charCodeAt(pos + 1)
      if (next === CH_SLASH) {
        // Line comment: leave its line terminator for ASI
        pos = lineCommentEnd(pos + 2)
        lastTriviaHadComment = true
        lastTriviaEnd = pos
        return true
      }
      if (next === CH_STAR) {
        // Block comment — use native indexOf for speed
        const end = source.indexOf('*/', pos + 2)
        skippedCommentLineBreak = lineCommentEnd(pos + 2) < (end === -1 ? len : end)
        pos = end === -1 ? len : end + 2
        lastTriviaHadComment = true
        lastTriviaEnd = pos
        return true
      }
      // Check for regex literal: / not followed by / or *, preceded by non-expression char
      if (isRegexStart()) {
        skipRegex()
        return true
      }
    }
    return false
  }

  function isRegexStart(): boolean {
    return isRegexStartAt(source, pos)
  }

  function skipRegex(): void {
    pos = skipRegexLiteral(source, pos)
  }

  /** Read an identifier at current position */
  function readIdent(): string {
    const start = pos
    while (pos < len && isIdentChar(source.charCodeAt(pos))) pos++
    return source.slice(start, pos)
  }

  /** Check if the source matches a word at pos (followed by non-ident char) */
  function matchWord(word: string): boolean {
    if (pos + word.length > len)
      return false
    for (let i = 0; i < word.length; i++) {
      if (source.charCodeAt(pos + i) !== word.charCodeAt(i))
        return false
    }
    // Must be followed by non-identifier char
    if (pos + word.length < len && isIdentChar(source.charCodeAt(pos + word.length)))
      return false
    return true
  }

  /**
   * Distinguish a TS `module`/`namespace` declaration from CommonJS `module.exports = ...`
   * or a bare assignment to a variable named `module`/`namespace`.
   * Call when matchWord('module' | 'namespace') has just succeeded; pos is unchanged.
   * A real declaration is `<keyword> <ident-or-quoted-string> { ... }`.
   * Returns false if the next non-whitespace char after the keyword is `.` or `=`.
   */
  function isModuleLikeDeclaration(wordLen: number): boolean {
    let p = pos + wordLen
    while (p < len) {
      const c = source.charCodeAt(p)
      if (c === CH_SPACE || c === CH_TAB || c === CH_LF || c === CH_CR) { p++; continue }
      return c !== CH_DOT && c !== CH_EQUAL
    }
    return false
  }

  function commentEndsStatement(): boolean {
    if (!skippedCommentLineBreak) return false
    const saved = pos
    skipWhitespaceAndComments()
    const ends = pos >= len || isTopLevelKeyword() || source.charCodeAt(pos) === CH_RBRACE
    pos = saved
    return ends
  }

  /** Check if current position is at a top-level statement-starting keyword */
  function isTopLevelKeyword(): boolean {
    if (pos >= len) return false
    const ch = source.charCodeAt(pos)
    switch (ch) {
      case 101: /* e */ return matchWord('export') || matchWord('enum')
      case 105: /* i */ return matchWord('import') || matchWord('interface')
      case 102: /* f */ return matchWord('function')
      case 99: /* c */ return matchWord('class') || matchWord('const')
      case 116: /* t */ return matchWord('type')
      case 108: /* l */ return matchWord('let')
      case 118: /* v */ return matchWord('var')
      case 100: /* d */ return matchWord('declare') || matchWord('default')
      case 109: /* m */ return matchWord('module')
      case 110: /* n */ return matchWord('namespace')
      case 97: /* a */ return matchWord('abstract') || matchWord('async')
      default: return false
    }
  }

  /**
   * Check for ASI boundary at top level: newline at depth 0, next non-whitespace
   * is a statement-starting keyword or EOF. Does NOT consume characters.
   */
  function checkASITopLevel(): boolean {
    const ch = source.charCodeAt(pos)
    if (ch !== CH_LF && ch !== CH_CR)
      return false
    const saved = pos
    pos++
    if (ch === CH_CR && pos < len && source.charCodeAt(pos) === CH_LF)
      pos++
    while (pos < len) {
      const c = source.charCodeAt(pos)
      if (c === CH_SPACE || c === CH_TAB || c === CH_CR || c === CH_LF) { pos++; continue }
      if (c === CH_SLASH && pos + 1 < len) {
        const next = source.charCodeAt(pos + 1)
        if (next === CH_SLASH) {
          // Skip the comment while preserving its line terminator
          pos = lineCommentEnd(pos + 2)
          continue
        }
        if (next === CH_STAR) {
          // Skip block/JSDoc comment — use native indexOf
          const end = source.indexOf('*/', pos + 2)
          pos = end === -1 ? len : end + 2
          continue
        }
      }
      break
    }
    const result = pos >= len || isTopLevelKeyword() || source.charCodeAt(pos) === CH_RBRACE
    pos = saved
    return result
  }

  /**
   * Whether what has been read so far ends mid-expression, so a newline after it
   * cannot be a statement boundary.
   *
   * ASI has two halves and looking only at the next line covers one of them:
   *
   *     export const MSG =
   *       'first part ' +
   *       'second part'
   *
   * Both newlines here follow an operator - `=` and `+` - and the next lines
   * open with a quote, which continues nothing on its own. Reading forward only,
   * the initializer ends up empty. A statement can only end where the expression
   * is complete.
   *
   * Does NOT consume characters.
   */
  function endsMidExpression(from: number): boolean {
    let i = from - 1
    while (i >= 0) {
      const c = source.charCodeAt(i)
      if (c === CH_SPACE || c === CH_TAB || c === CH_CR || c === CH_LF) { i--; continue }
      break
    }
    if (i < 0)
      return true
    const ch = source[i]
    if ('+-*/%=<>&|^!~?:,.([{'.includes(ch))
      return true
    // Inside an unclosed JSX opening tag, where the next line holds attributes:
    //     export const C = () => <List
    //       render={item => ...}
    //     />
    // The line ends on an identifier, so nothing above catches it, and the tag
    // depth tracking does not see a delta until the tag closes.
    let lineStart = i
    while (lineStart > 0 && source.charCodeAt(lineStart - 1) !== CH_LF) lineStart--
    const line = source.slice(lineStart, i + 1)
    const lastOpen = line.lastIndexOf('<')
    if (lastOpen !== -1 && /^<[A-Za-z]/.test(line.slice(lastOpen)) && !line.slice(lastOpen).includes('>'))
      return true
    // a trailing keyword operator: `as`, `in`, `of`, `new`, `typeof`, `extends`, ...
    let j = i
    while (j >= 0 && /[a-z]/i.test(source[j])) j--
    const word = source.slice(j + 1, i + 1)
    return ['as', 'in', 'of', 'new', 'typeof', 'keyof', 'extends', 'instanceof', 'satisfies', 'await', 'return', 'yield', 'void'].includes(word)
  }

  /**
   * Check for an ASI boundary while reading an INITIALIZER expression.
   *
   * Same problem as {@link checkASIAfterType}, one loop over: `checkASITopLevel`
   * only breaks on a top-level keyword, so
   *
   *     const number = Object.create(base) as EnhancedNumber
   *     number.int = (o) => ...
   *
   * read the assignments below as part of the initializer and emitted them into
   * the `.d.ts`. This is ordinary ASI: an expression is finished at a newline
   * unless the next line opens with something that can continue it - a member
   * access, an operator, a closing bracket, or one of the type-assertion
   * keywords. A bare identifier cannot, so it starts a new statement.
   *
   * Does NOT consume characters.
   */
  const ASI_OP_WORDS = new Set(['as', 'in', 'of', 'new', 'typeof', 'keyof', 'extends', 'instanceof', 'satisfies', 'await', 'return', 'yield', 'void'])
  // Contextual keywords that only operate BETWEEN two operands. Anywhere else -
  // after an operator, a `.`, or at the start of the initializer - they are
  // ordinary identifiers that end an operand: in `x && as` the `as` is a
  // variable, so a line ending there is a finished expression, not a type
  // assertion waiting for its type on the next line.
  const INFIX_ONLY_WORDS = new Set(['as', 'satisfies', 'of'])

  /** Does the token at `index` finish an operand? */
  function tokenEndsOperand(text: string, tokens: SyntaxToken[], index: number): boolean {
    if (index < 0) return false
    const token = tokens[index]
    if (token.kind === 'quoted' || token.kind === 'literal') return true
    if (token.kind === 'word') return !wordContinuesExpression(text, tokens, index)
    const value = text.slice(token.start, token.end)
    if (value === ')' || value === ']' || value === '}' || (value >= '0' && value <= '9')) return true
    // A postfix non-null assertion follows an operand; a prefix `!` starts one.
    if (value === '!') return tokenEndsOperand(text, tokens, index - 1)
    return false
  }

  /** Is the word token at `index` an operator that needs an operand after it? */
  function wordContinuesExpression(text: string, tokens: SyntaxToken[], index: number): boolean {
    const word = text.slice(tokens[index].start, tokens[index].end)
    if (!ASI_OP_WORDS.has(word)) return false
    return !INFIX_ONLY_WORDS.has(word) || tokenEndsOperand(text, tokens, index - 1)
  }

  function checkASIAfterInitializer(initializerStart: number, completeOperandEnd?: number): boolean {
    const ch = source.charCodeAt(pos)
    if (ch !== CH_LF && ch !== CH_CR && !(ch === CH_SLASH && (source[pos + 1] === '/' || source[pos + 1] === '*')))
      return false

    // Fast path: scan forward across trivia/comments to check for line break
    // and continuation token, then inspect the preceding character without
    // forcing whole-file tokenization (`sourceSyntaxTokens`).
    let look = pos
    let lineBreak = false
    while (look < len) {
      const c = source.charCodeAt(look)
      if (c === CH_LF || c === CH_CR) { lineBreak = true; look++ }
      else if (c === CH_SPACE || c === CH_TAB) { look++ }
      else if (c === CH_SLASH && source.charCodeAt(look + 1) === CH_SLASH) {
        const nl = source.indexOf('\n', look + 2)
        look = nl === -1 ? len : nl
      }
      else if (c === CH_SLASH && source.charCodeAt(look + 1) === CH_STAR) {
        const close = source.indexOf('*/', look + 2)
        const end = close === -1 ? len : close + 2
        if (!lineBreak && (source.indexOf('\n', look + 2) !== -1 && source.indexOf('\n', look + 2) < end)) lineBreak = true
        look = end
      }
      else break
    }
    if (!lineBreak) return false

    if (look < len) {
      const nc = source[look]
      if ('.?:)]},+-*/%<>=&|^`(['.includes(nc)) return false
      if (nc === 'a' && source.startsWith('as', look) && (look + 2 >= len || !isIdentChar(source.charCodeAt(look + 2)))) return false
      if (nc === 's' && source.startsWith('satisfies', look) && (look + 9 >= len || !isIdentChar(source.charCodeAt(look + 9)))) return false
      if (nc === 'i' && ((source.startsWith('instanceof', look) && (look + 10 >= len || !isIdentChar(source.charCodeAt(look + 10))))
        || (source.startsWith('in', look) && (look + 2 >= len || !isIdentChar(source.charCodeAt(look + 2)))))) return false
    }

    // Local lookbehind when no comments/slashes interfere on the current line.
    let end = pos
    while (end > initializerStart && source.charCodeAt(end - 1) <= 32) end--
    if (end === initializerStart) return false
    const lastCh = source.charCodeAt(end - 1)
    const lineStart = Math.max(initializerStart, source.lastIndexOf('\n', end - 1) + 1)
    const mayHaveComment = lastCh === CH_SLASH || source.indexOf('//', lineStart) !== -1 && source.indexOf('//', lineStart) < end
    if (!mayHaveComment) {
      if (completeOperandEnd !== undefined && end === completeOperandEnd) return true
      if (lastCh === CH_SQUOTE || lastCh === CH_DQUOTE || lastCh === CH_BACKTICK || lastCh === CH_RBRACE || lastCh === CH_RBRACKET || lastCh === CH_RPAREN || (lastCh >= 48 && lastCh <= 57)) return true
      if (isIdentChar(lastCh)) {
        let wordStart = end - 1
        while (wordStart > initializerStart && isIdentChar(source.charCodeAt(wordStart - 1))) wordStart--
        const word = source.slice(wordStart, end)
        // Whether `as`/`satisfies`/`of` operate depends on the token before
        // them, which may sit on an earlier line; the tokenized path decides.
        if (!INFIX_ONLY_WORDS.has(word))
          return !ASI_OP_WORDS.has(word)
      }
      if (lastCh === 33 /* ! */) {
        let p = end - 1
        while (p > initializerStart && (source.charCodeAt(p - 1) <= 32 || source.charCodeAt(p - 1) === 33)) p--
        if (p === initializerStart) return false
        const prev = source.charCodeAt(p - 1)
        if (prev === CH_RPAREN || prev === CH_RBRACKET || prev === CH_RBRACE || prev === CH_SQUOTE || prev === CH_DQUOTE || prev === CH_BACKTICK || (prev >= 48 && prev <= 57)) return true
        if (isIdentChar(prev)) {
          let ws = p - 1
          while (ws > initializerStart && isIdentChar(source.charCodeAt(ws - 1))) ws--
          const word = source.slice(ws, p)
          if (!INFIX_ONLY_WORDS.has(word))
            return !ASI_OP_WORDS.has(word)
        }
        else {
          return false
        }
      }
      if (lastCh === CH_RANGLE && end - 2 >= initializerStart && source.charCodeAt(end - 2) === CH_SLASH) return true
      if (lastCh !== CH_RANGLE && '+-*/%=<&|^~?:,.([{'.includes(source[end - 1])) return false
    }

    // Fallback: tokenize only the current initializer slice rather than the whole file.
    const slice = source.slice(initializerStart, pos)
    const sliceTokens = tokenizeDeclarationSyntax(slice)
    const lastTok = sliceTokens[sliceTokens.length - 1]
    if (!lastTok) return false
    const last = slice.slice(lastTok.start, lastTok.end)
    if (initializerStart + lastTok.end !== completeOperandEnd && lastTok.kind === 'punctuation') {
      if (last === '!') {
        if (!tokenEndsOperand(slice, sliceTokens, sliceTokens.length - 2)) return false
      }
      else if ('+-*/%=<>&|^~?:,.([{'.includes(last)) {
        return false
      }
    }
    if (lastTok.kind === 'word' && wordContinuesExpression(slice, sliceTokens, sliceTokens.length - 1)) return false
    return true
  }

  /**
   * Check for an ASI boundary while reading a TYPE annotation.
   *
   * Stricter than {@link checkASITopLevel}, which only breaks on a top-level
   * keyword. A type is finished at a newline unless what follows can actually
   * continue one - `|`, `&`, a conditional's `extends`/`?`/`:`, an index or
   * array `[`, or a qualified name's `.`. Anything else on the next line is the
   * next statement.
   *
   * Without this, an uninitialized `export let x: (s: string) => string` with no
   * trailing semicolon - the house style everywhere here - swallowed whatever
   * followed it and emitted that statement into the `.d.ts`, where TypeScript
   * rejects it with TS1036 "Statements are not allowed in ambient contexts".
   *
   * Does NOT consume characters.
   */
  function checkASIAfterType(): boolean {
    const ch = source.charCodeAt(pos)
    if (ch !== CH_LF && ch !== CH_CR)
      return false
    if (endsMidExpression(pos))
      return false
    const saved = pos
    pos++
    while (pos < len) {
      const c = source.charCodeAt(pos)
      if (c === CH_SPACE || c === CH_TAB || c === CH_CR || c === CH_LF) { pos++; continue }
      if (c === CH_SLASH && pos + 1 < len) {
        const next = source.charCodeAt(pos + 1)
        if (next === CH_SLASH) {
          pos = lineCommentEnd(pos + 2)
          continue
        }
        if (next === CH_STAR) {
          const end = source.indexOf('*/', pos + 2)
          pos = end === -1 ? len : end + 2
          continue
        }
      }
      break
    }
    const c = pos < len ? source[pos] : ''
    const continuesType = c === '|' || c === '&' || c === '[' || c === '.'
      || c === '?' || c === ':' || c === '>' || c === ')' || c === ','
      || matchWord('extends')
    pos = saved
    return !continuesType
  }

  /**
   * Check for ASI boundary in class member context: newline followed by a
   * member-starting token (not a type continuation like | or &).
   * Does NOT consume characters.
   */
  function checkASIMember(): boolean {
    const ch = source.charCodeAt(pos)
    if (ch !== CH_LF && ch !== CH_CR)
      return false
    const saved = pos
    pos++
    if (ch === CH_CR && pos < len && source.charCodeAt(pos) === CH_LF)
      pos++
    while (pos < len) {
      const c = source.charCodeAt(pos)
      if (c === CH_SPACE || c === CH_TAB || c === CH_CR || c === CH_LF) { pos++; continue }
      if (c === CH_SLASH && pos + 1 < len && source.charCodeAt(pos + 1) === CH_SLASH) {
        // Skip the comment while preserving its line terminator
        pos = lineCommentEnd(pos + 2)
        continue
      }
      break
    }
    if (pos >= len) { pos = saved; return true }
    const nc = source.charCodeAt(pos)
    // Type continuation operators — NOT end of member
    // `:` is the back half of a conditional/ternary (`?` is already listed); without it,
    // multi-branch conditional return types get truncated mid-type.
    if (nc === 124 /* | */ || nc === 38 /* & */ || nc === CH_DOT || nc === CH_QUESTION || nc === CH_COLON) {
      pos = saved; return false
    }
    // Type continuation keywords
    if (matchWord('extends') || matchWord('keyof') || matchWord('typeof')
      || matchWord('infer') || matchWord('is') || matchWord('as') || matchWord('in')) {
      pos = saved; return false
    }
    // End of class body or new member
    pos = saved
    return true
  }

  // Regex to jump to next delimiter — skips identifiers/operators/numbers in native code
  const BRACE_DELIM_RE = /[{}'"`\/]/g
  const PAREN_DELIM_RE = /[()'"`\/]/g
  const BRACKET_DELIM_RE = /[[\]'"`\/]/g
  const ANGLE_DELIM_RE = /[<>'"`\/]/g

  /** Find matching closing brace, paren, or bracket, respecting nesting and strings/comments */
  function findMatchingClose(open: number, close: number): number {
    let depth = 1
    pos++ // skip opening

    // Select the right regex for this bracket type
    const re = open === CH_LBRACE ? BRACE_DELIM_RE
      : open === CH_LPAREN ? PAREN_DELIM_RE
      : open === CH_LBRACKET ? BRACKET_DELIM_RE
      : ANGLE_DELIM_RE

    re.lastIndex = pos
    let match
    while ((match = re.exec(source)) !== null) {
      const idx = match.index
      const ch = source.charCodeAt(idx)

      // Handle string/comment/template delimiters
      if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
        pos = idx
        skipString(ch)
        re.lastIndex = pos
        continue
      }
      if (ch === CH_BACKTICK) {
        pos = idx
        skipTemplateLiteral()
        re.lastIndex = pos
        continue
      }
      if (ch === CH_SLASH) {
        pos = idx
        if (skipNonCode()) {
          re.lastIndex = pos
          continue
        }
        // Division operator — skip it
        re.lastIndex = idx + 1
        continue
      }

      if (ch === open) {
        depth++
      }
      else if (ch === close) {
        // Don't match > that's part of => (arrow function)
        if (close === CH_RANGLE && idx > 0 && source.charCodeAt(idx - 1) === CH_EQUAL) {
          re.lastIndex = idx + 1
          continue
        }
        depth--
        if (depth === 0) {
          pos = idx + 1
          return pos
        }
      }
      re.lastIndex = idx + 1
    }
    pos = len
    return pos
  }

  /** Check if > at current pos is part of => (arrow function) */
  function isArrowGT(): boolean {
    return pos > 0 && source.charCodeAt(pos - 1) === CH_EQUAL
  }

  /** Check if = at current pos is part of => (arrow function) */
  function isArrowEq(): boolean {
    return pos + 1 < len && source.charCodeAt(pos + 1) === CH_RANGLE
  }

  /** Skip to statement end (semicolon at depth 0, matching brace, or ASI) */
  const STMT_DELIM_RE = /[<{};'"`\/\n\r()[\]]/g
  function skipToStatementEnd(stopBeforeUnmatchedBrace = false, allowBalancedBraceEnd = true): void {
    let braceDepth = 0
    let parenDepth = 0
    let bracketDepth = 0
    let jsxDepth = 0
    const terminateOnBalancedBrace = allowBalancedBraceEnd && source.charCodeAt(pos) === CH_LBRACE
    STMT_DELIM_RE.lastIndex = pos
    let match
    while ((match = STMT_DELIM_RE.exec(source)) !== null) {
      const idx = match.index
      const ch = source.charCodeAt(idx)

      if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
        pos = idx
        skipString(ch)
        STMT_DELIM_RE.lastIndex = pos
        continue
      }
      if (ch === CH_BACKTICK) {
        pos = idx
        skipTemplateLiteral()
        STMT_DELIM_RE.lastIndex = pos
        continue
      }
      if (ch === CH_SLASH) {
        // A JSX closing tag (`</Tag>` or `</>`) is not a regex literal.
        if (idx > 0 && source.charCodeAt(idx - 1) === CH_LANGLE) {
          STMT_DELIM_RE.lastIndex = idx + 1
          continue
        }
        pos = idx
        if (skipNonCode()) {
          if (braceDepth === 0 && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0 && commentEndsStatement()) return
          STMT_DELIM_RE.lastIndex = pos
          continue
        }
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }

      if (ch === CH_LANGLE) {
        const jsxDelta = (readJsxTag(idx)?.delta ?? null)
        if (jsxDelta !== null) jsxDepth = Math.max(0, jsxDepth + jsxDelta)
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }

      if (ch === CH_LPAREN) {
        parenDepth++
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_RPAREN) {
        if (parenDepth > 0) parenDepth--
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_LBRACKET) {
        bracketDepth++
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_RBRACKET) {
        if (bracketDepth > 0) bracketDepth--
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_LBRACE) {
        braceDepth++
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_RBRACE) {
        const closesNestedBrace = braceDepth > 0
        // Inside a namespace body an unmatched '}' closes the namespace, not
        // this statement: leave it for the body loop to consume.
        if (!closesNestedBrace && stopBeforeUnmatchedBrace && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0) { pos = idx; return }
        if (closesNestedBrace) braceDepth--
        if ((!closesNestedBrace || terminateOnBalancedBrace) && braceDepth === 0 && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0) { pos = idx + 1; return }
        if (closesNestedBrace && braceDepth === 0 && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0) {
          pos = idx + 1
          const afterBlock = pos
          skipWhitespaceAndComments()
          const startsDeclaration = isTopLevelKeyword()
          pos = afterBlock
          if (startsDeclaration) return
        }
        STMT_DELIM_RE.lastIndex = idx + 1
        continue
      }
      if (ch === CH_SEMI && braceDepth === 0 && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0) { pos = idx + 1; return }
      // ASI: newline at depth 0 + keyword = end of statement
      if ((ch === CH_LF || ch === CH_CR) && braceDepth === 0 && parenDepth === 0 && bracketDepth === 0 && jsxDepth === 0) {
        pos = idx
        if (checkASITopLevel()) return
      }
      STMT_DELIM_RE.lastIndex = idx + 1
    }
    pos = len
  }

  /**
   * Skip an annotated variable initializer without capturing its text.
   *
   * Isolated declarations call it for every explicitly annotated value. Safe
   * single-line literals take the direct path; complex syntax falls back to
   * the general JSX-aware statement scanner.
   */
  function skipAnnotatedVariableInitializer(): void {
    pos++ // skip =
    while (pos < len && (source.charCodeAt(pos) === CH_SPACE || source.charCodeAt(pos) === CH_TAB)) pos++

    // Common isolated-declarations output is one explicitly annotated value
    // per line. A terminated single-line literal can jump directly to its
    // semicolon without inspecting the initializer's properties/elements.
    const lineEnd = source.indexOf('\n', pos)
    const physicalEnd = lineEnd === -1 ? len : lineEnd
    const terminator = source.indexOf(';', pos)
    if (terminator !== -1 && terminator < physicalEnd) {
      let valueEnd = terminator - 1
      while (valueEnd >= pos && (source.charCodeAt(valueEnd) === CH_SPACE || source.charCodeAt(valueEnd) === CH_TAB)) valueEnd--
      const first = source.charCodeAt(pos)
      const final = source.charCodeAt(valueEnd)
      const isClosedLiteral = (first === CH_LBRACE && final === CH_RBRACE)
        || (first === CH_LBRACKET && final === CH_RBRACKET)
        || (first === CH_SQUOTE && final === CH_SQUOTE)
        || (first === CH_DQUOTE && final === CH_DQUOTE)
        || (first === CH_BACKTICK && final === CH_BACKTICK)
      if (isClosedLiteral) {
        pos = terminator + 1
        return
      }
    }

    skipToStatementEnd()
  }

  /** Return true when `using` at `pos` starts an ES2025 `using <ident>` binding on the same line. */
  function isUsingBinding(): boolean {
    let p = pos + 5
    let sawWs = false
    while (p < len) {
      const c = source.charCodeAt(p)
      if (c === CH_SPACE || c === CH_TAB) {
        sawWs = true
        p++
      }
      else if (c === CH_SLASH && source.charCodeAt(p + 1) === CH_STAR) {
        const end = source.indexOf('*/', p + 2)
        if (end === -1) return false
        const comment = source.slice(p + 2, end)
        if (comment.includes('\n') || comment.includes('\r')) return false
        sawWs = true
        p = end + 2
      }
      else break
    }
    return sawWs && p < len && isIdentStart(source.charCodeAt(p))
  }

  /** Return true when `await` at `pos` is followed on the same line by `using <ident>`. */
  function isAwaitUsingBinding(): boolean {
    let p = pos + 5
    let sawWs = false
    while (p < len) {
      const c = source.charCodeAt(p)
      if (c === CH_SPACE || c === CH_TAB) {
        sawWs = true
        p++
      }
      else if (c === CH_SLASH && source.charCodeAt(p + 1) === CH_STAR) {
        const end = source.indexOf('*/', p + 2)
        if (end === -1) return false
        const comment = source.slice(p + 2, end)
        if (comment.includes('\n') || comment.includes('\r')) return false
        sawWs = true
        p = end + 2
      }
      else break
    }
    if (!sawWs || !source.startsWith('using', p)) return false
    if (p + 5 < len && isIdentChar(source.charCodeAt(p + 5))) return false
    const saved = pos
    pos = p
    const ok = isUsingBinding()
    pos = saved
    return ok
  }

  /** Skip trailing `with { ... }` or `assert { ... }` import/export attributes. */
  function skipImportAttributes(): void {
    const saved = pos
    skipWhitespaceAndComments()
    const kwLen = matchWord('with') ? 4 : matchWord('assert') ? 6 : 0
    if (kwLen > 0) {
      pos += kwLen
      skipWhitespaceAndComments()
      if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
        findMatchingClose(CH_LBRACE, CH_RBRACE)
        return
      }
    }
    pos = saved
  }

  /**
   * Skip an export re-export: { ... } [from '...'] [with { ... }] [;]
   * pos should be at the opening {
   */
  function skipExportBraces(): void {
    findMatchingClose(CH_LBRACE, CH_RBRACE)
    // Only skip whitespace (not comments) to find 'from' — comments belong to next declaration
    while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
    if (matchWord('from')) {
      pos += 4
      while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
      if (pos < len) {
        const ch = source.charCodeAt(pos)
        if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
          skipString(ch)
          skipImportAttributes()
        }
      }
    }
    while (pos < len && (source.charCodeAt(pos) === CH_SPACE || source.charCodeAt(pos) === CH_TAB)) pos++
    if (pos < len && source.charCodeAt(pos) === CH_SEMI)
      pos++
  }

  /**
   * Skip an export star: * [as name] from '...' [with { ... }] [;]
   * pos should be at *
   */
  function skipExportStar(): void {
    pos++ // skip *
    while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
    if (matchWord('as')) {
      pos += 2
      while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
      if (pos < len && (source.charCodeAt(pos) === CH_SQUOTE || source.charCodeAt(pos) === CH_DQUOTE))
        skipString(source.charCodeAt(pos))
      else
        readIdent()
      while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
    }
    if (matchWord('from')) {
      pos += 4
      while (pos < len && isWhitespace(source.charCodeAt(pos))) pos++
      if (pos < len) {
        const ch = source.charCodeAt(pos)
        if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
          skipString(ch)
          skipImportAttributes()
        }
      }
    }
    while (pos < len && (source.charCodeAt(pos) === CH_SPACE || source.charCodeAt(pos) === CH_TAB)) pos++
    if (pos < len && source.charCodeAt(pos) === CH_SEMI)
      pos++
  }

  /**
   * Pull the module specifier out of a `…from '…'` clause.
   * Returns undefined for re-exports without a source (e.g. `export { foo }`).
   */
  function extractFromSpecifier(text: string): string | undefined {
    const fromIdx = text.indexOf('from ')
    if (fromIdx === -1) return undefined
    let qi = fromIdx + 5
    while (qi < text.length && (text.charCodeAt(qi) === 32 || text.charCodeAt(qi) === 9)) qi++
    if (qi >= text.length) return undefined
    const qch = text.charCodeAt(qi)
    if (qch !== 39 && qch !== 34) return undefined
    const qend = text.indexOf(text[qi], qi + 1)
    if (qend === -1) return undefined
    return text.slice(qi + 1, qend)
  }

  function isTripleSlashDirective(line: string): boolean {
    if (!line.startsWith('///')) return false
    const rest = line.slice(3).trimStart()
    return rest.startsWith('<reference ') || rest.startsWith('<reference\t') || rest.startsWith('<amd-')
  }

  /** Extract leading JSDoc/block/single-line comments before position */
  function extractLeadingComments(declStart: number): string[] | undefined {
    if (!keepComments || declStart === 0)
      return undefined
    if (declStart === lastTriviaEnd && !lastTriviaHadComment)
      return undefined

    // Scan backwards from declStart efficiently (no slice/split)
    let p = declStart - 1

    // Skip whitespace/newlines backwards
    while (p >= 0 && isWhitespace(source.charCodeAt(p))) p--
    if (p < 0)
      return undefined

    // Fast-fail before allocating any array or slicing: check if there's even a comment before declStart.
    if (!(p >= 1 && source.charCodeAt(p) === CH_SLASH && source.charCodeAt(p - 1) === CH_STAR)) {
      let ls0 = p
      while (ls0 > 0 && source.charCodeAt(ls0 - 1) !== CH_LF) ls0--
      while (ls0 <= p && (source.charCodeAt(ls0) === CH_SPACE || source.charCodeAt(ls0) === CH_TAB || source.charCodeAt(ls0) === CH_CR)) ls0++
      if (ls0 + 1 > p || source.charCodeAt(ls0) !== CH_SLASH || source.charCodeAt(ls0 + 1) !== CH_SLASH)
        return undefined
    }

    const comments: string[] = []
    let hasBlockComment = false

    // Scan backwards for consecutive comment blocks
    // Use push() + reverse at end (O(1) per append vs O(n) for unshift)
    while (p >= 0) {
      // Check for block comment ending with */
      if (p >= 1 && source.charCodeAt(p) === CH_SLASH && source.charCodeAt(p - 1) === CH_STAR) {
        // Find matching /* or /**
        const start = source.lastIndexOf('/*', p - 2)
        if (start >= 0) {
          comments.push(source.slice(start, p + 1))
          hasBlockComment = true
          p = start - 1
          while (p >= 0 && isWhitespace(source.charCodeAt(p))) p--
          continue
        }
        break
      }

      // Check for single-line comment(s)
      // Find start of current line
      let lineStart = p
      while (lineStart > 0 && source.charCodeAt(lineStart - 1) !== CH_LF) lineStart--
      const lineText = sliceTrimmed(lineStart, p + 1)

      if (lineText.startsWith('//')) {
        // Don't include // comments above block comments (they're section headers, not doc comments)
        // or triple-slash directives (emitted once at top of file by extractTripleSlashDirectives).
        if (hasBlockComment || isTripleSlashDirective(lineText))
          break

        // Collect consecutive single-line comments (push + reverse)
        const singleLines: string[] = [lineText]
        p = lineStart - 1
        while (p >= 0 && (source.charCodeAt(p) === CH_LF || source.charCodeAt(p) === CH_CR)) p--
        // Check for more single-line comments above
        while (p >= 0) {
          let ls = p
          while (ls > 0 && source.charCodeAt(ls - 1) !== CH_LF) ls--
          const lt = sliceTrimmed(ls, p + 1)
          if (lt.startsWith('//')) {
            if (isTripleSlashDirective(lt))
              break
            singleLines.push(lt)
            p = ls - 1
            while (p >= 0 && (source.charCodeAt(p) === CH_LF || source.charCodeAt(p) === CH_CR)) p--
          }
          else if (lt === '') {
            p = ls - 1
            while (p >= 0 && (source.charCodeAt(p) === CH_LF || source.charCodeAt(p) === CH_CR)) p--
          }
          else {
            break
          }
        }
        singleLines.reverse()
        comments.push(singleLines.join('\n'))
        continue
      }

      // Not a comment, stop
      break
    }

    if (comments.length === 0) return undefined
    comments.reverse()
    return comments
  }

  // --- High-level extraction ---

  /** Recognize a TypeScript import alias (`import Y = A.X`), distinguishing it from `import x = require(...)`. */
  function tryExtractImportAlias(stmtStart: number): Declaration | null {
    const saved = pos
    pos += 6 // skip 'import'
    skipWhitespaceAndComments()
    if (pos >= len || !isIdentStart(source.charCodeAt(pos))) {
      pos = saved
      return null
    }
    const aliasName = readIdent()
    if (!aliasName) {
      pos = saved
      return null
    }
    skipWhitespaceAndComments()
    if (pos >= len || source.charCodeAt(pos) !== CH_EQUAL) {
      pos = saved
      return null
    }
    pos++ // skip '='
    skipWhitespaceAndComments()
    if (matchWord('require') && peekAfterWord('require') === CH_LPAREN) {
      pos = saved
      return null
    }
    const targetStart = pos
    const firstPart = readIdent()
    if (!firstPart) {
      pos = saved
      return null
    }
    while (true) {
      const beforeDot = pos
      skipWhitespaceAndComments()
      if (pos < len && source.charCodeAt(pos) === CH_DOT) {
        pos++
        skipWhitespaceAndComments()
        readIdent()
      }
      else {
        pos = beforeDot
        break
      }
    }
    const target = sliceTrimmed(targetStart, pos)
    while (pos < len && (source.charCodeAt(pos) === CH_SPACE || source.charCodeAt(pos) === CH_TAB)) pos++
    if (pos < len && source.charCodeAt(pos) === CH_SEMI) pos++
    const comments = extractLeadingComments(stmtStart)
    return {
      kind: 'type',
      name: aliasName,
      text: `import ${aliasName} = ${target};`,
      isExported: false,
      leadingComments: comments,
      start: stmtStart,
      end: pos,
    }
  }

  /** Extract import statement text from current position */
  function extractImport(start: number): Declaration {
    const stmtStart = start
    // Scan to semicolon or end of statement (handle ASI - no semicolons)
    // Imports end after the module specifier string: from '...' or import '...'
    let foundQuote = false
    let bindingBraces = 0
    let importEquals: ReturnType<typeof parseImportEquals>
    while (pos < len) {
      const ch = source.charCodeAt(pos)
      if (ch === CH_SLASH && (source.charCodeAt(pos + 1) === CH_SLASH || source.charCodeAt(pos + 1) === CH_STAR)) {
        skipWhitespaceAndComments()
        continue
      }
      if (ch === CH_SEMI) { pos++; break }
      if (ch === CH_LBRACE) bindingBraces++
      else if (ch === CH_RBRACE && bindingBraces > 0) bindingBraces--
      if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
        skipString(ch)
        if (bindingBraces > 0) continue
        foundQuote = true
        const quoteEnd = pos
        skipWhitespaceAndComments()
        if (source.charCodeAt(pos) === CH_RPAREN) {
          const closeEnd = pos + 1
          importEquals = parseImportEquals(source.slice(stmtStart, closeEnd))
          pos = importEquals ? closeEnd : quoteEnd
        }
        else {
          pos = quoteEnd
          skipImportAttributes()
        }
        // After closing quote of module specifier, the import is done
        // Skip optional semicolon and stop
        while (pos < len && (source.charCodeAt(pos) === CH_SPACE || source.charCodeAt(pos) === CH_TAB)) pos++
        if (pos < len && source.charCodeAt(pos) === CH_SEMI)
          pos++
        break
      }
      if (ch === CH_LF && foundQuote)
        break // ASI after quote
      pos++
    }

    const text = sliceTrimmed(stmtStart, pos)
    const reference = scanModuleReferences(text).find(item => item.category === 'static-import')
    const tokens = tokenizeDeclarationSyntax(text)
    const isTypeOnly = importEquals?.isTypeOnly ?? reference?.isTypeOnly ?? false
    const isSideEffectImport = tokens[1]?.kind === 'quoted'
    const moduleSrc = importEquals?.source ?? reference?.specifier ?? ''

    const comments = extractLeadingComments(stmtStart)

    return {
      kind: 'import',
      name: '',
      text,
      isExported: false,
      isTypeOnly,
      isSideEffect: isSideEffectImport,
      source: moduleSrc,
      leadingComments: comments,
      start: stmtStart,
      end: pos,
    }
  }

  /**
   * Extract a brace-enclosed block as text from current position.
   * pos should be at the opening brace.
   */
  function extractBraceBlock(): string {
    const blockStart = pos
    findMatchingClose(CH_LBRACE, CH_RBRACE)
    return source.slice(blockStart, pos)
  }

  /** Clean default values from method parameters in an interface/body member line.
   *  e.g. `doSomething(config: SomeType = {}): void` -> `doSomething(config?: SomeType): void`
   *  Only processes if the line contains `= ` inside parentheses (fast bail-out). */
  function cleanMemberLineDefaults(line: string): string {
    // Quick check: does the line have a `(` and contain `=` inside parens?
    const parenOpen = line.indexOf('(')
    if (parenOpen === -1) return line
    const parenSection = line.slice(parenOpen)
    if (parenSection.indexOf('=') === -1) return line
    // Also skip if the only `=` is `=>` (arrow in return type)
    // Check if there's a real assignment `=` (not `=>`, `==`, `>=`, `<=`)
    let hasRealEqual = false
    for (let i = 0; i < parenSection.length; i++) {
      const ch = parenSection.charCodeAt(i)
      if (ch === 61 /* = */) {
        const prev = i > 0 ? parenSection.charCodeAt(i - 1) : 0
        const next = i + 1 < parenSection.length ? parenSection.charCodeAt(i + 1) : 0
        if (prev !== 61 && prev !== 33 && prev !== 60 && prev !== 62 && next !== 61 && next !== 62) {
          hasRealEqual = true
          break
        }
      }
    }
    if (!hasRealEqual) return line

    // Find the matching closing paren for the parameter list
    let depth = 0
    let parenClose = -1
    for (let i = parenOpen; i < line.length; i++) {
      const ch = line.charCodeAt(i)
      if (ch === 40 /* ( */) depth++
      else if (ch === 41 /* ) */) {
        depth--
        if (depth === 0) { parenClose = i; break }
      }
    }
    if (parenClose === -1) return line

    // Extract and rebuild the parameter list using buildDtsParams
    const rawParams = line.slice(parenOpen, parenClose + 1)
    const cleanedParams = buildDtsParams(rawParams)
    return line.slice(0, parenOpen) + cleanedParams + line.slice(parenClose + 1)
  }

  /** Strip inline comments from a brace block and normalize indentation */
  function cleanBraceBlock(raw: string): string {
    if (raw.length < 2) return raw
    // Zero-copy fast path: no comments, no semicolons, no `=` defaults, no `\r`,
    // no empty lines, and first member line has <= 2-space indent.
    if (raw.indexOf('/') === -1 && raw.indexOf(';') === -1 && raw.indexOf('=') === -1 && raw.indexOf('\r') === -1 && raw.indexOf('\n\n') === -1) {
      let needsClean = false
      const nl = raw.indexOf('\n')
      if (nl !== -1) {
        let after = nl + 1
        let indent = 0
        while (after < raw.length && (raw.charCodeAt(after) === CH_SPACE || raw.charCodeAt(after) === CH_TAB)) {
          indent++
          after++
        }
        if (after < raw.length && raw.charCodeAt(after) !== CH_LF && raw.charCodeAt(after) !== CH_RBRACE && raw.charCodeAt(after) !== CH_RBRACKET && indent > 2) {
          needsClean = true
        }
        if (!needsClean && (raw.indexOf(' \n') !== -1 || raw.indexOf('\t\n') !== -1)) {
          needsClean = true
        }
      }
      if (!needsClean) return raw
    }

    // Fast path: if no comment markers (// or /*), skip comment detection logic
    const hasComments = raw.indexOf('//') !== -1 || raw.indexOf('/*') !== -1

    // Strip standalone comment lines and inline trailing comments, preserve relative indentation
    // Pass 1: filter + compute min indent simultaneously
    const lines = raw.split('\n')
    const filtered: string[] = []
    const trimCache: string[] = [] // cache trimmed versions
    const indentCache: number[] = [] // cache indent levels
    let inBlockComment = false
    let blockCommentIndent = 0
    let minIndent = Infinity

    for (let i = 0; i < lines.length; i++) {
      const line = lines[i]

      if (hasComments) {
        let work = line
        let strippedLeadingComment = false
        let origIndent = 0
        while (origIndent < line.length && (line.charCodeAt(origIndent) === CH_SPACE || line.charCodeAt(origIndent) === CH_TAB)) origIndent++

        if (inBlockComment) {
          const closeIdx = work.indexOf('*/')
          if (closeIdx === -1) continue
          inBlockComment = false
          work = work.slice(closeIdx + 2)
          strippedLeadingComment = true
          origIndent = blockCommentIndent
        }

        // Strip any leading inline block comments on the line (e.g. `/* note */ bar: string;`).
        while (true) {
          const wt = work.trimStart()
          if (wt.startsWith('/*')) {
            const closeIdx = wt.indexOf('*/', 2)
            if (closeIdx === -1) {
              inBlockComment = true
              blockCommentIndent = origIndent
              work = ''
              break
            }
            work = wt.slice(closeIdx + 2)
            strippedLeadingComment = true
            continue
          }
          break
        }

        const trimmed = work.trim()

        // Skip standalone comment lines
        if (trimmed.length === 0) continue
        const ch0 = trimmed.charCodeAt(0)
        if (ch0 === CH_SLASH && trimmed.charCodeAt(1) === CH_SLASH) continue // //
        if (!strippedLeadingComment && ch0 === CH_STAR) continue

        // Remove trailing inline comments without regex
        let cleaned = stripTrailingComment(work)
        // Strip trailing semicolons from member lines (DTS convention for interfaces)
        if (cleaned.charCodeAt(cleaned.length - 1) === CH_SEMI)
          cleaned = cleaned.slice(0, -1)
        // Strip default values from method parameters in interface members
        cleaned = cleanMemberLineDefaults(cleaned)
        const ct = cleaned.trim()
        if (!ct) continue

        let iw = 0
        if (strippedLeadingComment) {
          iw = origIndent
          cleaned = origIndent > 0 ? `${' '.repeat(origIndent)}${ct}` : ct
        }
        else {
          while (iw < cleaned.length && isWhitespace(cleaned.charCodeAt(iw))) iw++
        }

        filtered.push(cleaned)
        trimCache.push(ct)

        if (ct !== '{' && ct !== '}') {
          if (iw < minIndent) minIndent = iw
        }
        indentCache.push(iw)
      }
      else {
        // No comments — skip comment detection and stripTrailingComment
        // Just trim trailing whitespace (what stripTrailingComment does when no comments)
        let end = line.length
        while (end > 0 && (line.charCodeAt(end - 1) === CH_SPACE || line.charCodeAt(end - 1) === CH_TAB || line.charCodeAt(end - 1) === CH_CR)) end--
        if (end === 0) continue // empty line
        let cleaned = end < line.length ? line.slice(0, end) : line
        // Strip trailing semicolons
        if (cleaned.charCodeAt(cleaned.length - 1) === CH_SEMI)
          cleaned = cleaned.slice(0, -1)
        // Strip default values from method parameters in interface members
        cleaned = cleanMemberLineDefaults(cleaned)
        const ct = cleaned.trim()
        if (!ct) continue

        filtered.push(cleaned)
        trimCache.push(ct)

        let iw = 0
        while (iw < cleaned.length && isWhitespace(cleaned.charCodeAt(iw))) iw++
        if (ct !== '{' && ct !== '}') {
          if (iw < minIndent) minIndent = iw
        }
        indentCache.push(iw)
      }
    }

    if (filtered.length === 0)
      return '{}'

    if (minIndent === Infinity || minIndent <= 2)
      return filtered.join('\n') // Already at correct indent

    // Pass 2: re-indent using cached values
    const offset = minIndent - 2
    const rebased: string[] = new Array(filtered.length)
    for (let i = 0; i < filtered.length; i++) {
      const t = trimCache[i]
      if (t === '{') {
        rebased[i] = t
        continue
      }
      const currentIndent = indentCache[i]
      if (currentIndent > minIndent) {
        rebased[i] = filtered[i]
      }
      else if (currentIndent === minIndent && (t.charCodeAt(0) === CH_RBRACE || t.charCodeAt(0) === CH_RBRACKET || t.charCodeAt(0) === CH_RPAREN)) {
        rebased[i] = filtered[i]
      }
      else {
        const newIndent = Math.max(0, currentIndent - offset)
        rebased[i] = ' '.repeat(newIndent) + t
      }
    }

    return rebased.join('\n')
  }

  /** Extract type parameters <...> (normalized to single line) */
  function extractGenerics(): string {
    if (pos >= len || source.charCodeAt(pos) !== CH_LANGLE)
      return ''
    const start = pos
    findMatchingClose(CH_LANGLE, CH_RANGLE)
    const raw = source.slice(start, pos)
    // Normalize multi-line generics to single line (avoid regex)
    if (raw.includes('\n')) {
      // Collapse whitespace/newlines to single spaces while skipping comments
      // and preserving string/template literal contents verbatim.
      let result = ''
      let prevSpace = false
      for (let i = 0; i < raw.length;) {
        const c = raw.charCodeAt(i)
        if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
          const end = findQuotedValueEnd(raw, i, c)
          result += raw.slice(i, end)
          prevSpace = false
          i = end
          continue
        }
        if (c === CH_SLASH && raw.charCodeAt(i + 1) === CH_SLASH) {
          const nl = raw.indexOf('\n', i + 2)
          i = nl === -1 ? raw.length : nl
          continue
        }
        if (c === CH_SLASH && raw.charCodeAt(i + 1) === CH_STAR) {
          const close = raw.indexOf('*/', i + 2)
          i = close === -1 ? raw.length : close + 2
          continue
        }
        if (c === 32 || c === 9 || c === 10 || c === 13) {
          if (!prevSpace && result.length > 0 && result.charCodeAt(result.length - 1) !== CH_LANGLE) {
            result += ' '
            prevSpace = true
          }
          i++
        }
        else {
          if (c === CH_RANGLE && prevSpace && result.length > 0 && result.charCodeAt(result.length - 1) === 32) {
            result = result.slice(0, -1)
          }
          result += raw[i]
          prevSpace = false
          i++
        }
      }
      return result
    }
    return raw
  }

  /** Extract parameter list (...) as raw text */
  function extractParamList(): string {
    if (pos >= len || source.charCodeAt(pos) !== CH_LPAREN)
      return '()'
    const start = pos
    findMatchingClose(CH_LPAREN, CH_RPAREN)
    return source.slice(start, pos)
  }

  /**
   * Build DTS-safe parameter text from raw parameter text.
   * Removes default values and handles destructuring.
   */
  /**
   * A parameter's text without its comments. The splitters keep a JSDoc block
   * that precedes a parameter as part of it, and everything downstream reads
   * the text positionally: a commented `public readonly body?: string` lost
   * its modifiers and emitted the comment's prose as a class member, which is
   * a declaration file TypeScript cannot parse.
   */
  function stripParamComments(text: string): string {
    if (text.indexOf('/') === -1)
      return text
    let out = ''
    let inStr = false
    let strCh = 0
    for (let i = 0; i < text.length; i++) {
      const ch = text.charCodeAt(i)
      if (inStr) {
        out += text[i]
        if (ch === CH_BACKSLASH && i + 1 < text.length) {
          out += text[++i]
          continue
        }
        if (ch === strCh)
          inStr = false
        continue
      }
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) {
        inStr = true
        strCh = ch
        out += text[i]
        continue
      }
      if (ch === CH_SLASH && i + 1 < text.length) {
        const nc = text.charCodeAt(i + 1)
        if (nc === CH_STAR) {
          const end = text.indexOf('*/', i + 2)
          i = end === -1 ? text.length : end + 1
          out += ' '
          continue
        }
        if (nc === CH_SLASH) {
          const end = text.indexOf('\n', i + 2)
          i = end === -1 ? text.length : end - 1
          continue
        }
        if (isRegexStartAt(text, i)) {
          const end = skipRegexLiteral(text, i)
          out += text.slice(i, end)
          i = end - 1
          continue
        }
      }
      out += text[i]
    }
    return out.trim()
  }

  /**
   * Look ahead from a `<` inside a parameter default value to check whether it
   * opens a generic type argument list (`new Map<string, number>()`) rather
   * than a comparison/shift operator (`a < b`). Returns the index of the
   * matching `>` when followed by `(` or `` ` ``, or `-1` otherwise.
   */
  function findDefaultGenericClose(text: string, start: number): number {
    let prev = start - 1
    while (prev >= 0 && text.charCodeAt(prev) <= 32) prev--
    if (prev < 0) return -1
    const pc = text.charCodeAt(prev)
    if (!isIdentChar(pc) && pc !== CH_RBRACKET && pc !== CH_RPAREN) return -1
    let angle = 1
    let paren = 0
    let bracket = 0
    let brace = 0
    for (let j = start + 1; j < text.length; j++) {
      const c = text.charCodeAt(j)
      if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
        j = findQuotedValueEnd(text, j, c) - 1
        continue
      }
      if (c === CH_LPAREN) paren++
      else if (c === CH_RPAREN) {
        if (paren === 0) return -1
        paren--
      }
      else if (c === CH_LBRACKET) bracket++
      else if (c === CH_RBRACKET) {
        if (bracket === 0) return -1
        bracket--
      }
      else if (c === CH_LBRACE) brace++
      else if (c === CH_RBRACE) {
        if (brace === 0) return -1
        brace--
      }
      else if (paren === 0 && bracket === 0 && brace === 0) {
        if (c === CH_SEMI) return -1
        if (c === CH_EQUAL && text.charCodeAt(j + 1) !== CH_RANGLE) return -1
        if (c === CH_LANGLE) angle++
        else if (c === CH_RANGLE && text.charCodeAt(j - 1) !== CH_EQUAL) {
          angle--
          if (angle === 0) {
            let after = j + 1
            while (after < text.length && text.charCodeAt(after) <= 32) after++
            if (after < text.length && (text.charCodeAt(after) === CH_LPAREN || text.charCodeAt(after) === CH_BACKTICK)) {
              return j
            }
            return -1
          }
        }
      }
    }
    return -1
  }

  function buildDtsParams(rawParams: string): string {
    // Strip outer parens
    const inner = rawParams.slice(1, -1).trim()
    if (!inner)
      return '()'

    // Fast path: if params are already in DTS-safe form, return as-is
    // Requirements: no newlines in raw string, all params typed (have ':'), no destructuring/defaults/decorators/rest/modifiers
    if (rawParams.indexOf('\n') === -1 && inner.indexOf(':') !== -1
      && inner.indexOf('{') === -1 && inner.indexOf('[') === -1 && inner.indexOf('=') === -1
      && inner.indexOf('@') === -1 && inner.indexOf('...') === -1) {
      // Verify every individual parameter has a depth-0 ':' (a conditional type
      // colon on an earlier parameter must not mask a later untyped parameter).
      let seenColon = false
      let allTyped = true
      let depth = 0
      for (let fi = 0; fi < inner.length; fi++) {
        const fc = inner.charCodeAt(fi)
        if (fc === CH_LPAREN || fc === CH_LANGLE || fc === CH_LBRACE) depth++
        else if (fc === CH_RPAREN || fc === CH_RBRACE) depth--
        else if (fc === CH_RANGLE && (fi === 0 || inner.charCodeAt(fi - 1) !== CH_EQUAL)) depth--
        else if (depth === 0) {
          if (fc === CH_COLON) seenColon = true
          else if (fc === CH_COMMA) {
            if (!seenColon) { allTyped = false; break }
            seenColon = false
          }
        }
      }
      if (allTyped && seenColon) {
        let hasModifier = false
        for (let m = 0; m < PARAM_MODIFIERS.length; m++) {
          const mod = PARAM_MODIFIERS[m]
          const modIdx = inner.indexOf(mod)
          if (modIdx !== -1) {
            const afterIdx = modIdx + mod.length
            if ((modIdx === 0 || !isIdentChar(inner.charCodeAt(modIdx - 1)))
              && (afterIdx >= inner.length || !isIdentChar(inner.charCodeAt(afterIdx)))) {
              hasModifier = true
              break
            }
          }
        }
        if (!hasModifier) return rawParams
      }
    }

    // Split parameters by comma at depth 0
    const params: string[] = []
    let paramStart = 0
    let depth = 0
    let angleDepth = 0
    let inDefault = false
    let inStr = false
    let strCh = 0

    for (let i = 0; i <= inner.length; i++) {
      if (i === inner.length) {
        params.push(stripParamComments(inner.slice(paramStart).trim()))
        break
      }
      const ch = inner.charCodeAt(i)
      if (inStr) {
        if (ch === CH_BACKSLASH) { i++; continue }
        if (ch === strCh)
          inStr = false
        continue
      }
      // Skip block and line comments — JSDoc prose (e.g. "error's") can
      // contain unmatched quote chars that would otherwise put the scanner
      // into a string-literal mode it never escapes.
      if (ch === CH_SLASH && i + 1 < inner.length) {
        const nc = inner.charCodeAt(i + 1)
        if (nc === CH_STAR) {
          i += 2
          while (i + 1 < inner.length && !(inner.charCodeAt(i) === CH_STAR && inner.charCodeAt(i + 1) === CH_SLASH)) i++
          i++ // position on the closing '/'; loop's i++ moves past
          continue
        }
        if (nc === CH_SLASH) {
          while (i < inner.length && inner.charCodeAt(i) !== 10 /* \n */) i++
          continue
        }
        if (isRegexStartAt(inner, i)) {
          i = skipRegexLiteral(inner, i) - 1
          continue
        }
      }
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) {
        inStr = true
        strCh = ch
        continue
      }
      if (ch === CH_LPAREN || ch === CH_LBRACE || ch === CH_LBRACKET) {
        depth++
      }
      else if (ch === CH_RPAREN || ch === CH_RBRACE || ch === CH_RBRACKET) {
        if (depth > 0) depth--
      }
      else if (ch === CH_LANGLE) {
        if (!inDefault) {
          angleDepth++
        }
        else if (depth === 0) {
          const close = findDefaultGenericClose(inner, i)
          if (close !== -1) i = close
        }
      }
      else if (ch === CH_RANGLE && !(i > 0 && inner.charCodeAt(i - 1) === CH_EQUAL)) {
        if (!inDefault && angleDepth > 0) angleDepth--
      }
      else if (ch === CH_EQUAL && depth === 0 && angleDepth === 0 && !inDefault
        && inner.charCodeAt(i + 1) !== CH_RANGLE && inner.charCodeAt(i + 1) !== CH_EQUAL) {
        inDefault = true
      }
      else if (ch === CH_COMMA && depth === 0 && angleDepth === 0) {
        params.push(stripParamComments(inner.slice(paramStart, i).trim()))
        paramStart = i + 1
        inDefault = false
      }
    }

    const dtsParams: string[] = []
    for (const param of params) {
      if (!param)
        continue
      // Skip parameters that are entirely inline comments (e.g. "// 7 days default")
      const trimmedParam = param.trim()
      if (trimmedParam.startsWith('//') || trimmedParam.startsWith('/*'))
        continue
      // Strip trailing inline comments from the parameter
      let cleanedParam = param
      {
        // Strip line comments — but only those that aren't inside an inline
        // object/generic/parens type. A `// eslint-disable-next-line` between
        // fields of an inline object type was previously chopping off the
        // remaining fields plus all the closing braces.
        let si = false
        let sc = 0
        let cdepth = 0
        let lineStart = 0
        for (let ci = 0; ci < cleanedParam.length - 1; ci++) {
          const cc = cleanedParam.charCodeAt(ci)
          if (cc === CH_LF) {
            lineStart = ci + 1
            continue
          }
          if (si) {
            if (cc === CH_BACKSLASH) { ci++; continue }
            if (cc === sc) si = false
            continue
          }
          if (cc === CH_SQUOTE || cc === CH_DQUOTE || cc === CH_BACKTICK) { si = true; sc = cc; continue }
          if (cc === CH_LBRACE || cc === CH_LBRACKET || cc === CH_LPAREN || cc === CH_LANGLE) {
            cdepth++
            continue
          }
          if (cc === CH_RBRACE || cc === CH_RBRACKET || cc === CH_RPAREN || cc === CH_RANGLE) {
            if (cdepth > 0) cdepth--
            continue
          }
          if (cc === CH_SLASH && isRegexStartAt(cleanedParam, ci)) {
            ci = skipRegexLiteral(cleanedParam, ci) - 1
            continue
          }
          if (cc === CH_SLASH && cleanedParam.charCodeAt(ci + 1) === CH_SLASH) {
            if (cdepth === 0) {
              // Trailing comment on the param itself — strip it and stop.
              cleanedParam = cleanedParam.slice(0, ci).trimEnd()
              break
            }
            // Comment nested inside a type — drop just this line, keep the rest.
            const eol = cleanedParam.indexOf('\n', ci)
            if (eol === -1) {
              cleanedParam = cleanedParam.slice(0, lineStart).trimEnd()
              break
            }
            const prefix = cleanedParam.slice(0, lineStart)
            const suffix = cleanedParam.slice(eol + 1)
            cleanedParam = `${prefix}${suffix}`
            ci = lineStart - 1
          }
        }
      }
      if (!cleanedParam.trim())
        continue
      dtsParams.push(buildSingleDtsParam(cleanedParam))
    }

    let sawOptional = false
    let needsOrderNorm = false
    for (let pi = 0; pi < dtsParams.length; pi++) {
      const p = dtsParams[pi]
      if (!p || p.startsWith('...')) continue
      let ci = 0
      const c0 = p.charCodeAt(0)
      if (c0 === CH_LBRACE || c0 === CH_LBRACKET) {
        const close = c0 === CH_LBRACE ? CH_RBRACE : CH_RBRACKET
        let d = 1
        ci = 1
        while (ci < p.length && d > 0) {
          const pc = p.charCodeAt(ci)
          if (pc === CH_SQUOTE || pc === CH_DQUOTE || pc === CH_BACKTICK) {
            ci = findQuotedValueEnd(p, ci, pc)
            continue
          }
          if (pc === c0) d++
          else if (pc === close) d--
          ci++
        }
      }
      else {
        while (ci < p.length && isIdentChar(p.charCodeAt(ci))) ci++
        if (ci === 4 && p.startsWith('this')) continue
      }
      while (ci < p.length && p.charCodeAt(ci) <= 32) ci++
      if (ci < p.length && p.charCodeAt(ci) === CH_QUESTION) {
        sawOptional = true
      }
      else if (sawOptional) {
        needsOrderNorm = true
        break
      }
    }
    const joined = `(${dtsParams.join(', ')})`
    return needsOrderNorm ? normalizeDefaultParameterOrder(joined) : joined
  }

  /** Clean a destructured parameter name: strip defaults and preserve rest bindings */
  function cleanDestructuredName(name: string): string {
    if (!name.startsWith('{') && !name.startsWith('['))
      return name

    let result = ''
    let i = 0
    let depth = 0
    let inStr = false
    let strCh = 0

    while (i < name.length) {
      const ch = name.charCodeAt(i)

      if (inStr) {
        if (ch === CH_BACKSLASH && i + 1 < name.length) { result += name[i] + name[i + 1]; i += 2; continue }
        if (ch === strCh)
          inStr = false
        result += name[i]; i++; continue
      }
      // Preserve block and line comments verbatim — they're useful JSDoc
      // documentation. Crucially, skip parsing inside them so apostrophes in
      // prose (e.g. "error's") don't put us in an inescapable string mode.
      if (ch === CH_SLASH && i + 1 < name.length) {
        const nc = name.charCodeAt(i + 1)
        if (nc === CH_STAR) {
          const start = i
          i += 2
          while (i + 1 < name.length && !(name.charCodeAt(i) === CH_STAR && name.charCodeAt(i + 1) === CH_SLASH)) i++
          i = Math.min(i + 2, name.length) // past closing */
          result += name.slice(start, i)
          continue
        }
        if (nc === CH_SLASH) {
          const start = i
          while (i < name.length && name.charCodeAt(i) !== 10) i++
          result += name.slice(start, i)
          continue
        }
      }
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) {
        inStr = true; strCh = ch
        result += name[i]; i++; continue
      }

      if (ch === CH_LBRACE || ch === CH_LBRACKET || ch === CH_LPAREN)
        depth++
      else if (ch === CH_RBRACE || ch === CH_RBRACKET || ch === CH_RPAREN)
        depth--

      // At depth 1+, strip `= <default>` by skipping until , or closing bracket
      if (depth >= 1 && ch === CH_EQUAL
        && (i + 1 >= name.length || (name.charCodeAt(i + 1) !== CH_EQUAL && name.charCodeAt(i + 1) !== CH_RANGLE))) {
        // Also strip preceding whitespace
        while (result.length > 0 && (result[result.length - 1] === ' ' || result[result.length - 1] === '\t' || result[result.length - 1] === '\n'))
          result = result.slice(0, -1)
        // Skip the default value
        i++
        let skipDepth = 0
        while (i < name.length) {
          const sc = name.charCodeAt(i)
          // Reuse lexical boundaries so punctuation inside comments and regexes
          // cannot terminate a default or alter its delimiter depth.
          if (sc === CH_SLASH) {
            if (name.charCodeAt(i + 1) === CH_SLASH) {
              const end = name.indexOf('\n', i + 2)
              i = end === -1 ? name.length : end + 1
              continue
            }
            if (name.charCodeAt(i + 1) === CH_STAR) {
              const end = name.indexOf('*/', i + 2)
              i = end === -1 ? name.length : end + 2
              continue
            }
            if (isRegexStartAt(name, i)) {
              i = skipRegexLiteral(name, i)
              continue
            }
          }
          if (sc === CH_SQUOTE || sc === CH_DQUOTE || sc === CH_BACKTICK) {
            const q = sc; i++
            while (i < name.length) {
              if (name.charCodeAt(i) === CH_BACKSLASH) { i += 2; continue }
              if (name.charCodeAt(i) === q) { i++; break }
              i++
            }
            continue
          }
          if (sc === CH_LBRACE || sc === CH_LBRACKET || sc === CH_LPAREN) {
            skipDepth++
          }
          else if (sc === CH_RBRACE || sc === CH_RBRACKET || sc === CH_RPAREN) {
            if (skipDepth === 0)
              break
            skipDepth--
          }
          else if (sc === CH_COMMA && skipDepth === 0) {
            break
          }
          i++
        }
        continue
      }

      result += name[i]
      i++
    }

    return result
  }

  function skipBalancedParensInText(text: string, start: number): number {
    let di = start + 1
    let dd = 1
    while (di < text.length && dd > 0) {
      const code = text.charCodeAt(di)
      if (code === CH_SQUOTE || code === CH_DQUOTE || code === CH_BACKTICK) {
        di = findQuotedValueEnd(text, di, code)
        continue
      }
      if (code === CH_LPAREN) dd++
      else if (code === CH_RPAREN) dd--
      di++
    }
    return di
  }

  function skipBalancedDelimInText(p: string, start: number, open: number, close: number): number {
    let di = start + 1
    let depth = 1
    while (di < p.length && depth > 0) {
      const c = p.charCodeAt(di)
      if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
        di = findQuotedValueEnd(p, di, c)
        continue
      }
      if (c === open) depth++
      else if (c === close && !(close === CH_RANGLE && di > 0 && p.charCodeAt(di - 1) === CH_EQUAL)) depth--
      di++
    }
    return di
  }

  function stripLeadingParamDecorators(raw: string): string {
    let p = raw
    while (p.startsWith('@')) {
      let di = 1
      while (di < p.length && isWhitespace(p.charCodeAt(di))) di++
      if (di < p.length && p.charCodeAt(di) === CH_LPAREN) {
        di = skipBalancedDelimInText(p, di, CH_LPAREN, CH_RPAREN)
      }
      else {
        while (di < p.length && isIdentChar(p.charCodeAt(di))) di++
      }
      while (di < p.length) {
        const beforeWs = di
        while (di < p.length && isWhitespace(p.charCodeAt(di))) di++
        if (di < p.length && p.charCodeAt(di) === CH_DOT && (di + 1 >= p.length || p.charCodeAt(di + 1) !== CH_DOT)) {
          di++
          while (di < p.length && isWhitespace(p.charCodeAt(di))) di++
          while (di < p.length && isIdentChar(p.charCodeAt(di))) di++
        }
        else if (di < p.length && p.charCodeAt(di) === CH_LANGLE) {
          di = skipBalancedDelimInText(p, di, CH_LANGLE, CH_RANGLE)
        }
        else if (di < p.length && p.charCodeAt(di) === CH_LBRACKET) {
          di = skipBalancedDelimInText(p, di, CH_LBRACKET, CH_RBRACKET)
        }
        else if (di < p.length && p.charCodeAt(di) === CH_LPAREN) {
          di = skipBalancedDelimInText(p, di, CH_LPAREN, CH_RPAREN)
        }
        else {
          di = beforeWs
          break
        }
      }
      p = p.slice(di).trim()
    }
    return p
  }

  /** Build a single DTS parameter from raw source text */
  function buildSingleDtsParam(raw: string): string {
    let p = raw.trim()

    // Handle decorators first (e.g. `@dec ...args: string[]`)
    if (p.startsWith('@'))
      p = stripLeadingParamDecorators(p)

    // Handle rest parameter
    const isRest = p.startsWith('...')
    if (isRest)
      p = p.slice(3).trim()

    // Strip TypeScript constructor parameter modifiers (these only appear in constructor params)
    // Loop to handle stacked modifiers like `public readonly x: number`
    let strippedMod = true
    while (strippedMod) {
      strippedMod = false
      for (const mod of PARAM_MODIFIERS) {
        if (p.startsWith(mod) && p.length > mod.length && !isIdentChar(p.charCodeAt(mod.length))) {
          const rest = p.slice(mod.length).trim()
          // If the remainder starts with ':' or '?:', the "modifier" was actually the parameter name
          if (rest.charCodeAt(0) === CH_COLON || (rest.charCodeAt(0) === CH_QUESTION && rest.length > 1 && rest.charCodeAt(1) === CH_COLON)) {
            break
          }
          p = rest
          strippedMod = true
          break
        }
      }
    }

    // Split into name, type annotation, and default value
    // Need to find `:` and `=` at depth 0
    let colonIdx = -1
    let equalIdx = -1
    let depth = 0
    let inStr2 = false
    let strCh2 = 0

    for (let i = 0; i < p.length; i++) {
      const ch = p.charCodeAt(i)
      if (inStr2) {
        if (ch === CH_BACKSLASH) { i++; continue }
        if (ch === strCh2)
          inStr2 = false
        continue
      }
      // Skip block and line comments so JSDoc apostrophes don't trip string mode.
      if (ch === CH_SLASH && i + 1 < p.length) {
        const nc = p.charCodeAt(i + 1)
        if (nc === CH_STAR) {
          i += 2
          while (i + 1 < p.length && !(p.charCodeAt(i) === CH_STAR && p.charCodeAt(i + 1) === CH_SLASH)) i++
          i++
          continue
        }
        if (nc === CH_SLASH) {
          while (i < p.length && p.charCodeAt(i) !== 10) i++
          continue
        }
        if (isRegexStartAt(p, i)) {
          i = skipRegexLiteral(p, i) - 1
          continue
        }
      }
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) {
        inStr2 = true
        strCh2 = ch
        continue
      }
      if (ch === CH_LPAREN || ch === CH_LBRACE || ch === CH_LBRACKET || ch === CH_LANGLE) {
        depth++
      }
      else if (ch === CH_RPAREN || ch === CH_RBRACE || ch === CH_RBRACKET || (ch === CH_RANGLE && !(i > 0 && p.charCodeAt(i - 1) === CH_EQUAL))) {
        depth--
      }
      else if (depth === 0) {
        if (ch === CH_COLON && colonIdx === -1) {
          colonIdx = i
        }
        else if (ch === CH_EQUAL && equalIdx === -1 && (i === 0 || p.charCodeAt(i - 1) !== CH_EQUAL) && (i + 1 >= p.length || (p.charCodeAt(i + 1) !== CH_EQUAL && p.charCodeAt(i + 1) !== CH_RANGLE))) {
          equalIdx = i
        }
      }
    }

    let name: string
    let type: string
    const hasDefault = equalIdx !== -1

    if (colonIdx !== -1 && (equalIdx === -1 || colonIdx < equalIdx)) {
      name = p.slice(0, colonIdx).trim()
      if (equalIdx !== -1) {
        type = p.slice(colonIdx + 1, equalIdx).trim()
      }
      else {
        type = p.slice(colonIdx + 1).trim()
      }
    }
    else if (equalIdx !== -1) {
      name = p.slice(0, equalIdx).trim()
      const binding = isRest ? null : defaultedObjectBinding(name, p.slice(equalIdx + 1))
      if (binding)
        return defaultedObjectBindingParameter(binding, inferTypeFromDefault)
      type = inferTypeFromDefault(p.slice(equalIdx + 1).trim())
    }
    else {
      name = p
      type = 'unknown'
    }

    // Clean destructured parameter names (strip defaults, preserve rest bindings)
    name = cleanDestructuredName(name)
    if ((name.startsWith('{') || name.startsWith('[')) && name.includes('\n')) {
      // Collapse to single line only if short enough, otherwise normalize indent
      const collapsed = name.replace(/\s*\n\s*/g, ' ').replace(/\s+/g, ' ')
      if (collapsed.length <= 40) {
        name = collapsed
      }
      else {
        // Normalize to 2-space indent per line, keep braces unindented
        const lines = name.split('\n')
        name = lines.map((l) => {
          const t = l.trim()
          if (!t)
            return ''
          if (t === '{' || t === '}' || t === '[' || t === ']' || t.startsWith('}') || t.startsWith(']'))
            return t
          return `  ${t}`
        }).join('\n')
      }
    }

    // Handle optional marker
    const isOptional = name.endsWith('?') || hasDefault
    if (name.endsWith('?'))
      name = name.slice(0, -1).trim()
    const optionalMarker = isOptional && !isRest ? '?' : ''

    if (isRest) {
      return `...${name}: ${type}`
    }
    return `${name}${optionalMarker}: ${type}`
  }

  /** Infer type from a default value expression (simple cases) */
  function inferTypeFromDefault(value: string): string {
    const v = value.trim()
    if (!v) return 'unknown'
    if (stripTrailingAsConst(v) !== null && !isFunctionExpression(v))
      return inferNarrowType(v, true, false, 0)
    const known = knownExpressionType(v)
    if (known) return known
    if (v === 'true' || v === 'false')
      return 'boolean'
    if (isNumericLiteral(v))
      return 'number'
    if (isBigIntLiteral(v))
      return 'bigint'
    if (((v.startsWith('\'') || v.startsWith('"')) && findQuotedValueEnd(v, 0, v.charCodeAt(0)) === v.length) || isPlainTemplateLiteral(v))
      return 'string'
    if (v.startsWith('[') && v.endsWith(']') && findMatchingBracketInValue(v, 0, 91, 93) === v.length - 1)
      return 'unknown[]'
    if (v.startsWith('{') && v.endsWith('}') && findMatchingBracketInValue(v, 0, 123, 125) === v.length - 1)
      return 'Record<string, unknown>'
    if (v.startsWith('/') && isRegexLiteral(v))
      return 'RegExp'
    if (v.startsWith('new '))
      return inferNewExpressionType(v)
    if (isFunctionExpression(v))
      return inferFunctionType(v, false, 0, false)
    return inferCallType(v) ?? 'unknown'
  }

  function findMatchingBracketInValue(text: string, start: number, open: number, close: number): number {
    let depth = 0
    for (let i = start; i < text.length; i++) {
      const c = text.charCodeAt(i)
      if (c === CH_SQUOTE || c === CH_DQUOTE || c === CH_BACKTICK) {
        i = findQuotedValueEnd(text, i, c) - 1
        continue
      }
      if (c === CH_SLASH && text.charCodeAt(i + 1) === CH_SLASH) {
        const nl = text.indexOf('\n', i + 2)
        if (nl === -1) break
        i = nl
        continue
      }
      if (c === CH_SLASH && text.charCodeAt(i + 1) === CH_STAR) {
        const end = text.indexOf('*/', i + 2)
        if (end === -1) break
        i = end + 1
        continue
      }
      if (c === CH_SLASH && open !== CH_LANGLE && isRegexStartAt(text, i)) {
        i = skipRegexLiteral(text, i) - 1
        continue
      }
      if (c === open) depth++
      else if (c === close) {
        depth--
        if (depth === 0) return i
      }
    }
    return -1
  }

  /** Infer literal type from initializer value (for const-like / static readonly) */
  function inferLiteralType(value: string): string {
    let v = value.trim()
    // `x as const` narrows to the literal type of `x` — strip the assertion
    // and infer from the underlying value (e.g. `'threads' as const` → "threads").
    const strippedAsConst = stripTrailingAsConst(v)
    if (strippedAsConst !== null)
      v = strippedAsConst
    if (v === 'true' || v === 'false')
      return v
    if (isNumericLiteral(v) || isBigIntLiteral(v))
      return numericLiteralType(v)
    // A substitution-free template is its own literal type (`a` is valid type syntax).
    if (isPlainTemplateLiteral(v))
      return v
    // String-literal concatenations: `'a' + 'b'` narrows to the joined
    // literal, `'a' + expr` widens to string, and purely numeric arithmetic
    // (`60 * 1000`) widens to number. Anything else composed of quotes is
    // only a literal type when it is exactly one string literal.
    const expressionType = inferLiteralExpressionType(v)
    if (expressionType !== null)
      return expressionType
    return inferCallType(v) ?? 'unknown'
  }

  /**
   * Classify a literal-ish initializer expression. Returns the literal/type
   * to emit, or null when the expression is not recognizable.
   */
  function inferLiteralExpressionType(v: string): string | null {
    if (v === '') return null
    // Exactly one string literal?
    if (v.charCodeAt(0) === CH_SQUOTE || v.charCodeAt(0) === CH_DQUOTE) {
      if (findQuotedValueEnd(v, 0, v.charCodeAt(0)) === v.length)
        return v
    }
    // Split top-level `+` parts to detect string concatenation.
    const plusParts = splitTopLevelOperator(v, '+')
    if (plusParts.length > 1) {
      let hasStringPart = false
      let allStringParts = true
      const evaluated: string[] = []
      for (const part of plusParts) {
        const p = part.trim()
        const code = p.charCodeAt(0)
        if ((code === CH_SQUOTE || code === CH_DQUOTE) && findQuotedValueEnd(p, 0, code) === p.length) {
          hasStringPart = true
          evaluated.push(unquoteStringLiteral(p))
        }
        else {
          allStringParts = false
        }
      }
      if (allStringParts)
        return quoteStringLiteral(evaluated.join(''))
      // `+` with at least one string literal operand always produces a string.
      if (hasStringPart)
        return 'string'
      return null
    }
    // Purely numeric arithmetic (`60 * 1000`, `(1 / 2) * 60`) widens to number.
    if (/^[\d\s()+*/%.\-]+$/.test(v) && /\d/.test(v) && /[+*/%\-\s]/.test(v))
      return 'number'
    return null
  }

  /** Split an expression on a top-level binary operator (strings/comments aware). */
  function splitTopLevelOperator(text: string, operator: string): string[] {
    const parts: string[] = []
    let depth = 0
    let current = ''
    let i = 0
    while (i < text.length) {
      const code = text.charCodeAt(i)
      if (code === CH_SQUOTE || code === CH_DQUOTE || code === CH_BACKTICK) {
        const end = findQuotedValueEnd(text, i, code)
        current += text.slice(i, end)
        i = end
        continue
      }
      if (code === CH_SLASH && (text.charCodeAt(i + 1) === CH_SLASH || text.charCodeAt(i + 1) === 42 /* * */)) {
        // Keep comments attached to their part; find their end.
        if (text.charCodeAt(i + 1) === CH_SLASH) {
          const nl = text.indexOf('\n', i + 2)
          const end = nl === -1 ? text.length : nl
          current += text.slice(i, end)
          i = end
          continue
        }
        const close = text.indexOf('*/', i + 2)
        const end = close === -1 ? text.length : close + 2
        current += text.slice(i, end)
        i = end
        continue
      }
      if (code === CH_LPAREN || code === CH_LBRACKET || code === CH_LBRACE) depth++
      else if (code === CH_RPAREN || code === CH_RBRACKET || code === CH_RBRACE) depth--
      if (text[i] === operator && depth === 0) {
        parts.push(current)
        current = ''
        i++
        continue
      }
      current += text[i]
      i++
    }
    parts.push(current)
    return parts
  }

  /** Decode a single-quoted or double-quoted string literal to its value. */
  function unquoteStringLiteral(literal: string): string {
    const body = literal.slice(1, -1)
    return body.replace(/\\(.)/g, (_m, ch: string) => {
      if (ch === 'n') return '\n'
      if (ch === 't') return '\t'
      if (ch === 'r') return '\r'
      if (ch === '0') return '\0'
      return ch
    })
  }

  /** Encode a string value as a single-quoted string literal type. */
  function quoteStringLiteral(value: string): string {
    const escaped = value
      .replace(/\\/g, '\\\\')
      .replace(/'/g, '\\\'')
      .replace(/\n/g, '\\n')
      .replace(/\r/g, '\\r')
      .replace(/\t/g, '\\t')
    return `'${escaped}'`
  }

  /** Extract type from `as Type` assertion in initializer */
  function extractAssertion(initText: string): string | null {
    if (stripTrailingAsConst(initText) !== null)
      return null
    if (!initText.includes('as'))
      return null
    // Find last ' as ' at depth 0 (not nested inside brackets/braces/parens, strings, comments, or regexes)
    let depth = 0
    let lastAsIdx = -1
    for (let i = 0; i < initText.length; i++) {
      const ch = initText.charCodeAt(i)
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) {
        i = findQuotedValueEnd(initText, i, ch) - 1
        continue
      }
      if (ch === CH_SLASH && initText.charCodeAt(i + 1) === CH_SLASH) {
        while (i < initText.length && initText.charCodeAt(i) !== CH_LF) i++
        continue
      }
      if (ch === CH_SLASH && initText.charCodeAt(i + 1) === CH_STAR) {
        const close = initText.indexOf('*/', i + 2)
        i = close === -1 ? initText.length : close + 1
        continue
      }
      if (ch === CH_SLASH) {
        let previous = i - 1
        while (previous >= 0 && initText.charCodeAt(previous) <= 32) previous--
        if (previous < 0 || '([{:;,=!?&|+*-~>'.includes(initText[previous])) {
          let inClass = false
          for (i++; i < initText.length; i++) {
            const rc = initText.charCodeAt(i)
            if (rc === CH_BACKSLASH) i++
            else if (rc === 91 /* [ */) inClass = true
            else if (rc === 93 /* ] */) inClass = false
            else if (rc === CH_SLASH && !inClass) break
          }
          continue
        }
      }
      if (ch === 123 /* { */ || ch === 91 /* [ */ || ch === 40 /* ( */) depth++
      else if (ch === 125 /* } */ || ch === 93 /* ] */ || ch === 41 /* ) */) depth--
      else if (depth === 0) {
        if (lastAsIdx === -1) {
          const next = initText.charCodeAt(i + 1)
          if (ch === 61 /* = */ && next === 62 /* > */) return null
          if (ch === 63 /* ? */ && next !== 46 /* . */) return null
          if (ch === 58 /* : */ || ch === 44 /* , */ || ch === 124 /* | */ || ch === 38 /* & */ || ch === 94 /* ^ */) return null
          if ((ch === 61 /* = */ || ch === 33 /* ! */) && next === 61 /* = */) return null
        }
        if (ch <= 32 && i + 4 <= initText.length && initText.charCodeAt(i + 1) === 97 /* a */ && initText.charCodeAt(i + 2) === 115 /* s */ && initText.charCodeAt(i + 3) <= 32) {
          lastAsIdx = i
        }
      }
    }
    if (lastAsIdx === -1) return null
    let afterAs = initText.slice(lastAsIdx + 4).trim()
    if (afterAs.endsWith(';')) afterAs = afterAs.slice(0, -1).trim()
    return afterAs && afterAs !== 'const' && isValidTopLevelTypeTail(afterAs) ? afterAs : null
  }

  /** Extract return type annotation `: ReturnType` after params, before `{` or `;` */
  function extractReturnType(): string {
    skipWhitespaceAndComments()
    if (pos < len && source.charCodeAt(pos) === CH_COLON) {
      pos++ // skip :
      skipWhitespaceAndComments()
      const start = pos
      // Read type, respecting nesting. Track {/} in depth when part of type (object literal types).
      let depth = 0
      let lastTypeTokenEnd = start
      function expectsTypeOperand(): boolean {
        const prefix = sliceTrimmed(start, lastTypeTokenEnd)
        const endsWithWord = (word: string) => {
          const index = prefix.length - word.length
          return index >= 0 && prefix.endsWith(word) && (index === 0 || !isIdentChar(prefix.charCodeAt(index - 1)))
        }
        return prefix.length === 0 || prefix.endsWith('=>') || prefix.endsWith('|') || prefix.endsWith('&') || prefix.endsWith('?') || prefix.endsWith(':') || endsWithWord('is') || endsWithWord('extends') || endsWithWord('keyof') || endsWithWord('readonly')
      }
      while (pos < len) {
        const tokenStart = pos
        if (skipNonCode()) {
          // Literal types are significant; comments between type tokens are trivia.
          if (source.charCodeAt(tokenStart) !== CH_SLASH) lastTypeTokenEnd = pos
          continue
        }
        const ch = source.charCodeAt(pos)
        if (ch === CH_LPAREN || ch === CH_LBRACKET || ch === CH_LANGLE) {
          depth++
        }
        else if (ch === CH_RPAREN || ch === CH_RBRACKET || (ch === CH_RANGLE && !isArrowGT())) {
          depth--
        }
        else if (ch === CH_LBRACE) {
          if (depth > 0) {
            // Inside generics/parens/brackets, { is always part of type
            depth++
          }
          else {
            // At depth 0: { is part of return type if it starts the type or follows a type operator
            if (expectsTypeOperand()) {
              depth++
            }
            else {
              break // function body
            }
          }
        }
        else if (ch === CH_RBRACE) {
          if (depth === 0)
            break
          depth--
        }
        else if (depth === 0 && ch === CH_SEMI) {
          break
        }
        if (depth === 0 && checkASIMember() && !expectsTypeOperand())
          break
        if (!isWhitespace(ch)) lastTypeTokenEnd = pos + 1
        pos++
      }
      return sliceTrimmed(start, pos)
    }
    return ''
  }

  /**
   * Extract a function declaration and build DTS text.
   * pos should be at `function` keyword.
   */
  function extractFunction(declStart: number, isExported: boolean, isAsync: boolean, isDefault: boolean): Declaration | null {
    pos += 8 // skip 'function'
    skipWhitespaceAndComments()

    // Check for generator
    const isGenerator = pos < len && source.charCodeAt(pos) === CH_STAR
    if (isGenerator) { pos++; skipWhitespaceAndComments() }

    // Read name
    const name = readIdent()
    if (!name && !isDefault)
      return null
    skipWhitespaceAndComments()

    // Generics
    const generics = extractGenerics()
    skipWhitespaceAndComments()

    // Parameters
    const rawParams = extractParamList()
    skipWhitespaceAndComments()

    // Return type
    let returnType = extractReturnType()
    const hasExplicitReturnType = returnType.length > 0

    // Default return type based on async/generator
    if (!returnType) {
      if (isAsync && isGenerator)
        returnType = 'AsyncGenerator<unknown, void, unknown>'
      else if (isGenerator)
        returnType = 'Generator<unknown, void, unknown>'
      else if (isAsync)
        returnType = 'Promise<void>'
      else returnType = 'void'
    }

    // Skip function body if present
    skipWhitespaceAndComments()
    let hasBody = false
    if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
      hasBody = true
      const bodyStart = pos + 1
      findMatchingClose(CH_LBRACE, CH_RBRACE)
      // Isolated mode prefers annotations, but an unannotated function still
      // returns what its body returns. It used to be declared `void` unread,
      // so `function make() { return { ... } }` published as returning nothing
      // and every type derived from it (`ReturnType<typeof make>`) was empty.
      if (!hasExplicitReturnType && isGenerator) {
        const body = source.slice(bodyStart, pos - 1)
        const scope = createReturnTypeScope(body, _filename ?? 'stdin.ts', () => {
          let name: string
          do { name = `__dtsx_return_${classHelperCounter++}` } while (source.includes(name))
          return name
        }, declaration => retainNonExportedType(declaration.name, { ...declaration, start: pos, end: pos }), generics)
        returnType = scope.finish(inferGeneratorBodyReturnType(body, isAsync, rawParams, scopedClassExpression, scope.resolve))
      }
      else if (!hasExplicitReturnType) {
        const body = source.slice(bodyStart, pos - 1)
        const scope = createReturnTypeScope(body, _filename ?? 'stdin.ts', () => {
          let name: string
          do { name = `__dtsx_return_${classHelperCounter++}` } while (source.includes(name))
          return name
        }, declaration => retainNonExportedType(declaration.name, { ...declaration, start: pos, end: pos }), generics)
        returnType = scope.finish(inferFunctionBodyReturnType(body, isAsync, rawParams, scopedClassExpression, scope.resolve))
      }
    }
    else if (pos < len && source.charCodeAt(pos) === CH_SEMI) {
      pos++ // skip ;
    }

    // Build DTS text. `export default function X` must keep the
    // `default` keyword so consumers can `import { default as Y }`
    // re-export the value — without it the .d.ts has no default
    // export at all. The `declare` keyword is *omitted* in that
    // case (the standard form for an ambient default export in a
    // .d.ts file).
    const dtsParams = buildDtsParams(rawParams)
    const exportPrefix = isExported
      ? (isDefault ? 'export default function ' : 'export declare function ')
      : 'declare function '
    const declarationName = name || (isDefault ? '' : 'default')
    const text = `${exportPrefix}${declarationName}${generics}${dtsParams}: ${returnType};`
    const comments = extractLeadingComments(declStart)

    const declaration: Declaration = {
      kind: 'function',
      name: name || 'default',
      text,
      isExported,
      isDefault,
      isAsync,
      isGenerator,
      returnType,
      generics: generics || undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
    // Declaration identity survives insertion of retained local declarations.
    if (hasBody) functionBodies.add(declaration)
    return declaration
  }

  /**
   * Extract variable declaration(s).
   * pos should be at const/let/var keyword.
   */
  let bindingSupportNames: Set<string> | undefined
  let bindingSupportSequence = 0
  function allocateBindingSupportName(): string {
    bindingSupportNames ??= new Set(tokenizeDeclarationSyntax(source).filter(token => token.kind === 'word').map(token => source.slice(token.start, token.end)))
    for (;; ) {
      const name = `__dtsx_binding_${bindingSupportSequence++}`
      if (bindingSupportNames.has(name)) continue
      bindingSupportNames.add(name)
      return name
    }
  }

  function extractVariable(declStart: number, kind: string, isExported: boolean): Declaration[] {
    pos += kind.length // skip const/let/var
    skipWhitespaceAndComments()

    const results: Declaration[] = []

    // Handle destructuring patterns and multiple declarations
    // For DTS, we only care about the name and type
    do {
      skipWhitespaceAndComments()
      if (pos >= len)
        break

      const ch = source.charCodeAt(pos)

      let pattern: string | undefined
      const patternOffset = pos
      if (ch === CH_LBRACE || ch === CH_LBRACKET) {
        findMatchingClose(ch, ch === CH_LBRACE ? CH_RBRACE : CH_RBRACKET)
        pattern = source.slice(patternOffset, pos)
      }
      const name = pattern ? allocateBindingSupportName() : readIdent()
      if (!name) { skipToStatementEnd(); return results }
      skipWhitespaceAndComments()

      let typeAnnotation: string | undefined
      let initializerText: string | undefined
      let initializerStart: number | undefined
      let isAsConst = false

      // Type annotation
      if (pos < len && source.charCodeAt(pos) === CH_COLON) {
        pos++ // skip :
        skipWhitespaceAndComments()
        const typeStart = pos
        // Read type until = or ; or , at depth 0, or ASI
        let depth = 0
        while (pos < len) {
          if (skipNonCode()) {
            if (depth === 0 && commentEndsStatement()) break
            continue
          }
          const tc = source.charCodeAt(pos)
          if (tc === CH_LPAREN || tc === CH_LBRACE || tc === CH_LBRACKET || tc === CH_LANGLE)
            depth++
          else if (tc === CH_RPAREN || tc === CH_RBRACE || tc === CH_RBRACKET || (tc === CH_RANGLE && !isArrowGT()))
            depth--
          else if (depth === 0 && (tc === CH_SEMI || tc === CH_COMMA))
            break
          else if (depth === 0 && tc === CH_EQUAL && !isArrowEq())
            break
          if (depth === 0 && (checkASITopLevel() || checkASIAfterType()))
            break
          pos++
        }
        typeAnnotation = sliceTrimmed(typeStart, pos)
      }

      // Initializer
      if (pos < len && source.charCodeAt(pos) === CH_EQUAL) {
        // Concrete annotations need no initializer work. Broad annotations retain
        // the initializer only so the processor can emit useful @defaultValue docs.
        if (isolatedDeclarations && typeAnnotation && (!keepComments || !isBroadAnnotation(typeAnnotation))) {
          skipAnnotatedVariableInitializer()
        }
        else {
          pos++ // skip =
          skipWhitespaceAndComments()
          const initStart = pos
          initializerStart = initStart
          // Only syntactically proven type spans hide commas and line breaks.
          let depth = 0
          let jsxDepth = 0
          let completeOperandEnd: number | undefined
          // Parse a runtime signature as a unit so return-type newlines cannot
          // end its initializer. Contextual type words remain ordinary values
          // outside a syntactically verified function/arrow signature.
          if (source.charCodeAt(pos) === CH_LPAREN || source.charCodeAt(pos) === CH_LANGLE || matchWord('function') || matchWord('async')) {
            readInitializerType ??= createInitializerTypeReader(source)
            const signature = readInitializerType(pos, initStart)
            if (signature?.parameters) pos = signature.end
          }
          while (pos < len) {
            if (depth === 0 && jsxDepth === 0 && checkASIAfterInitializer(initStart, completeOperandEnd)) break
            if (skipNonCode()) continue
            const ic = source.charCodeAt(pos)
            if (ic === CH_LPAREN || ic === CH_LBRACE || ic === CH_LBRACKET)
              depth++
            else if (ic === CH_RPAREN || ic === CH_RBRACE || ic === CH_RBRACKET)
              depth--
            else if (ic === CH_LANGLE) {
              readInitializerType ??= createInitializerTypeReader(source)
              const span = depth === 0 && jsxDepth === 0 ? readInitializerType(pos, initStart, completeOperandEnd) : undefined
              if (span?.parameters || span?.completeOperand || (span && _filename !== undefined && !/\.[jt]sx$/.test(_filename))) {
                pos = span.end
                completeOperandEnd = span.completeOperand ? span.end : undefined
                continue
              }
              const tag = jsxDepth > 0 || (source[pos + 1] !== '/' && canStartJsx(source, pos)) ? readJsxTag(pos) : null
              if (tag) {
                jsxDepth = Math.max(0, jsxDepth + tag.delta)
                pos = tag.end + 1
                if (jsxDepth === 0) completeOperandEnd = pos
                continue
              }
              else if (jsxDepth === 0) {
                if (span) {
                  pos = span.end
                  completeOperandEnd = span.completeOperand ? span.end : undefined
                  continue
                }
              }
            }
            else if (depth === 0 && jsxDepth === 0 && (ic === CH_SEMI || ic === CH_COMMA)) break
            pos++
          }
          // A comment after the value (`= 1 // note`) is not part of it.
          initializerText = withoutTrailingComments(sliceTrimmed(initStart, pos))
          const strippedConstInit = stripTrailingAsConst(initializerText)
          if (strippedConstInit !== null || initializerText === 'const') {
            isAsConst = true
            if (!typeAnnotation) {
              const val = strippedConstInit ?? initializerText
              const lit = inferLiteralType(val)
              typeAnnotation = lit !== 'unknown' ? lit : undefined
            }
          }
          else if (!typeAnnotation) {
            // A const assertion can be followed by a satisfies constraint.
            // Handle that operator before extracting the assertion's type.
            const assertedType = extractSatisfiesType(initializerText) ?? extractAssertion(initializerText) ?? scopedClassExpression(initializerText)
            if (assertedType)
              typeAnnotation = assertedType
          }
        } // end else (non-isolatedDeclarations path)
      }

      const comments = results.length === 0 ? extractLeadingComments(declStart) : undefined
      const declarationKind = pattern ? 'const' : kind
      const exported = pattern ? false : isExported
      const dtsText = `${exported ? 'export ' : ''}declare ${declarationKind} ${name}: ${typeAnnotation || 'unknown'};`

      const declaration: Declaration = {
        kind: 'variable',
        name,
        text: dtsText,
        isExported: exported,
        typeAnnotation,
        value: initializerText,
        initializerStart,
        modifiers: isAsConst ? [declarationKind, 'const assertion'] : [declarationKind],
        leadingComments: pattern ? undefined : comments,
        start: declStart,
        end: pos,
      }
      if (pattern) results.push(...projectBindingPattern({ pattern, patternOffset, root: declaration, kind, exported: isExported, comments, allocateName: allocateBindingSupportName }))
      else results.push(declaration)
      if (source.charCodeAt(pos) === CH_COMMA) { pos++; continue }
      if (source.charCodeAt(pos) === CH_SEMI) pos++
      break
    } while (pos < len)

    return results
  }

  /**
   * Extract interface declaration.
   * pos should be at 'interface' keyword.
   */
  function extractInterface(declStart: number, isExported: boolean, isDefault: boolean = false): Declaration {
    pos += 9 // skip 'interface'
    skipWhitespaceAndComments()

    const name = readIdent()
    skipWhitespaceAndComments()

    const generics = extractGenerics()
    skipWhitespaceAndComments()

    // Extends clause
    let extendsClause = ''
    if (matchWord('extends')) {
      pos += 7
      skipWhitespaceAndComments()
      const extStart = pos
      // Read extends types until {
      let depth = 0
      while (pos < len) {
        if (skipNonCode())
          continue
        const ch = source.charCodeAt(pos)
        if (ch === CH_LANGLE)
          depth++
        else if (ch === CH_RANGLE && !isArrowGT())
          depth--
        else if (ch === CH_LBRACE && depth === 0)
          break
        pos++
      }
      extendsClause = sliceTrimmed(extStart, pos)
    }

    // Body
    skipWhitespaceAndComments()
    const rawBody = pos < len && source.charCodeAt(pos) === CH_LBRACE ? extractBraceBlock() : '{}'
    const body = cleanBraceBlock(rawBody)

    // Build DTS text
    const prefix = isDefault ? 'export default interface ' : `${isExported ? 'export ' : ''}declare interface `
    const text = `${prefix}${name}${generics}${extendsClause ? ` extends ${extendsClause}` : ''} ${body}`
    const comments = extractLeadingComments(declStart)

    return {
      kind: 'interface',
      name,
      text,
      isExported,
      extends: extendsClause || undefined,
      generics: generics || undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
  }

  /**
   * Extract type alias declaration.
   * pos should be at 'type' keyword.
   */
  function extractTypeAlias(declStart: number, isExported: boolean): Declaration {
    pos += 4 // skip 'type'
    skipWhitespaceAndComments()

    const name = readIdent()
    skipWhitespaceAndComments()

    const generics = extractGenerics()
    skipWhitespaceAndComments()

    // Skip =
    if (pos < len && source.charCodeAt(pos) === CH_EQUAL)
      pos++
    skipWhitespaceAndComments()

    // Read the type body until ; at depth 0, or ASI
    const typeStart = pos
    let depth = 0
    while (pos < len) {
      if (skipNonCode())
        continue
      const ch = source.charCodeAt(pos)
      if (ch === CH_LPAREN || ch === CH_LBRACE || ch === CH_LBRACKET || ch === CH_LANGLE)
        depth++
      else if (ch === CH_RPAREN || ch === CH_RBRACE || ch === CH_RBRACKET || (ch === CH_RANGLE && !isArrowGT()))
        depth--
      else if (depth === 0 && ch === CH_SEMI)
        break
      if (depth === 0 && (ch === CH_LF || ch === CH_CR) && (checkASITopLevel() || checkASIAfterType()))
        break
      pos++
    }
    const typeBody = sliceTrimmed(typeStart, pos)
    if (pos < len && source.charCodeAt(pos) === CH_SEMI)
      pos++

    // Build DTS text
    const text = `${isExported ? 'export ' : ''}type ${name}${generics} = ${typeBody}`
    const comments = extractLeadingComments(declStart)

    return {
      kind: 'type',
      name,
      text,
      isExported,
      generics: generics || undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
  }

  /**
   * Extract enum declaration.
   * pos should be at 'enum' keyword (after optional 'const').
   */
  function extractEnum(declStart: number, isExported: boolean, isConst: boolean): Declaration {
    pos += 4 // skip 'enum'
    skipWhitespaceAndComments()

    const name = readIdent()
    skipWhitespaceAndComments()

    // Extract enum body (raw text)
    const _bodyStart = pos
    if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
      findMatchingClose(CH_LBRACE, CH_RBRACE)
    }

    // Use raw text for the whole enum (extractor does the same for enums)
    const rawText = sliceTrimmed(declStart, pos)
    const comments = extractLeadingComments(declStart)

    return {
      kind: 'enum',
      name,
      text: rawText,
      isExported,
      modifiers: isConst ? ['const'] : undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
  }

  /**
   * Extract class declaration and build DTS.
   * pos should be at 'class' keyword.
   */
  function extractClass(declStart: number, isExported: boolean, isAbstract: boolean, isDefault: boolean = false): Declaration {
    pos += 5 // skip 'class'
    skipWhitespaceAndComments()

    let name = (matchWord('extends') || matchWord('implements')) ? '' : readIdent()
    if (!name) {
      name = 'AnonymousClass'
      let suffix = 1
      while (source.includes(name)) name = `AnonymousClass_${suffix++}`
    }
    skipWhitespaceAndComments()

    const generics = extractGenerics()
    skipWhitespaceAndComments()

    // Extends clause
    let extendsClause = ''
    if (matchWord('extends')) {
      pos += 7
      skipWhitespaceAndComments()
      const extStart = pos
      let expectClassBody = matchWord('class')
      let angleDepth = 0
      let parenDepth = 0
      let bracketDepth = 0
      let braceDepth = 0
      while (pos < len) {
        if (skipNonCode())
          continue
        const ch = source.charCodeAt(pos)
        if (ch === CH_LANGLE)
          angleDepth++
        else if (ch === CH_RANGLE && !isArrowGT() && angleDepth > 0)
          angleDepth--
        else if (ch === CH_LPAREN)
          parenDepth++
        else if (ch === CH_RPAREN && parenDepth > 0)
          parenDepth--
        else if (ch === CH_LBRACKET)
          bracketDepth++
        else if (ch === CH_RBRACKET && bracketDepth > 0)
          bracketDepth--
        else if (ch === CH_LBRACE) {
          if (angleDepth === 0 && parenDepth === 0 && bracketDepth === 0 && braceDepth === 0) {
            if (expectClassBody) {
              expectClassBody = false
              braceDepth++
            }
            else {
              break
            }
          }
          else {
            braceDepth++
          }
        }
        else if (ch === CH_RBRACE && braceDepth > 0)
          braceDepth--
        else if (angleDepth === 0 && parenDepth === 0 && bracketDepth === 0 && braceDepth === 0 && !expectClassBody && matchWord('implements'))
          break
        pos++
      }
      extendsClause = sliceTrimmed(extStart, pos)
      const unwrappedExtends = stripBalancedOuterParens(extendsClause)
      if (unwrappedExtends.startsWith('class') && (unwrappedExtends.length === 5 || !isIdentChar(unwrappedExtends.charCodeAt(5)))) {
        const lowered = scopedClassExpression(unwrappedExtends)
        if (lowered?.startsWith('typeof ')) {
          extendsClause = lowered.slice(7)
        }
      }
    }

    // Implements clause
    let implementsList: string[] | undefined
    if (matchWord('implements')) {
      pos += 10
      skipWhitespaceAndComments()
      const implStart = pos
      let angleDepth = 0
      let parenDepth = 0
      let bracketDepth = 0
      let braceDepth = 0
      while (pos < len) {
        if (skipNonCode())
          continue
        const ch = source.charCodeAt(pos)
        if (ch === CH_LANGLE)
          angleDepth++
        else if (ch === CH_RANGLE && !isArrowGT() && angleDepth > 0)
          angleDepth--
        else if (ch === CH_LPAREN)
          parenDepth++
        else if (ch === CH_RPAREN && parenDepth > 0)
          parenDepth--
        else if (ch === CH_LBRACKET)
          bracketDepth++
        else if (ch === CH_RBRACKET && bracketDepth > 0)
          bracketDepth--
        else if (ch === CH_LBRACE) {
          if (angleDepth === 0 && parenDepth === 0 && bracketDepth === 0 && braceDepth === 0) break
          braceDepth++
        }
        else if (ch === CH_RBRACE && braceDepth > 0)
          braceDepth--
        pos++
      }
      const implText = sliceTrimmed(implStart, pos)
      if (implText)
        implementsList = implText.split(',').map(s => s.trim())
    }

    skipWhitespaceAndComments()

    // Extract class body and build DTS members
    const classBody = buildClassBodyDts(name)

    // Build DTS text. `export default class` keeps the `default`
    // qualifier and drops `declare` (the standard form for an
    // ambient default class export in a .d.ts file).
    const exportPrefix = isExported
      ? (isDefault ? 'export default ' : 'export declare ')
      : 'declare '
    const text = `${exportPrefix}${isAbstract ? 'abstract ' : ''}class ${name}${generics}${extendsClause ? ` extends ${extendsClause}` : ''}${implementsList && implementsList.length > 0 ? ` implements ${implementsList.join(', ')}` : ''} ${classBody}`
    const comments = extractLeadingComments(declStart)

    return {
      kind: 'class',
      name,
      text,
      isExported,
      isDefault,
      extends: extendsClause || undefined,
      implements: implementsList,
      generics: generics || undefined,
      modifiers: isAbstract ? ['abstract'] : undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
  }

  /** Build class body DTS (members only, no implementations) */
  /** Comments before the class member being read, for its `@defaultValue` doc. */
  let memberLeadingComments: string[] | undefined

  function buildClassBodyDts(name: string): string {
    if (pos >= len || source.charCodeAt(pos) !== CH_LBRACE)
      return '{}'

    pos++ // skip {
    const frame = { name, fields: new Map<string, string>(), pending: [] as Array<() => void>, isStatic: false }
    classFrames.push(frame)
    const members: string[] = []
    const privateMembers = new Set<string>()
    const getterIndices = new Map<string, number>()
    const pendingSetters: Array<{ key: string, memberIndex: number, modPrefix: string, memberName: string, paramName: string }> = []
    let ctorOverloadSigs = 0
    let methodOverloadSigs: Set<string> | undefined

    while (pos < len) {
      skipWhitespaceAndComments()
      if (pos >= len)
        break
      if (source.charCodeAt(pos) === CH_RBRACE) { pos++; break }

      // Skip semicolons
      if (source.charCodeAt(pos) === CH_SEMI) { pos++; continue }

      // A field's doc comment carries its @defaultValue.
      memberLeadingComments = extractLeadingComments(pos)

      // Skip leading class member decorators (single-line or multi-line: @dec, @a.b<T>(...), @(expr)())
      skipLeadingDecorators()
      if (pos >= len || source.charCodeAt(pos) === CH_RBRACE) {
        if (pos < len) pos++
        break
      }

      // Skip static blocks
      if (matchWord('static') && peekAfterWord('static') === CH_LBRACE) {
        pos += 6
        skipWhitespaceAndComments()
        findMatchingClose(CH_LBRACE, CH_RBRACE)
        continue
      }

      // Collect modifiers
      let isPrivate = false
      let isProtected = false
      let isStatic = false
      let isAbstract = false
      let isReadonly = false
      let isOverride = false
      let isAccessor = false
      let isAsync = false

      const modLoop = true
      while (modLoop) {
        skipWhitespaceAndComments()
        // Contextual words followed by a method/property continuation are
        // names, not modifiers (for example, `async(value: number)`).
        const start = pos
        const word = readIdent()
        pos = start
        if (word) {
          const next = peekAfterWord(word)
          if (next === CH_LPAREN || next === CH_LANGLE || next === CH_QUESTION
            || next === 33 /* ! */ || next === CH_COLON || next === CH_EQUAL
            || next === CH_SEMI || next === CH_RBRACE) break
        }
        if (matchWord('private')) { isPrivate = true; pos += 7; continue }
        if (matchWord('protected')) { isProtected = true; pos += 9; continue }
        if (matchWord('public')) { pos += 6; continue }
        if (matchWord('static')) { isStatic = true; pos += 6; continue }
        if (matchWord('abstract')) { isAbstract = true; pos += 8; continue }
        if (matchWord('readonly')) { isReadonly = true; pos += 8; continue }
        if (matchWord('override')) { isOverride = true; pos += 8; continue }
        if (matchWord('accessor')) { isAccessor = true; pos += 8; continue }
        if (matchWord('async')) {
          const afterAsync = pos + 5
          let lbPos = afterAsync
          let hasLb = false
          while (lbPos < len) {
            const lc = source.charCodeAt(lbPos)
            if (lc === CH_LF || lc === CH_CR) { hasLb = true; break }
            if (lc === CH_SPACE || lc === CH_TAB) lbPos++
            else if (lc === CH_SLASH && source.charCodeAt(lbPos + 1) === CH_SLASH) { hasLb = true; break }
            else if (lc === CH_SLASH && source.charCodeAt(lbPos + 1) === CH_STAR) {
              const closeC = source.indexOf('*/', lbPos + 2)
              const slice = source.slice(lbPos, closeC === -1 ? len : closeC)
              if (slice.includes('\n') || slice.includes('\r')) { hasLb = true; break }
              lbPos = closeC === -1 ? len : closeC + 2
            }
            else break
          }
          if (hasLb) break
          isAsync = true
          pos += 5
          continue
        }
        if (matchWord('declare')) { pos += 7; continue }
        break
      }

      skipWhitespaceAndComments()
      if (pos >= len || source.charCodeAt(pos) === CH_RBRACE)
        break

      // Keep private identity without exposing implementation signatures.
      const memberStart = pos
      frame.isStatic = isStatic
      if ((matchWord('get') || matchWord('set')) && isMemberNameStart(peekAfterWord(source.slice(pos, pos + 3)))) {
        pos += 3
        skipWhitespaceAndComments()
      }
      if (source.charCodeAt(pos) === CH_STAR) { pos++; skipWhitespaceAndComments() }
      const privateName = readMemberName()
      pos = memberStart
      const hashPrivate = privateName.startsWith('#')
      if (hashPrivate) isPrivate = true
      if (isPrivate && privateName && privateName !== 'constructor') {
        const stub = hashPrivate ? (isStatic ? '  static #private_static;' : '  #private;') : `  private ${isStatic ? 'static ' : ''}${isAccessor ? 'accessor ' : ''}${privateName};`
        const quoted = privateName[0] === '\'' || privateName[0] === '"'
        const canonicalName = quoted ? decodeStringLiteral(privateName) ?? privateName : privateName
        const identity = hashPrivate ? `${isStatic ? 'static' : 'instance'}#` : `${isStatic ? 'static:' : 'instance:'}${canonicalName}`
        if (!privateMembers.has(identity)) {
          privateMembers.add(identity)
          members.push(stub)
        }
      }

      // Visibility controls emission, not where a member ends. Consume private
      // headers, bodies and field initializers through the same parser as public
      // members so a following same-line declaration is not swallowed.
      const output = isPrivate ? [] : members

      // Build modifier prefix
      let modPrefix = '  '
      if (isProtected)
        modPrefix += 'protected '
      if (isStatic)
        modPrefix += 'static '
      if (isAbstract)
        modPrefix += 'abstract '
      if (isReadonly)
        modPrefix += 'readonly '
      if (isAccessor)
        modPrefix += 'accessor '

      // Detect member type
      if (matchWord('constructor')) {
        pos += 11
        skipWhitespaceAndComments()
        const rawParams = extractParamList()
        skipWhitespaceAndComments()

        // Parameter properties participate in class identity and public shape.
        extractParamProperties(rawParams, members)

        // Skip constructor body; strip implementation signature when overloads precede it.
        let hasBody = false
        if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
          hasBody = true
          findMatchingClose(CH_LBRACE, CH_RBRACE)
        }
        else if (pos < len && source.charCodeAt(pos) === CH_SEMI) {
          pos++
        }

        if (hasBody && ctorOverloadSigs > 0)
          continue
        if (!hasBody)
          ctorOverloadSigs++

        const dtsParams = buildDtsParams(rawParams)
        members.push(isPrivate ? '  private constructor();' : `  ${isProtected ? 'protected ' : ''}constructor${dtsParams};`)
      }
      else if (matchWord('get')) {
        pos += 3
        skipWhitespaceAndComments()
        // An accessor has a member name, including quoted/computed/private names.
        if (pos < len && isMemberNameStart(source.charCodeAt(pos))) {
          const memberName = readMemberName()
          // Filter private hash accessors (e.g., get #foo())
          if (memberName.startsWith('#')) {
            skipWhitespaceAndComments()
            if (pos < len && source.charCodeAt(pos) === CH_LPAREN)
              extractParamList()
            skipWhitespaceAndComments()
            extractReturnType()
            skipWhitespaceAndComments()
            if (pos < len && source.charCodeAt(pos) === CH_LBRACE)
              findMatchingClose(CH_LBRACE, CH_RBRACE)
            else if (pos < len && source.charCodeAt(pos) === CH_SEMI)
              pos++
            continue
          }
          skipWhitespaceAndComments()
          const rawGetParams = extractParamList()
          const getParams = rawGetParams.length > 2 && rawGetParams.slice(1, -1).trim().length > 0 ? buildDtsParams(rawGetParams) : '()'
          skipWhitespaceAndComments()
          let retType = extractReturnType()
          let getterBody: string | undefined
          skipWhitespaceAndComments()
          if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
            const bodyStart = pos + 1
            findMatchingClose(CH_LBRACE, CH_RBRACE)
            if (!retType && !isolatedDeclarations) {
              getterBody = source.slice(bodyStart, pos - 1)
              retType = inferFunctionBodyReturnType(getterBody, false, rawGetParams, value => scopedMemberExpression(value, isStatic))
            }
          }
          else if (pos < len && source.charCodeAt(pos) === CH_SEMI) {
            pos++
          }
          const index = output.length
          if (!isPrivate) getterIndices.set(isStatic ? `static:${memberName}` : memberName, members.length)
          output.push(`${modPrefix}get ${memberName}${getParams}: ${getterBody ? indentNestedType(retType) : retType || 'unknown'};`)
          if (getterBody) frame.pending.push(() => {
            const type = inferFunctionBodyReturnType(getterBody!, false, rawGetParams, value => scopedMemberExpression(value, isStatic))
            output[index] = `${modPrefix}get ${memberName}${getParams}: ${indentNestedType(type)};`
          })
        }
        else {
          // 'get' is used as a method name
          if (!isPrivate) methodOverloadSigs ??= new Set<string>()
          handleMethodOrProperty('get', modPrefix, isStatic, isReadonly, isAsync, output, isPrivate ? undefined : methodOverloadSigs)
        }
      }
      else if (matchWord('set')) {
        pos += 3
        skipWhitespaceAndComments()
        if (pos < len && isMemberNameStart(source.charCodeAt(pos))) {
          const memberName = readMemberName()
          // Filter private hash accessors (e.g., set #foo(value))
          if (memberName.startsWith('#')) {
            skipWhitespaceAndComments()
            if (pos < len && source.charCodeAt(pos) === CH_LPAREN)
              extractParamList()
            skipWhitespaceAndComments()
            if (pos < len && source.charCodeAt(pos) === CH_LBRACE)
              findMatchingClose(CH_LBRACE, CH_RBRACE)
            else if (pos < len && source.charCodeAt(pos) === CH_SEMI)
              pos++
            continue
          }
          skipWhitespaceAndComments()
          const rawParams = extractParamList()
          skipWhitespaceAndComments()
          // Skip body
          if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
            findMatchingClose(CH_LBRACE, CH_RBRACE)
          }
          else if (pos < len && source.charCodeAt(pos) === CH_SEMI) {
            pos++
          }
          const dtsParams = buildDtsParams(rawParams)
          if (!isPrivate && rawParams.length >= 2) {
            const rawInner = rawParams.slice(1, -1).trim()
            if (rawInner && /^[A-Za-z_$][\w$]*$/.test(rawInner)) {
              pendingSetters.push({
                key: isStatic ? `static:${memberName}` : memberName,
                memberIndex: members.length,
                modPrefix,
                memberName,
                paramName: rawInner,
              })
            }
          }
          output.push(`${modPrefix}set ${memberName}${dtsParams};`)
        }
        else {
          if (!isPrivate) methodOverloadSigs ??= new Set<string>()
          handleMethodOrProperty('set', modPrefix, isStatic, isReadonly, isAsync, output, isPrivate ? undefined : methodOverloadSigs)
        }
      }
      else {
        // Regular method or property
        const isGenerator = source.charCodeAt(pos) === CH_STAR
        if (isGenerator) { pos++; skipWhitespaceAndComments() }

        const memberName = readMemberName()
        if (!memberName) { skipClassMember(); continue }

        if (!isPrivate) methodOverloadSigs ??= new Set<string>()
        handleMethodOrPropertyAfterName(memberName, modPrefix, isStatic, isReadonly, isGenerator, isAbstract, isAsync, output, isPrivate ? undefined : methodOverloadSigs)
      }
    }

    for (const infer of frame.pending) infer()
    for (const setter of pendingSetters) {
      const getterIdx = getterIndices.get(setter.key)
      if (getterIdx === undefined) continue
      const getterLine = members[getterIdx]
      const gtype = extractGetterReturnType(getterLine)
      if (gtype && gtype !== 'unknown') {
        members[setter.memberIndex] = `${setter.modPrefix}set ${setter.memberName}(${setter.paramName}: ${gtype});`
      }
    }
    classFrames.pop()
    return members.length === 0 ? '{}' : `{\n${members.join('\n')}\n}`
  }

  function extractGetterReturnType(getterLine: string): string {
    // Locate the getter's parameter `(` outside any computed `[...]` or quoted member name.
    let i = 0
    let bracketDepth = 0
    while (i < getterLine.length) {
      const c = getterLine.charCodeAt(i)
      if (c === CH_SQUOTE || c === CH_DQUOTE) {
        i++
        while (i < getterLine.length && getterLine.charCodeAt(i) !== c) {
          if (getterLine.charCodeAt(i) === 92) i++
          i++
        }
      }
      else if (c === CH_LBRACKET) bracketDepth++
      else if (c === CH_RBRACKET && bracketDepth > 0) bracketDepth--
      else if (c === CH_LPAREN && bracketDepth === 0) break
      i++
    }
    if (i >= getterLine.length) return ''
    let depth = 0
    let close = -1
    for (; i < getterLine.length; i++) {
      const c = getterLine.charCodeAt(i)
      if (c === CH_SQUOTE || c === CH_DQUOTE) {
        i++
        while (i < getterLine.length && getterLine.charCodeAt(i) !== c) {
          if (getterLine.charCodeAt(i) === 92) i++
          i++
        }
        continue
      }
      if (c === CH_LPAREN) depth++
      else if (c === CH_RPAREN && --depth === 0) { close = i; break }
    }
    if (close === -1) return ''
    let after = close + 1
    while (after < getterLine.length && isWhitespace(getterLine.charCodeAt(after))) after++
    if (getterLine.charCodeAt(after) !== CH_COLON) return ''
    const end = getterLine.endsWith(';') ? getterLine.length - 1 : getterLine.length
    return getterLine.slice(after + 1, end).trim()
  }

  function isMemberNameStart(ch: number): boolean {
    return isIdentStart(ch) || (ch >= 48 && ch <= 57) || ch === CH_LBRACKET || ch === CH_HASH
      || ch === CH_SQUOTE || ch === CH_DQUOTE
  }

  /** Read an identifier, numeric literal, computed property, quoted name or private identifier. */
  function readMemberName(): string {
    if (pos >= len)
      return ''
    const ch = source.charCodeAt(pos)
    if (ch === CH_LBRACKET) {
      const start = pos
      findMatchingClose(CH_LBRACKET, CH_RBRACKET)
      return source.slice(start, pos)
    }
    if (ch === CH_HASH) {
      pos++
      return `#${readIdent()}`
    }
    if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
      const start = pos
      skipString(ch)
      return source.slice(start, pos)
    }
    if (ch >= 48 && ch <= 57) {
      const start = pos
      while (pos < len) {
        const c = source.charCodeAt(pos)
        if ((c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102) || c === 46 || c === 95 || c === 120 || c === 88 || c === 111 || c === 79 || c === 98 || c === 66 || c === 110) {
          pos++
        }
        else break
      }
      return source.slice(start, pos)
    }
    return readIdent()
  }

  /** Peek after a word using the same whitespace/comment rules as its header. */
  function peekAfterWord(word: string): number {
    const start = pos
    pos += word.length
    skipWhitespaceAndComments()
    const next = pos < len ? source.charCodeAt(pos) : 0
    pos = start
    return next
  }

  /** Skip a class member (to next member boundary) */
  function skipClassMember(): void {
    let depth = 0
    while (pos < len) {
      if (skipNonCode())
        continue
      const ch = source.charCodeAt(pos)
      if (ch === CH_LBRACE || ch === CH_LPAREN) {
        depth++
      }
      else if (ch === CH_RBRACE || ch === CH_RPAREN) {
        if (depth === 0)
          return // hit end of class body
        depth--
      }
      else if (ch === CH_SEMI && depth === 0) { pos++; return }
      if (depth === 0 && checkASIMember())
        return
      pos++
    }
  }

  /** Handle a method or property after we know it starts with a name-like word */
  function handleMethodOrProperty(nameWord: string, modPrefix: string, isStatic: boolean, isReadonly: boolean, isAsync: boolean, members: string[], methodOverloadSigs?: Set<string>): void {
    handleMethodOrPropertyAfterName(nameWord, modPrefix, isStatic, isReadonly, false, false, isAsync, members, methodOverloadSigs)
  }

  /** Handle method or property after reading the member name */
  function handleMethodOrPropertyAfterName(memberName: string, modPrefix: string, isStatic: boolean, isReadonly: boolean, isGenerator: boolean, isAbstract: boolean, isAsync: boolean, members: string[], methodOverloadSigs?: Set<string>): void {
    const leadingComments = memberLeadingComments
    memberLeadingComments = undefined
    let afterNamePos = pos
    skipWhitespaceAndComments()
    if (pos >= len)
      return

    const ch = source.charCodeAt(pos)

    // Optional marker ?
    let isOptional = false
    if (ch === CH_QUESTION) {
      isOptional = true
      pos++
      afterNamePos = pos
      skipWhitespaceAndComments()
    }

    // Exclamation mark (definite assignment)
    if (pos < len && source.charCodeAt(pos) === 33) { // !
      pos++
      afterNamePos = pos
      skipWhitespaceAndComments()
    }

    const nextCh = pos < len ? source.charCodeAt(pos) : 0
    const triviaAfterName = source.slice(afterNamePos, pos)
    const crossedNewline = triviaAfterName.includes('\n') || triviaAfterName.includes('\r')

    if (nextCh === CH_LPAREN || nextCh === CH_LANGLE) {
      // Method
      const generics = nextCh === CH_LANGLE ? extractGenerics() : ''
      skipWhitespaceAndComments()
      const rawParams = extractParamList()
      skipWhitespaceAndComments()

      let retType = extractReturnType()
      let inferredBody: string | undefined
      const hasExplicitReturnType = retType.length > 0
      if (!retType) {
        if (isAsync && isGenerator)
          retType = 'AsyncGenerator<unknown, void, unknown>'
        else if (isGenerator)
          retType = 'Generator<unknown, void, unknown>'
        else if (isAsync)
          retType = 'Promise<void>'
        else retType = 'void'
      }

      // Skip method body
      skipWhitespaceAndComments()
      if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
        const bodyStart = pos + 1
        findMatchingClose(CH_LBRACE, CH_RBRACE)
        if (methodOverloadSigs?.has(isStatic ? `static:${memberName}` : memberName))
          return
        // As for functions: an unannotated method returns what its body does,
        // in isolated mode too, rather than being declared `void` unread.
        if (!hasExplicitReturnType && isGenerator) {
          inferredBody = source.slice(bodyStart, pos - 1)
          retType = inferGeneratorBodyReturnType(inferredBody, isAsync, rawParams, value => scopedMemberExpression(value, isStatic))
        }
        else if (!hasExplicitReturnType) {
          inferredBody = source.slice(bodyStart, pos - 1)
          retType = inferFunctionBodyReturnType(inferredBody, isAsync, rawParams, value => scopedMemberExpression(value, isStatic))
        }
      }
      else {
        if (pos < len && source.charCodeAt(pos) === CH_SEMI) {
          pos++
        }
        if (!isAbstract && methodOverloadSigs) {
          methodOverloadSigs.add(isStatic ? `static:${memberName}` : memberName)
        }
      }

      const dtsParams = buildDtsParams(rawParams)
      const optMark = isOptional ? '?' : ''
      // No `*` on a generator method. A declaration file is an ambient context
      // and TypeScript rejects `*method(): Generator<T>` there with TS1221 -
      // which fails the whole file, so one generator method takes out every type
      // the package ships. Nothing is lost: `retType` above is already resolved
      // to Generator<...> / AsyncGenerator<...> when the source did not annotate.
      const memberIndex = members.length
      members.push(`${modPrefix}${memberName}${optMark}${generics}${dtsParams}: ${inferredBody ? indentNestedType(retType) : retType};`)
      if (inferredBody) classFrames.at(-1)?.pending.push(() => {
        const type = isGenerator
          ? inferGeneratorBodyReturnType(inferredBody!, isAsync, rawParams, value => scopedMemberExpression(value, isStatic))
          : inferFunctionBodyReturnType(inferredBody!, isAsync, rawParams, value => scopedMemberExpression(value, isStatic))
        members[memberIndex] = `${modPrefix}${memberName}${optMark}${generics}${dtsParams}: ${indentNestedType(type)};`
      })
    }
    else if (nextCh === CH_COLON || nextCh === CH_EQUAL || nextCh === CH_SEMI || nextCh === CH_RBRACE || nextCh === CH_LF || nextCh === CH_CR || crossedNewline) {
      // Property
      let type = ''
      if (nextCh === CH_COLON) {
        pos++ // skip :
        skipWhitespaceAndComments()
        const typeStart = pos
        let depth = 0
        while (pos < len) {
          if (skipNonCode())
            continue
          const tc = source.charCodeAt(pos)
          if (tc === CH_LPAREN || tc === CH_LBRACE || tc === CH_LBRACKET || tc === CH_LANGLE) {
            depth++
          }
          else if (tc === CH_RPAREN || tc === CH_RBRACE || tc === CH_RBRACKET || (tc === CH_RANGLE && !isArrowGT())) {
            if (depth === 0)
              break
            depth--
          }
          else if (depth === 0 && (tc === CH_SEMI || tc === CH_COMMA)) {
            break
          }
          else if (depth === 0 && tc === CH_EQUAL && !isArrowEq()) {
            break
          }
          if (depth === 0 && checkASIMember())
            break
          pos++
        }
        type = sliceTrimmed(typeStart, pos)
      }

      // Capture initializer
      let initText = ''
      if (pos < len && source.charCodeAt(pos) === CH_EQUAL) {
        // Fast path: with isolatedDeclarations + explicit type, skip initializer entirely
        if (isolatedDeclarations && type) {
          // Skip past = and find ; or end of member
          pos++ // skip =
          let depth = 0
          while (pos < len) {
            if (skipNonCode())
              continue
            const ic = source.charCodeAt(pos)
            if (ic === CH_LPAREN || ic === CH_LBRACE || ic === CH_LBRACKET)
              depth++
            else if (ic === CH_RPAREN || ic === CH_RBRACE || ic === CH_RBRACKET) {
              if (depth === 0 && ic === CH_RBRACE) break
              depth--
            }
            else if (depth === 0 && ic === CH_SEMI) break
            if (depth === 0 && checkASIMember()) break
            pos++
          }
        }
        else {
          pos++ // skip =
          skipWhitespaceAndComments()
          const initStart = pos
          let depth = 0
          while (pos < len) {
            if (skipNonCode())
              continue
            const ic = source.charCodeAt(pos)
            if (ic === CH_LPAREN || ic === CH_LBRACE || ic === CH_LBRACKET) {
              depth++
            }
            else if (ic === CH_RPAREN || ic === CH_RBRACE || ic === CH_RBRACKET) {
              if (depth === 0 && ic === CH_RBRACE)
                break
              depth--
            }
            else if (depth === 0 && ic === CH_SEMI) {
              break
            }
            if (depth === 0 && checkASIMember())
              break
            pos++
          }
          initText = sliceTrimmed(initStart, pos)
        } // end else (non-isolatedDeclarations path)
      }

      if (pos < len && source.charCodeAt(pos) === CH_SEMI)
        pos++

      const annotated = type.length > 0
      if (!type) {
        if (initText) {
          const asType = extractSatisfiesType(initText) ?? extractAssertion(initText)
          if (asType) {
            type = asType
          }
          else if (initText.startsWith('new ')) {
            // Constructed instances keep their type arguments regardless of
            // field mutability or the literal-narrowing modifiers below.
            type = deferClassInitializer(initText)
          }
          else {
            // `as const` always narrows to the literal type (like tsc), no
            // matter the modifiers; otherwise static-readonly ("const-like")
            // fields narrow, as does any readonly field holding a primitive
            // literal (tsc types `readonly name = 'x'` as `'x'`), and plain
            // fields widen.
            const strippedConst = stripTrailingAsConst(initText)
            const isConstAssertion = strippedConst !== null
            const inferredValue = strippedConst ?? initText
            if (isConstAssertion && inferredValue.length >= 2 && (inferredValue[0] === '{' || inferredValue[0] === '[')) {
              type = indentNestedType(inferNarrowType(initText, true, false, 0))
            }
            else {
              const isConstLike = isReadonly && (isStatic || isPrimitiveLiteralText(inferredValue))
              type = (isConstAssertion || isConstLike) ? inferLiteralType(inferredValue) : inferTypeFromDefault(inferredValue)
              if ((isConstAssertion || isConstLike) && type === 'unknown') type = inferTypeFromDefault(inferredValue)
              if (type === 'unknown' && isEntityNameText(inferredValue) && !inferredValue.includes('.')) type = deferClassInitializer(inferredValue, true)
            }
          }
        }
        else {
          type = 'unknown'
        }
      }

      const optMark = isOptional ? '?' : ''
      classFrames.at(-1)?.fields.set(`${isStatic ? 'static:' : ''}${memberName}`, isOptional ? `(${type}) | undefined` : type)
      const doc = keepComments && !annotated && initText ? classFieldDefaultDoc(leadingComments, initText, type) : ''
      members.push(`${doc}${modPrefix}${memberName}${optMark}: ${type};`)
    }
    else {
      // Unknown member, skip it
      skipClassMember()
    }
  }

  /** Whether a parameter has an initializer at depth 0 (`x: T = d`, not `x: (a?: T) => U`). */
  function hasTopLevelDefault(param: string): boolean {
    let depth = 0
    for (let i = 0; i < param.length; i++) {
      const ch = param.charCodeAt(i)
      if (ch === CH_LPAREN || ch === CH_LBRACE || ch === CH_LBRACKET || ch === CH_LANGLE) depth++
      else if (ch === CH_RPAREN || ch === CH_RBRACE || ch === CH_RBRACKET || (ch === CH_RANGLE && param.charCodeAt(i - 1) !== CH_EQUAL)) depth--
      else if (ch === CH_EQUAL && depth === 0 && param.charCodeAt(i + 1) !== CH_RANGLE && param.charCodeAt(i + 1) !== CH_EQUAL)
        return true
    }
    return false
  }

  /** Extract parameter properties from constructor params */
  function extractParamProperties(rawParams: string, members: string[]): void {
    const inner = rawParams.slice(1, -1).trim()
    if (!inner)
      return

    // Simple split by comma at depth 0
    const params: string[] = []
    let start = 0
    let depth = 0
    let angleDepth = 0
    let inDefault = false
    let inStr = false
    let strCh = 0
    const rawParamTexts: string[] = []
    for (let i = 0; i <= inner.length; i++) {
      if (i === inner.length) {
        rawParamTexts.push(inner.slice(start))
        params.push(stripParamComments(inner.slice(start).trim()))
        break
      }
      const ch = inner.charCodeAt(i)
      if (inStr) {
        if (ch === CH_BACKSLASH) { i++; continue }
        if (ch === strCh)
          inStr = false
        continue
      }
      // Comments are skipped for the same reason as in buildDtsParams: prose
      // can hold an unmatched quote or a comma.
      if (ch === CH_SLASH && i + 1 < inner.length) {
        const nc = inner.charCodeAt(i + 1)
        if (nc === CH_STAR) {
          i += 2
          while (i + 1 < inner.length && !(inner.charCodeAt(i) === CH_STAR && inner.charCodeAt(i + 1) === CH_SLASH)) i++
          i++
          continue
        }
        if (nc === CH_SLASH) {
          while (i < inner.length && inner.charCodeAt(i) !== 10 /* \n */) i++
          continue
        }
      }
      if (ch === CH_SQUOTE || ch === CH_DQUOTE || ch === CH_BACKTICK) { inStr = true; strCh = ch; continue }
      if (ch === CH_LPAREN || ch === CH_LBRACE || ch === CH_LBRACKET) {
        depth++
      }
      else if (ch === CH_RPAREN || ch === CH_RBRACE || ch === CH_RBRACKET) {
        if (depth > 0) depth--
      }
      else if (ch === CH_LANGLE) {
        if (!inDefault) {
          angleDepth++
        }
        else if (depth === 0) {
          const close = findDefaultGenericClose(inner, i)
          if (close !== -1) i = close
        }
      }
      else if (ch === CH_RANGLE && !(i > 0 && inner.charCodeAt(i - 1) === CH_EQUAL)) {
        if (!inDefault && angleDepth > 0) angleDepth--
      }
      else if (ch === CH_EQUAL && depth === 0 && angleDepth === 0 && !inDefault
        && inner.charCodeAt(i + 1) !== CH_RANGLE && inner.charCodeAt(i + 1) !== CH_EQUAL) {
        inDefault = true
      }
      else if (ch === CH_COMMA && depth === 0 && angleDepth === 0) {
        rawParamTexts.push(inner.slice(start, i))
        params.push(stripParamComments(inner.slice(start, i).trim()))
        start = i + 1
        inDefault = false
      }
    }

    for (const [paramIndex, param] of params.entries()) {
      let p = param.startsWith('@') ? stripLeadingParamDecorators(param) : param
      let hasPublic = false
      let hasProtected = false
      let hasPrivate = false
      let hasReadonly = false
      let hasOverride = false

      while (p.length > 0) {
        let modLen = 0
        if (p.startsWith('public') && p.length > 6 && !isIdentChar(p.charCodeAt(6))) modLen = 6
        else if (p.startsWith('protected') && p.length > 9 && !isIdentChar(p.charCodeAt(9))) modLen = 9
        else if (p.startsWith('private') && p.length > 7 && !isIdentChar(p.charCodeAt(7))) modLen = 7
        else if (p.startsWith('readonly') && p.length > 8 && !isIdentChar(p.charCodeAt(8))) modLen = 8
        else if (p.startsWith('override') && p.length > 8 && !isIdentChar(p.charCodeAt(8))) modLen = 8
        else break
        const rest = p.slice(modLen).trimStart()
        if (!rest || rest[0] === ':' || rest[0] === '=' || rest[0] === ',' || rest[0] === '?') break
        if (modLen === 6) hasPublic = true
        else if (modLen === 9) hasProtected = true
        else if (modLen === 7) hasPrivate = true
        else if (p[0] === 'r') hasReadonly = true
        else hasOverride = true
        p = rest
      }

      if (!hasPublic && !hasProtected && !hasPrivate && !hasReadonly && !hasOverride)
        continue

      const mods: string[] = []
      if (hasPrivate) mods.push('private')
      if (hasPublic) mods.push('public')
      if (hasProtected) mods.push('protected')
      if (hasReadonly) mods.push('readonly')

      const modText = mods.length > 0 ? `${mods.join(' ')} ` : ''

      // Parse name: type = default
      let dtsParam = buildSingleDtsParam(p)
      // A default makes the PARAMETER optional, never the property: the
      // initializer always assigns it, so TypeScript declares it required.
      const nameEnd = p.search(/[?:=]/)
      if (nameEnd !== -1 && p.charCodeAt(nameEnd) !== 63 /* ? */ && hasTopLevelDefault(p))
        dtsParam = dtsParam.replace(/^([\w$]+)\?:/, '$1:')
      // An unannotated `public x = 1` documents its initializer on the field.
      let doc = ''
      if (keepComments && !hasPrivate && nameEnd !== -1 && p.charCodeAt(nameEnd) === CH_EQUAL) {
        const initializer = p.slice(nameEnd + 1)
        doc = classFieldDefaultDoc(leadingSourceComments(rawParamTexts[paramIndex]), initializer, inferTypeFromDefault(initializer))
      }
      members.push(hasPrivate ? `  private ${dtsParam.split(/[?:]/, 1)[0]};` : `${doc}  ${modText}${dtsParam};`)
    }
  }

  /**
   * Build DTS text for namespace/module body by processing inner declarations.
   * Strips function bodies, processes const types, keeps interfaces/types as-is.
   */
  function buildNamespaceBodyDts(indent: string = '  ', name = '', ambient = false): string {
    if (pos >= len || source.charCodeAt(pos) !== CH_LBRACE)
      return '{}'
    pos++ // skip {
    const parent = activeConstructorNamespaces.at(-1)?.path
    const scope = { path: parent ? `${parent}.${name}` : name, bindings: new Map<string, ConstructorBinding>(), exports: new Set<string>(), annotatedValues: new Set<string>(), ambient: ambient || activeConstructorNamespaces.at(-1)?.ambient === true }
    constructorNamespaces.push(scope)
    activeConstructorNamespaces.push(scope)

    const lines: string[] = []
    const nsEnumConstants = new Map<string, string | number>()

    while (pos < len) {
      skipWhitespaceAndComments()
      if (pos >= len)
        break
      if (source.charCodeAt(pos) === CH_RBRACE) { pos++; break }
      if (source.charCodeAt(pos) === CH_SEMI) { pos++; continue }

      // Check for export keyword
      let hasExport = false
      if (matchWord('export')) {
        hasExport = true
        pos += 6
        skipWhitespaceAndComments()
      }

      // Check for declare keyword
      let hasDeclare = false
      if (matchWord('declare')) {
        hasDeclare = true
        pos += 7
        skipWhitespaceAndComments()
      }

      const prefix = hasExport ? 'export ' : ''

      if (matchWord('function') || (matchWord('async') && peekAfterKeyword('async', 'function'))) {
        // Function: extract signature, skip body
        let isAsync = false
        if (matchWord('async')) {
          isAsync = true
          pos += 5
          skipWhitespaceAndComments()
        }
        pos += 8 // function
        skipWhitespaceAndComments()
        const isGen = pos < len && source.charCodeAt(pos) === CH_STAR
        if (isGen) { pos++; skipWhitespaceAndComments() }
        const fname = readIdent()
        skipWhitespaceAndComments()
        const generics = extractGenerics()
        skipWhitespaceAndComments()
        const rawParams = extractParamList()
        skipWhitespaceAndComments()
        let retType = extractReturnType()
        const hasExplicitRet = retType.length > 0
        if (!hasExplicitRet) {
          if (isAsync && isGen) retType = 'AsyncGenerator<unknown, void, unknown>'
          else if (isGen) retType = 'Generator<unknown, void, unknown>'
          else retType = isAsync ? 'Promise<void>' : 'void'
        }
        skipWhitespaceAndComments()
        if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
          const fnBodyStart = pos + 1
          findMatchingClose(CH_LBRACE, CH_RBRACE)
          if (!hasExplicitRet && isGen) {
            retType = inferGeneratorBodyReturnType(source.slice(fnBodyStart, pos - 1), isAsync, rawParams, scopedClassExpression)
          }
        }
        else if (pos < len && source.charCodeAt(pos) === CH_SEMI)
          pos++
        const dtsParams = buildDtsParams(rawParams)
        lines.push(`${indent}${prefix}function ${fname}${generics}${dtsParams}: ${retType};`)
      }
      else if (matchWord('const') || matchWord('let') || matchWord('var') || (matchWord('using') && isUsingBinding()) || (matchWord('await') && isAwaitUsingBinding())) {
        let kw = 'const'
        if (matchWord('await')) {
          pos += 5
          skipWhitespaceAndComments()
          pos += 5 // using
        }
        else if (matchWord('using')) {
          pos += 5
        }
        else {
          kw = matchWord('const') ? 'const' : matchWord('let') ? 'let' : 'var'
          pos += kw.length
        }
        skipWhitespaceAndComments()
        if (kw === 'const' && matchWord('enum')) {
          pos += 4
          skipWhitespaceAndComments()
          const ceName = readIdent()
          skipWhitespaceAndComments()
          const rawCeBody = (pos < len && source.charCodeAt(pos) === CH_LBRACE) ? extractBraceBlock() : '{}'
          let ceBody = rawCeBody
          if (!scope.ambient && !hasDeclare && rawCeBody.length > 2) {
            const lowered = lowerEnumBody(rawCeBody, ceName, nsEnumConstants)
            ceBody = lowered.body
            for (const [m, v] of lowered.members) {
              if (typeof v === 'string' || typeof v === 'number') nsEnumConstants.set(`${ceName}.${m}`, v)
            }
          }
          lines.push(`${indent}${prefix}const enum ${ceName} ${ceBody}`)
          continue
        }
        while (pos < len) {
          skipWhitespaceAndComments()
          const vname = readIdent()
          scope.bindings.set(vname, 'value')
          if (hasExport || scope.ambient) scope.exports.add(vname)
          if (!vname) { skipToStatementEnd(true); break }
          skipWhitespaceAndComments()

          let vtype = ''
          if (pos < len && source.charCodeAt(pos) === CH_COLON) {
            pos++
            skipWhitespaceAndComments()
            const ts = pos
            let depth = 0
            while (pos < len) {
              if (skipNonCode())
                continue
              const tc = source.charCodeAt(pos)
              if (tc === CH_LPAREN || tc === CH_LBRACE || tc === CH_LBRACKET || tc === CH_LANGLE)
                depth++
              else if (tc === CH_RBRACE && depth === 0)
                break // closes the namespace: `{ export const x = 1 }`
              else if (tc === CH_RPAREN || tc === CH_RBRACE || tc === CH_RBRACKET || (tc === CH_RANGLE && !isArrowGT()))
                depth--
              else if (depth === 0 && (tc === CH_SEMI || tc === CH_COMMA))
                break
              else if (depth === 0 && tc === CH_EQUAL && !isArrowEq())
                break
              if (depth === 0 && checkASITopLevel())
                break
              pos++
            }
            vtype = sliceTrimmed(ts, pos)
          }

          if (vtype) scope.annotatedValues.add(vname)
          let initText = ''
          if (pos < len && source.charCodeAt(pos) === CH_EQUAL) {
            pos++
            skipWhitespaceAndComments()
            const is2 = pos
            let depth = 0
            while (pos < len) {
              if (skipNonCode())
                continue
              const ic = source.charCodeAt(pos)
              if (ic === CH_LPAREN || ic === CH_LBRACE || ic === CH_LBRACKET || ic === CH_LANGLE)
                depth++
              else if (ic === CH_RBRACE && depth === 0)
                break // closes the namespace: `{ export const x = 1 }`
              else if (ic === CH_RPAREN || ic === CH_RBRACE || ic === CH_RBRACKET || (ic === CH_RANGLE && !isArrowGT()))
                depth--
              else if (depth === 0 && (ic === CH_SEMI || ic === CH_COMMA))
                break
              if (depth === 0 && checkASITopLevel())
                break
              pos++
            }
            initText = sliceTrimmed(is2, pos)
          }
          const hasMore = pos < len && source.charCodeAt(pos) === CH_COMMA
          if (hasMore) pos++
          else if (pos < len && source.charCodeAt(pos) === CH_SEMI) pos++

          if (!vtype && initText) {
            const asType = extractSatisfiesType(initText) ?? extractAssertion(initText)
            if (asType) {
              vtype = asType
            }
            else if (kw === 'const') {
              vtype = inferLiteralType(initText)
              if (vtype === 'unknown') vtype = inferTypeFromDefault(initText)
            }
            else {
              vtype = inferTypeFromDefault(initText)
            }
          }
          if (!vtype)
            vtype = 'unknown'
          lines.push(`${indent}${prefix}${kw} ${vname}: ${vtype};`)
          if (!hasMore) break
        }
      }
      else if (matchWord('interface')) {
        pos += 9
        skipWhitespaceAndComments()
        const iname = readIdent()
        skipWhitespaceAndComments()
        const generics = extractGenerics()
        skipWhitespaceAndComments()
        // Extends clause. Consume the keyword and scan the heritage types with
        // angle-depth tracking — the same shape as the top-level
        // extractInterface — so `Container<{ x: number }>` doesn't end the
        // clause at the '{' inside its type arguments. The previous scan
        // sliced the raw `extends …` text and re-emitted it without a
        // separating space, producing `Nameextends Base`.
        let ext = ''
        if (matchWord('extends')) {
          pos += 7
          skipWhitespaceAndComments()
          const extStart = pos
          let depth = 0
          while (pos < len) {
            if (skipNonCode())
              continue
            const ch = source.charCodeAt(pos)
            if (ch === CH_LANGLE)
              depth++
            else if (ch === CH_RANGLE && !isArrowGT())
              depth--
            else if (ch === CH_LBRACE && depth === 0)
              break
            pos++
          }
          ext = sliceTrimmed(extStart, pos)
        }
        const body = cleanBraceBlock(extractBraceBlock())
        lines.push(`${indent}${prefix}interface ${iname}${generics}${ext ? ` extends ${ext}` : ''} ${body}`)
      }
      else if (matchWord('type')) {
        const typeStart = pos
        pos += 4
        skipWhitespaceAndComments()
        if (hasExport && pos < len && (source.charCodeAt(pos) === CH_LBRACE || source.charCodeAt(pos) === CH_STAR)) {
          skipToStatementEnd(true)
          let reexpText = sliceTrimmed(typeStart, pos)
          if (reexpText.charCodeAt(reexpText.length - 1) === CH_SEMI) reexpText = reexpText.slice(0, -1)
          if (reexpText) lines.push(`${indent}export ${reexpText};`)
          continue
        }
        const tname = readIdent()
        skipWhitespaceAndComments()
        const generics = extractGenerics()
        skipWhitespaceAndComments()
        if (pos < len && source.charCodeAt(pos) === CH_EQUAL) {
          pos++
          skipWhitespaceAndComments()
          const ts = pos
          let depth = 0
          while (pos < len) {
            if (skipNonCode())
              continue
            const tc = source.charCodeAt(pos)
            if (tc === CH_LPAREN || tc === CH_LBRACE || tc === CH_LBRACKET || tc === CH_LANGLE)
              depth++
            else if (tc === CH_RBRACE && depth === 0)
              break // closes the namespace: `{ export const x = 1 }`
            else if (tc === CH_RPAREN || tc === CH_RBRACE || tc === CH_RBRACKET || (tc === CH_RANGLE && !isArrowGT()))
              depth--
            else if (depth === 0 && tc === CH_SEMI)
              break
            if (depth === 0 && checkASITopLevel())
              break
            pos++
          }
          const typeBody = sliceTrimmed(ts, pos)
          if (pos < len && source.charCodeAt(pos) === CH_SEMI)
            pos++
          lines.push(`${indent}${prefix}type ${tname}${generics} = ${typeBody}`)
        }
      }
      else if (matchWord('abstract') || matchWord('class')) {
        let isAbs = false
        if (matchWord('abstract')) {
          isAbs = true
          pos += 8
          skipWhitespaceAndComments()
        }
        if (matchWord('class')) {
          pos += 5
          skipWhitespaceAndComments()
          const cname = readIdent()
          skipWhitespaceAndComments()
          const generics = extractGenerics()
          skipWhitespaceAndComments()
          const hStart = pos
          let hAngle = 0
          let hParen = 0
          let hBracket = 0
          let hBrace = 0
          while (pos < len) {
            if (skipNonCode())
              continue
            const hch = source.charCodeAt(pos)
            if (hch === CH_LANGLE)
              hAngle++
            else if (hch === CH_RANGLE && !isArrowGT() && hAngle > 0)
              hAngle--
            else if (hch === CH_LPAREN)
              hParen++
            else if (hch === CH_RPAREN && hParen > 0)
              hParen--
            else if (hch === CH_LBRACKET)
              hBracket++
            else if (hch === CH_RBRACKET && hBracket > 0)
              hBracket--
            else if (hch === CH_LBRACE) {
              if (hAngle === 0 && hParen === 0 && hBracket === 0 && hBrace === 0) break
              hBrace++
            }
            else if (hch === CH_RBRACE && hBrace > 0)
              hBrace--
            pos++
          }
          const heritage = sliceTrimmed(hStart, pos)
          const hText = heritage ? ` ${heritage}` : ''
          scope.bindings.set(cname, 'class')
          if (hasExport || scope.ambient) scope.exports.add(cname)
          const body = buildClassBodyDts(cname)
          lines.push(`${indent}${prefix}${isAbs ? 'abstract ' : ''}class ${cname}${generics}${hText} ${body}`)
        }
        else {
          skipToStatementEnd(true)
        }
      }
      else if (matchWord('enum')) {
        pos += 4
        skipWhitespaceAndComments()
        const ename = readIdent()
        skipWhitespaceAndComments()
        const rawBody = extractBraceBlock()
        let body = rawBody
        if (!scope.ambient && !hasDeclare && rawBody.length > 2) {
          const lowered = lowerEnumBody(rawBody, ename, nsEnumConstants)
          body = lowered.body
          for (const [m, v] of lowered.members) {
            if (typeof v === 'string' || typeof v === 'number') nsEnumConstants.set(`${ename}.${m}`, v)
          }
        }
        lines.push(`${indent}${prefix}enum ${ename} ${body}`)
      }
      else if (matchWord('namespace') || matchWord('module')) {
        const kw = matchWord('namespace') ? 'namespace' : 'module'
        pos += kw.length
        skipWhitespaceAndComments()
        const nsStart = pos
        const nsFirst = readIdent()
        let nsEnd = pos
        while (true) {
          const dotSaved = pos
          skipWhitespaceAndComments()
          if (pos < len && source.charCodeAt(pos) === CH_DOT) {
            pos++
            skipWhitespaceAndComments()
            const seg = readIdent()
            if (seg) {
              nsEnd = pos
              continue
            }
          }
          pos = dotSaved
          break
        }
        const nname = nsFirst ? source.slice(nsStart, nsEnd) : nsFirst
        if (!scope.bindings.has(nsFirst)) scope.bindings.set(nsFirst, 'namespace')
        if (hasExport || scope.ambient) scope.exports.add(nsFirst)
        skipWhitespaceAndComments()
        const body = buildNamespaceBodyDts(indent, nname, hasDeclare)
        lines.push(`${indent}${prefix}${kw} ${nname} ${body}`)
      }
      else if (hasExport && matchWord('default')) {
        // export default <identifier/expression>;
        pos += 7
        skipWhitespaceAndComments()
        const defStart = pos
        skipToStatementEnd(true)
        let defText = sliceTrimmed(defStart, pos)
        if (defText.charCodeAt(defText.length - 1) === CH_SEMI) defText = defText.slice(0, -1)
        if (defText) {
          lines.push(`${indent}export default ${defText};`)
        }
      }
      else if (!hasExport && matchWord('import')) {
        const impStart = pos
        skipToStatementEnd(true)
        let impText = sliceTrimmed(impStart, pos)
        if (impText.charCodeAt(impText.length - 1) === CH_SEMI) impText = impText.slice(0, -1)
        if (impText) lines.push(`${indent}${impText};`)
      }
      else if (hasExport && pos < len && (source.charCodeAt(pos) === CH_LBRACE || source.charCodeAt(pos) === CH_STAR || source.charCodeAt(pos) === CH_EQUAL)) {
        const expStart = pos
        skipToStatementEnd(true)
        let expText = sliceTrimmed(expStart, pos)
        if (expText.charCodeAt(expText.length - 1) === CH_SEMI) expText = expText.slice(0, -1)
        if (expText) lines.push(`${indent}export ${expText};`)
      }
      else if (!hasExport && (source.charCodeAt(pos) === CH_SQUOTE || source.charCodeAt(pos) === CH_DQUOTE || source.charCodeAt(pos) === CH_BACKTICK)) {
        // Skip string expression statements like 'use strict'
        skipToStatementEnd(true)
      }
      else {
        // Unknown declaration or expression, skip
        skipToStatementEnd(true)
      }
    }

    activeConstructorNamespaces.pop()
    if (lines.length === 0)
      return '{}'
    return `{\n${lines.join('\n')}\n}`
  }

  /** Peek ahead to check if word2 follows word1 */
  function peekAfterKeyword(word1: string, word2: string): boolean {
    let p = pos + word1.length
    while (p < len && isWhitespace(source.charCodeAt(p))) p++
    for (let i = 0; i < word2.length; i++) {
      if (p + i >= len || source.charCodeAt(p + i) !== word2.charCodeAt(i))
        return false
    }
    return p + word2.length >= len || !isIdentChar(source.charCodeAt(p + word2.length))
  }

  /**
   * Extract module/namespace declaration.
   * pos should be at 'module' or 'namespace' keyword.
   */
  function extractModule(declStart: number, isExported: boolean, keyword: string): Declaration {
    pos += keyword.length // skip module/namespace
    skipWhitespaceAndComments()

    // Read name (could be quoted for ambient modules)
    let name = ''
    const ch = source.charCodeAt(pos)
    if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
      const quoteStart = pos
      skipString(ch)
      name = source.slice(quoteStart, pos)
    }
    else {
      name = readIdent()
      // Handle dotted names (A.B.C)
      while (pos < len && source.charCodeAt(pos) === CH_DOT) {
        pos++
        name += `.${readIdent()}`
      }
    }

    skipWhitespaceAndComments()

    // Body - process inner declarations for DTS
    const isAmbient = name.startsWith('\'') || name.startsWith('"')
    const hasBody = pos < len && source.charCodeAt(pos) === CH_LBRACE
    const isShorthandAmbient = isAmbient && !hasBody
    let body: string
    if (hasBody) {
      const header = tokenizeDeclarationSyntax(source.slice(declStart, pos))
      const keywordIndex = header.findIndex(token => token.kind === 'word' && ['namespace', 'module'].includes(source.slice(declStart + token.start, declStart + token.end)))
      const ambient = header.slice(0, keywordIndex).some(token => token.kind === 'word' && source.slice(declStart + token.start, declStart + token.end) === 'declare')
      body = buildNamespaceBodyDts('  ', name, ambient)
    }
    else if (isShorthandAmbient) {
      if (pos < len && source.charCodeAt(pos) === CH_SEMI) pos++
      body = ';'
    }
    else {
      body = '{}'
    }

    // Build DTS text
    const text = isShorthandAmbient
      ? `${isExported ? 'export ' : ''}declare ${keyword} ${name};`
      : `${isExported ? 'export ' : ''}declare ${keyword} ${name} ${body}`
    const comments = extractLeadingComments(declStart)

    return {
      kind: 'module',
      name,
      text,
      isExported,
      moduleForm: isAmbient ? 'quoted' : keyword === 'namespace' ? 'namespace' : 'identifier',
      source: isAmbient ? name.slice(1, -1) : undefined,
      leadingComments: comments,
      start: declStart,
      end: pos,
    }
  }

  /** Convert a default-export expression into an ambient binding plus export. */
  function extractDefaultExpression(stmtStart: number, expressionStart: number): void {
    skipToStatementEnd(false, false)
    let expression = sliceTrimmed(expressionStart, pos)
    if (expression.charCodeAt(expression.length - 1) === CH_SEMI) expression = expression.slice(0, -1).trimEnd()
    if (!expression) return

    let isIdentifier = isIdentStart(expression.charCodeAt(0))
    for (let i = 1; isIdentifier && i < expression.length; i++) {
      isIdentifier = isIdentChar(expression.charCodeAt(i))
    }

    const comments = extractLeadingComments(stmtStart)
    if (isIdentifier) {
      declarations.push({
        kind: 'export',
        name: 'default',
        text: `export default ${expression};`,
        isExported: true,
        isTypeOnly: false,
        leadingComments: comments,
        start: stmtStart,
        end: pos,
      })
      return
    }

    let helperName = '__dtsx_default_export__'
    let suffix = 1
    while (source.includes(helperName)) helperName = `__dtsx_default_export_${suffix++}__`
    const assertedType = extractSatisfiesType(expression) ?? extractAssertion(expression)
    const inferredType = assertedType || scopedClassExpression(expression) || inferNarrowType(expression, false)
    const type = inferredType === 'unknown' && isEntityNameText(expression)
      ? `typeof ${expression}`
      : inferredType
    declarations.push({
      kind: 'variable',
      name: helperName,
      text: `declare const ${helperName}: ${type};`,
      isExported: false,
      typeAnnotation: type,
      modifiers: ['const'],
      start: stmtStart,
      end: pos,
    })
    declarations.push({
      kind: 'export',
      name: 'default',
      text: `export default ${helperName};`,
      isExported: true,
      isTypeOnly: false,
      leadingComments: comments,
      start: stmtStart,
      end: pos,
    })
  }

  /** Skip one runtime statement while preserving its structured continuations. */
  function skipRuntimeStatement(): boolean {
    if (source.charCodeAt(pos) === CH_LBRACE) {
      findMatchingClose(CH_LBRACE, CH_RBRACE)
      return true
    }
    const isIf = matchWord('if')
    const isDo = matchWord('do')
    const isTry = matchWord('try')
    const isFor = matchWord('for')
    if (!isIf && !isDo && !isTry && !isFor && !matchWord('while') && !matchWord('switch') && !matchWord('with'))
      return false

    readIdent()
    skipWhitespaceAndComments()
    if (isFor && matchWord('await')) { pos += 5; skipWhitespaceAndComments() }
    if (!isDo && !isTry && source.charCodeAt(pos) === CH_LPAREN)
      findMatchingClose(CH_LPAREN, CH_RPAREN)
    skipRuntimeBody()
    skipWhitespaceAndComments()
    if (isIf && matchWord('else')) {
      pos += 4
      skipRuntimeBody()
    }
    else if (isDo && matchWord('while')) {
      pos += 5
      skipWhitespaceAndComments()
      if (source.charCodeAt(pos) === CH_LPAREN) findMatchingClose(CH_LPAREN, CH_RPAREN)
      skipWhitespaceAndComments()
      if (source.charCodeAt(pos) === CH_SEMI) pos++
    }
    else if (isTry) {
      if (matchWord('catch')) {
        pos += 5
        skipWhitespaceAndComments()
        if (source.charCodeAt(pos) === CH_LPAREN) findMatchingClose(CH_LPAREN, CH_RPAREN)
        skipRuntimeBody()
        skipWhitespaceAndComments()
      }
      if (matchWord('finally')) { pos += 7; skipRuntimeBody() }
    }
    return true
  }

  function skipRuntimeBody(): void {
    skipWhitespaceAndComments()
    if (!skipRuntimeStatement()) skipToStatementEnd()
  }

  function skipLeadingDecorators(): void {
    while (pos < len && source.charCodeAt(pos) === CH_AT) {
      pos++
      skipWhitespaceAndComments()
      if (pos < len && source.charCodeAt(pos) === CH_LPAREN) {
        findMatchingClose(CH_LPAREN, CH_RPAREN)
      }
      else {
        readIdent()
      }
      while (pos < len) {
        const beforeWs = pos
        skipWhitespaceAndComments()
        if (pos >= len) break
        const dc = source.charCodeAt(pos)
        if (dc === CH_DOT) {
          pos++
          skipWhitespaceAndComments()
          readIdent()
        }
        else if (dc === CH_LBRACKET && !source.slice(beforeWs, pos).includes('\n')) {
          findMatchingClose(CH_LBRACKET, CH_RBRACKET)
        }
        else if (dc === CH_LANGLE) {
          findMatchingClose(CH_LANGLE, CH_RANGLE)
        }
        else if (dc === CH_LPAREN) {
          findMatchingClose(CH_LPAREN, CH_RPAREN)
        }
        else {
          pos = beforeWs
          break
        }
      }
      skipWhitespaceAndComments()
    }
  }

  // --- Main scan loop (first-char dispatch for speed) ---

  while (pos < len) {
    skipWhitespaceAndComments()
    if (pos >= len)
      break

    if (skipRuntimeStatement()) continue

    const stmtStart = pos
    const ch0 = source.charCodeAt(pos)

    // Fast dispatch on first character of keyword
    if (ch0 === 105 /* i */ && matchWord('import')) {
      const afterImport = peekAfterWord('import')
      if (afterImport === CH_LPAREN || afterImport === CH_DOT) {
        skipToStatementEnd()
        continue
      }
      const aliasDecl = tryExtractImportAlias(stmtStart)
      if (aliasDecl) {
        nonExportedTypes.set(aliasDecl.name, aliasDecl)
      }
      else {
        declarations.push(extractImport(stmtStart))
      }
    }
    else if (ch0 === 101 /* e */ && matchWord('export')) {
      pos += 6 // skip 'export'
      skipWhitespaceAndComments()
      skipLeadingDecorators()
      const ech = source.charCodeAt(pos)

      if (ech === 100 /* d */ && matchWord('default')) {
        pos += 7
        skipWhitespaceAndComments()
        skipLeadingDecorators()
        const defaultExpressionStart = pos
        const dch = source.charCodeAt(pos)

        if (dch === 102 /* f */ && matchWord('function')) {
          const decl = extractFunction(stmtStart, true, false, true)
          if (decl)
            declarations.push(decl)
        }
        else if (dch === 97 /* a */ && matchWord('async') && peekAfterWord('async') !== CH_SEMI) {
          pos += 5
          const afterAsync = pos
          skipWhitespaceAndComments()
          const hasLineBreak = source.slice(afterAsync, pos).includes('\n') || source.slice(afterAsync, pos).includes('\r')
          if (!hasLineBreak && matchWord('function')) {
            const decl = extractFunction(stmtStart, true, true, true)
            if (decl)
              declarations.push(decl)
          }
          else {
            // export default async (identifier or async expression): restore pos so ASI works
            pos = defaultExpressionStart
            extractDefaultExpression(stmtStart, defaultExpressionStart)
          }
        }
        else if (dch === 99 /* c */ && matchWord('class')) {
          const decl = extractClass(stmtStart, true, false, true)
          declarations.push(decl)
        }
        else if (dch === 105 /* i */ && matchWord('interface')) {
          const decl = extractInterface(stmtStart, true, true)
          declarations.push(decl)
        }
        else if (dch === 97 /* a */ && matchWord('abstract')) {
          pos += 8
          const afterAbstract = pos
          skipWhitespaceAndComments()
          const hasLineBreak = source.slice(afterAbstract, pos).includes('\n') || source.slice(afterAbstract, pos).includes('\r')
          if (!hasLineBreak && matchWord('class')) {
            const decl = extractClass(stmtStart, true, true, true)
            declarations.push(decl)
          }
          else {
            pos = defaultExpressionStart
            extractDefaultExpression(stmtStart, defaultExpressionStart)
          }
        }
        else {
          // export default expression
          extractDefaultExpression(stmtStart, defaultExpressionStart)
        }
      }
      else if (ech === 116 /* t */ && matchWord('type')) {
        // Could be `export type Name = ...` or `export type { ... }`
        const savedPos = pos
        pos += 4
        skipWhitespaceAndComments()

        if (pos < len && source.charCodeAt(pos) === CH_LBRACE) {
          // export type { ... } from '...'
          skipExportBraces()
          const text = sliceTrimmed(stmtStart, pos)
          const comments = extractLeadingComments(stmtStart)
          declarations.push({
            kind: 'export',
            name: '',
            text,
            isExported: true,
            isTypeOnly: true,
            source: extractFromSpecifier(text),
            leadingComments: comments,
            start: stmtStart,
            end: pos,
          })
        }
        else if (pos < len && source.charCodeAt(pos) === CH_STAR) {
          // export type * from '...'
          skipExportStar()
          const text = sliceTrimmed(stmtStart, pos)
          declarations.push({
            kind: 'export',
            name: '',
            text,
            isExported: true,
            isTypeOnly: true,
            source: extractFromSpecifier(text),
            start: stmtStart,
            end: pos,
          })
        }
        else {
          // export type Name = ...
          pos = savedPos
          const decl = extractTypeAlias(stmtStart, true)
          declarations.push(decl)
        }
      }
      else if (ech === 105 /* i */ && matchWord('interface')) {
        const decl = extractInterface(stmtStart, true)
        declarations.push(decl)
      }
      else if (ech === 102 /* f */ && matchWord('function')) {
        const decl = extractFunction(stmtStart, true, false, false)
        if (decl)
          declarations.push(decl)
      }
      else if (ech === 97 /* a */ && matchWord('async')) {
        pos += 5
        skipWhitespaceAndComments()
        if (matchWord('function')) {
          const decl = extractFunction(stmtStart, true, true, false)
          if (decl)
            declarations.push(decl)
        }
        else {
          skipToStatementEnd()
        }
      }
      else if (ech === 99 /* c */) {
        if (matchWord('class')) {
          const decl = extractClass(stmtStart, true, false)
          declarations.push(decl)
        }
        else if (matchWord('const')) {
          // Could be 'export const enum' or 'export const ...'
          const savedPos = pos
          pos += 5
          skipWhitespaceAndComments()
          if (matchWord('enum')) {
            pos = savedPos + 5
            skipWhitespaceAndComments()
            const decl = extractEnum(stmtStart, true, true)
            declarations.push(decl)
          }
          else {
            pos = savedPos
            const decls = extractVariable(stmtStart, 'const', true)
            for (let _di = 0; _di < decls.length; _di++) declarations.push(decls[_di])
          }
        }
        else {
          skipToStatementEnd()
        }
      }
      else if (ech === 97 /* a */ && matchWord('abstract')) {
        pos += 8
        skipWhitespaceAndComments()
        if (matchWord('class')) {
          const decl = extractClass(stmtStart, true, true)
          declarations.push(decl)
        }
      }
      else if (ech === 108 /* l */ && matchWord('let')) {
        const decls = extractVariable(stmtStart, 'let', true)
        for (let _di = 0; _di < decls.length; _di++) declarations.push(decls[_di])
      }
      else if (ech === 118 /* v */ && matchWord('var')) {
        const decls = extractVariable(stmtStart, 'var', true)
        for (let _di = 0; _di < decls.length; _di++) declarations.push(decls[_di])
      }
      else if (ech === 101 /* e */ && matchWord('enum')) {
        const decl = extractEnum(stmtStart, true, false)
        declarations.push(decl)
      }
      else if (ech === 100 /* d */ && matchWord('declare')) {
        pos += 7
        skipWhitespaceAndComments()
        // export declare ...
        handleDeclare(stmtStart, true)
      }
      else if (ech === 110 /* n */ && matchWord('namespace') && isModuleLikeDeclaration(9)) {
        const decl = extractModule(stmtStart, true, 'namespace')
        declarations.push(decl)
      }
      else if (ech === 109 /* m */ && matchWord('module') && isModuleLikeDeclaration(6)) {
        const decl = extractModule(stmtStart, true, 'module')
        declarations.push(decl)
      }
      else if (ech === CH_LBRACE) {
        // export { ... } or export { ... } from '...'
        skipExportBraces()
        const text = sliceTrimmed(stmtStart, pos)
        const isTypeOnly = text.includes('export type')
        const comments = extractLeadingComments(stmtStart)
        declarations.push({
          kind: 'export',
          name: '',
          text,
          isExported: true,
          isTypeOnly,
          source: extractFromSpecifier(text),
          leadingComments: comments,
          start: stmtStart,
          end: pos,
        })
      }
      else if (ech === CH_STAR) {
        // export * from '...'  (also covers `export * as ns from '...'`)
        skipExportStar()
        const text = sliceTrimmed(stmtStart, pos)
        const comments = extractLeadingComments(stmtStart)
        declarations.push({
          kind: 'export',
          name: '',
          text,
          isExported: true,
          isTypeOnly: false,
          source: extractFromSpecifier(text),
          leadingComments: comments,
          start: stmtStart,
          end: pos,
        })
      }
      else {
        // Unknown export, skip
        skipToStatementEnd()
        const text = sliceTrimmed(stmtStart, pos)
        if (text) {
          declarations.push({
            kind: 'export',
            name: '',
            text,
            isExported: true,
            start: stmtStart,
            end: pos,
          })
        }
      }
    }
    else if (ch0 === 100 /* d */ && matchWord('declare')) {
      pos += 7
      skipWhitespaceAndComments()
      handleDeclare(stmtStart, false)
    }
    else if (ch0 === 105 /* i */ && matchWord('interface')) {
      // Non-exported interface
      const decl = extractInterface(stmtStart, false)
      retainNonExportedType(decl.name, decl)
    }
    else if (ch0 === 116 /* t */ && matchWord('type')) {
      // Non-exported type alias
      const decl = extractTypeAlias(stmtStart, false)
      retainNonExportedType(decl.name, decl)
      declarations.push(decl)
    }
    else if (ch0 === 102 /* f */ && matchWord('function')) {
      // Non-exported function — extract so it can be pulled in if referenced
      // by an exported declaration via `typeof X` etc. (resolveReferencedTypes
      // emits it without `export`); otherwise it's dropped from the output.
      const decl = extractFunction(stmtStart, false, false, false)
      if (decl) retainPrivateFunction(decl)
      else skipToStatementEnd()
    }
    else if (ch0 === 97 /* a */) {
      if (matchWord('async')) {
        // Non-exported async function — same treatment as plain function
        const savedAsyncPos = pos
        pos += 5 // 'async'
        skipWhitespaceAndComments()
        if (matchWord('function')) {
          const decl = extractFunction(stmtStart, false, true, false)
          if (decl) retainPrivateFunction(decl)
          else { pos = savedAsyncPos; skipToStatementEnd() }
        }
        else {
          pos = savedAsyncPos
          skipToStatementEnd()
        }
      }
      else if (matchWord('abstract')) {
        pos += 8
        skipWhitespaceAndComments()
        if (matchWord('class')) {
          const decl = extractClass(stmtStart, false, true)
          retainNonExportedType(decl.name, decl)
          declarations.push(decl)
        }
        else {
          skipToStatementEnd()
        }
      }
      else if (matchWord('await') && isAwaitUsingBinding()) {
        pos += 5
        skipWhitespaceAndComments()
        const decls = extractVariable(stmtStart, 'const', false)
        for (let _di = 0; _di < decls.length; _di++) {
          retainNonExportedType(decls[_di].name, decls[_di])
        }
      }
      else {
        const before = pos
        skipToStatementEnd()
        if (pos === before) pos++
      }
    }
    else if (ch0 === 99 /* c */) {
      if (matchWord('class')) {
        const decl = extractClass(stmtStart, false, false)
        retainNonExportedType(decl.name, decl)
        declarations.push(decl)
      }
      else if (matchWord('const')) {
        // Check for 'const enum' before treating as variable
        const savedPos = pos
        pos += 5
        skipWhitespaceAndComments()
        if (matchWord('enum')) {
          pos = savedPos + 5
          skipWhitespaceAndComments()
          const decl = extractEnum(stmtStart, false, true)
          retainNonExportedType(decl.name, decl)
          declarations.push(decl)
        }
        else {
          // Non-exported const — extract so it can be pulled in if referenced
          // by an exported declaration via `typeof X` etc.
          pos = savedPos
          const decls = extractVariable(stmtStart, 'const', false)
          for (let _di = 0; _di < decls.length; _di++) {
            retainNonExportedType(decls[_di].name, decls[_di])
          }
        }
      }
      else {
        const before = pos
        skipToStatementEnd()
        if (pos === before) pos++
      }
    }
    else if (ch0 === 101 /* e */ && matchWord('enum')) {
      // Non-exported enum
      const decl = extractEnum(stmtStart, false, false)
      retainNonExportedType(decl.name, decl)
      declarations.push(decl)
    }
    else if ((ch0 === 108 /* l */ && matchWord('let')) || (ch0 === 118 /* v */ && matchWord('var'))) {
      // Non-exported let/var: kept back like a non-exported const, and pulled
      // in only when an exported declaration refers to it (`typeof counter`,
      // or an object property naming it). Skipping them left such a
      // reference pointing at a name the declaration file never declared.
      const kw = matchWord('let') ? 'let' : 'var'
      const decls = extractVariable(stmtStart, kw, false)
      for (let _di = 0; _di < decls.length; _di++) {
        retainNonExportedType(decls[_di].name, decls[_di])
      }
    }
    else if (ch0 === 117 /* u */ && matchWord('using') && isUsingBinding()) {
      const decls = extractVariable(stmtStart, 'const', false)
      for (let _di = 0; _di < decls.length; _di++) {
        retainNonExportedType(decls[_di].name, decls[_di])
      }
    }
    else if (ch0 === 109 /* m */ && matchWord('module') && isModuleLikeDeclaration(6)) {
      const decl = extractModule(stmtStart, false, 'module')
      declarations.push(decl)
    }
    else if (ch0 === 110 /* n */ && matchWord('namespace') && isModuleLikeDeclaration(9)) {
      const decl = extractModule(stmtStart, false, 'namespace')
      declarations.push(decl)
    }
    else {
      // Skip unknown top-level content (string expressions like 'use strict', decorators, etc.)
      const ch = source.charCodeAt(pos)
      if (ch === CH_SEMI) {
        pos++
      }
      else if (ch === CH_SQUOTE || ch === CH_DQUOTE) {
        skipString(ch)
        if (pos < len && source.charCodeAt(pos) === CH_SEMI)
          pos++
      }
      else if (ch === CH_BACKTICK) {
        skipTemplateLiteral()
        if (pos < len && source.charCodeAt(pos) === CH_SEMI)
          pos++
      }
      else if (ch === CH_AT) {
        // Decorator — skip `@expr` including chained member/index/type-arg/call expressions
        skipLeadingDecorators()
      }
      else {
        const before = pos
        skipToStatementEnd()
        if (pos === before) pos++
      }
    }
  }

  // Constructor bindings can follow their fields in source order. Resolve
  // these inference slots after scanning, before aliases and private closure.
  if (constructorFields.length) {
    const candidates = new Set([...declarations, ...nonExportedTypes.values()])
    const nominal = new Set([...candidates].filter(declaration => declaration.kind === 'class').map(declaration => declaration.name))
    const annotatedBindings = new Set([...candidates].filter(item => item.kind === 'variable' && !!item.typeAnnotation).map(item => item.name))
    const qualifiedAnnotatedBindings = new Set<string>()
    const qualifiedBindings = new Map<string, ConstructorBinding>()
    for (const scope of constructorNamespaces) {
      for (const [name, binding] of scope.bindings) {
        const qualified = scope.path ? `${scope.path}.${name}` : name
        if (scope.exports.has(name) && (binding !== 'namespace' || !qualifiedBindings.has(qualified))) qualifiedBindings.set(qualified, binding)
        if (scope.exports.has(name) && scope.annotatedValues.has(name)) qualifiedAnnotatedBindings.add(qualified)
      }
    }
    const shadowedBuiltins = new Set<string>()
    for (const declaration of candidates) {
      if (declaration.kind === 'import') {
        for (const item of extractAllImportedItems(declaration.text)) {
          if (item === 'Set' || item === 'Map') shadowedBuiltins.add(item)
        }
      }
      else if (declaration.kind !== 'type' && declaration.kind !== 'interface' && declaration.kind !== 'export') {
        if (declaration.name === 'Set' || declaration.name === 'Map') shadowedBuiltins.add(declaration.name)
      }
    }
    const types = new Map<string, string>()
    for (const field of constructorFields) {
      if (field.binding) {
        let annotated = annotatedBindings.has(field.initializer)
        for (let index = field.namespaces.length - 1; index >= 0; index--) {
          const scope = field.namespaces[index]
          const qualified = scope.path ? `${scope.path}.${field.initializer}` : field.initializer
          if (scope.bindings.has(field.initializer) || qualifiedBindings.has(qualified)) {
            annotated = scope.bindings.has(field.initializer)
              ? scope.annotatedValues.has(field.initializer)
              : qualifiedAnnotatedBindings.has(qualified)
            break
          }
        }
        types.set(field.marker, annotated ? `typeof ${field.initializer}` : 'unknown')
        continue
      }
      types.set(field.marker, inferNewExpressionType(field.initializer, (name) => {
        if (field.classes.includes(name)) return true
        for (let index = field.namespaces.length - 1; index >= 0; index--) {
          const scope = field.namespaces[index]
          const qualified = scope.path ? `${scope.path}.${name}` : name
          const root = name.split('.')[0]
          const binding = scope.bindings.get(root)
          if (binding) {
            if (name === root && binding !== 'namespace') return binding === 'class'
            return qualifiedBindings.get(qualified) === 'class'
          }
          const qualifiedRoot = scope.path ? `${scope.path}.${root}` : root
          if (qualifiedBindings.has(qualifiedRoot)) return qualifiedBindings.get(qualified) === 'class'
        }
        return qualifiedBindings.has(name) ? qualifiedBindings.get(name) === 'class' : nominal.has(name)
      }, (name) => {
        if (shadowedBuiltins.has(name) || field.classes.includes(name)) return true
        for (let index = field.namespaces.length - 1; index >= 0; index--) {
          if (field.namespaces[index].bindings.has(name)) return true
        }
        return false
      }))
    }
    const resolve = (text: string): string => {
      if (!text.includes('__dtsx_constructor_field_')) return text
      let result = ''
      let cursor = 0
      for (const token of tokenizeDeclarationSyntax(text)) {
        if (token.kind !== 'word') continue
        const type = types.get(text.slice(token.start, token.end))
        if (!type) continue
        result += text.slice(cursor, token.start) + type
        cursor = token.end
      }
      return result + text.slice(cursor)
    }
    for (const declaration of candidates) {
      declaration.text = resolve(declaration.text)
      for (const key of ['typeAnnotation', 'inferredType', 'returnType'] as const) {
        if (declaration[key]) declaration[key] = resolve(declaration[key]!)
      }
    }
  }

  // Discard overload implementations before computing the emitted dependency graph.
  if (functionBodies.size > 0) {
    removeOverloadImplementations(declarations)
    for (const group of nonExportedFunctionGroups.values()) removeOverloadImplementations(group)
  }

  attachFunctionProperties(source, declarations, nonExportedTypes, nonExportedFunctionGroups)
  attachEnumBodies(declarations, nonExportedTypes)
  attachComputedKeyConstants(declarations, nonExportedTypes)
  if (isolatedDeclarations) inferDeclarationCallTypes([...declarations, ...nonExportedTypes.values()])
  else inferDeclarationValueAliases(source, declarations, nonExportedTypes, importedFunctions)

  if (retainAmbientMembers) {
    const present = new Set(declarations)
    for (const declaration of [...nonExportedTypes.values(), ...[...nonExportedFunctionGroups.values()].flat(), ...[...privateTypeGroups.values()].flat()]) {
      if (!present.has(declaration)) { declarations.push(declaration); present.add(declaration) }
    }
    return declarations.sort((left, right) => (left.start ?? 0) - (right.start ?? 0))
  }

  // Resolve referenced non-exported types from the surviving public signatures.
  if (nonExportedTypes.size > 0) {
    resolveReferencedTypes(declarations, nonExportedTypes, nonExportedFunctionGroups, privateTypeGroups, externalModule)
  }

  scannedExternalModuleFacts.set(declarations, externalModule)
  return declarations

  // Remove the last body-bearing declaration when a function has overload signatures.
  function removeOverloadImplementations(group: Declaration[]): void {
    const funcNameCounts = new Map<string, number>()
    for (const decl of group) {
      if (decl.kind === 'function') {
        funcNameCounts.set(decl.name, (funcNameCounts.get(decl.name) || 0) + 1)
      }
    }
    // Only remove implementation signatures for overloaded functions (count > 1)
    const overloadedNames = new Set<string>()
    for (const [name, count] of funcNameCounts) {
      if (count > 1)
        overloadedNames.add(name)
    }
    if (overloadedNames.size > 0) {
      // Find the last body-bearing declaration index for each overloaded name
      const toRemove = new Set<number>()
      for (const name of overloadedNames) {
        // Walk backwards to find the last declaration with a body for this name
        for (let i = group.length - 1; i >= 0; i--) {
          if (group[i].kind === 'function' && group[i].name === name && functionBodies.has(group[i])) {
            toRemove.add(i)
            break
          }
        }
      }
      if (toRemove.size > 0) {
        // Remove in reverse order to preserve indices
        const sortedIndices = [...toRemove].sort((a, b) => b - a)
        for (const idx of sortedIndices) {
          group.splice(idx, 1)
        }
      }
    }
  }

  // --- Helper: handle `declare ...` after `declare` keyword ---
  function handleDeclare(stmtStart: number, isExported: boolean): void {
    if (matchWord('function')) {
      const decl = extractFunction(stmtStart, isExported, false, false)
      if (decl)
        declarations.push(decl)
    }
    else if (matchWord('async')) {
      pos += 5
      skipWhitespaceAndComments()
      if (matchWord('function')) {
        const decl = extractFunction(stmtStart, isExported, true, false)
        if (decl)
          declarations.push(decl)
      }
    }
    else if (matchWord('class')) {
      const decl = extractClass(stmtStart, isExported, false)
      declarations.push(decl)
    }
    else if (matchWord('abstract')) {
      pos += 8
      skipWhitespaceAndComments()
      if (matchWord('class')) {
        const decl = extractClass(stmtStart, isExported, true)
        declarations.push(decl)
      }
    }
    else if (matchWord('interface')) {
      const decl = extractInterface(stmtStart, isExported)
      declarations.push(decl)
    }
    else if (matchWord('type')) {
      const decl = extractTypeAlias(stmtStart, isExported)
      declarations.push(decl)
    }
    else if (matchWord('enum')) {
      const decl = extractEnum(stmtStart, isExported, false)
      declarations.push(decl)
    }
    else if (matchWord('const')) {
      const savedPos = pos
      pos += 5
      skipWhitespaceAndComments()
      if (matchWord('enum')) {
        pos = savedPos + 5
        skipWhitespaceAndComments()
        const decl = extractEnum(stmtStart, isExported, true)
        declarations.push(decl)
      }
      else {
        pos = savedPos
        const decls = extractVariable(stmtStart, 'const', isExported)
        for (let _di = 0; _di < decls.length; _di++) {
          if (isExported || !externalModule) declarations.push(decls[_di])
          else retainNonExportedType(decls[_di].name, decls[_di])
        }
      }
    }
    else if (matchWord('let') || matchWord('var')) {
      const kind = matchWord('let') ? 'let' : 'var'
      const decls = extractVariable(stmtStart, kind, isExported)
      for (let _di = 0; _di < decls.length; _di++) {
        if (isExported || !externalModule) declarations.push(decls[_di])
        else retainNonExportedType(decls[_di].name, decls[_di])
      }
    }
    else if (matchWord('module')) {
      const decl = extractModule(stmtStart, isExported, 'module')
      declarations.push(decl)
    }
    else if (matchWord('namespace')) {
      const decl = extractModule(stmtStart, isExported, 'namespace')
      declarations.push(decl)
    }
    else if (matchWord('global')) {
      // declare global { ... }
      pos += 6
      skipWhitespaceAndComments()
      const body = pos < len && source.charCodeAt(pos) === CH_LBRACE ? buildNamespaceBodyDts('  ', '', true) : '{}'
      const text = `declare global ${body}`
      const comments = extractLeadingComments(stmtStart)
      declarations.push({
        kind: 'module',
        name: 'global',
        text,
        isExported: false,
        moduleForm: 'global',
        leadingComments: comments,
        start: stmtStart,
        end: pos,
      })
    }
    else {
      skipToStatementEnd()
    }
  }
}

/** Check if name appears as a whole word in text (fast includes + boundary check) */
function isWordInText(name: string, text: string): boolean {
  let searchFrom = 0
  const nameLen = name.length
  while (searchFrom < text.length) {
    const idx = text.indexOf(name, searchFrom)
    if (idx === -1) return false
    // Check word boundaries
    const before = idx > 0 ? text.charCodeAt(idx - 1) : 32
    const after = idx + nameLen < text.length ? text.charCodeAt(idx + nameLen) : 32
    const beforeOk = !((before >= 65 && before <= 90) || (before >= 97 && before <= 122) || (before >= 48 && before <= 57) || before === 95 || before === 36)
    const afterOk = !((after >= 65 && after <= 90) || (after >= 97 && after <= 122) || (after >= 48 && after <= 57) || after === 95 || after === 36)
    if (beforeOk && afterOk) return true
    searchFrom = idx + 1
  }
  return false
}

/**
 * Finds which candidate names occur as identifier-shaped runs in text. A
 * length/first-unit prefilter means most words are never sliced or hashed.
 */
class CandidateNames {
  private readonly lengths = new Uint8Array(65)
  private readonly asciiFirstUnits = new Uint8Array(128)
  private nonAsciiFirstUnits: Set<number> | null = null
  private readonly smallNames: string[] | null = null
  private readonly smallIsValue: boolean[] | null = null
  readonly size: number
  readonly hasValueDecl: boolean
  readonly hasNonFunction: boolean

  constructor(private readonly names: ReadonlyMap<string, Declaration>) {
    let hasValue = false
    let hasNonFn = false
    const isSmall = names.size >= 1 && names.size <= 8
    const sNames: string[] | null = isSmall ? [] : null
    const sIsVal: boolean[] | null = isSmall ? [] : null
    for (const [name, decl] of names) {
      if (!name) continue
      const isVal = decl.kind === 'function' || decl.kind === 'variable'
      if (isVal) hasValue = true
      if (decl.kind !== 'function') hasNonFn = true
      if (sNames && sIsVal) {
        sNames.push(name)
        sIsVal.push(isVal)
      }
      this.lengths[Math.min(name.length, 64)] = 1
      const first = name.charCodeAt(0)
      if (first < 128) this.asciiFirstUnits[first] = 1
      else {
        if (!this.nonAsciiFirstUnits) this.nonAsciiFirstUnits = new Set()
        this.nonAsciiFirstUnits.add(first)
      }
    }
    this.smallNames = sNames
    this.smallIsValue = sIsVal
    this.size = names.size
    this.hasValueDecl = hasValue
    this.hasNonFunction = hasNonFn
  }

  /**
   * Add every candidate name found in `text` to `words`. Returns whether a
   * found name is a private function/variable (a value candidate).
   */
  scan(text: string, words: Set<string>, valueReferences: ReadonlySet<string>, hasColliding: boolean): boolean {
    if (this.size === 0) return false
    if (!this.hasValueDecl && !hasColliding && words.size === this.size) return false
    let mentionsValue = false
    if (this.smallNames && this.smallIsValue) {
      for (let idx = 0; idx < this.smallNames.length; idx++) {
        const name = this.smallNames[idx]
        const isVal = this.smallIsValue[idx]
        if (!isVal) {
          if (words.has(name)) continue
          if (isWordInText(name, text)) words.add(name)
        }
        else {
          if (!hasColliding && valueReferences.has(name)) continue
          if (isWordInText(name, text)) {
            words.add(name)
            mentionsValue = true
          }
        }
      }
      return mentionsValue
    }
    let i = 0
    const len = text.length
    while (i < len) {
      const c = text.charCodeAt(i)
      if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c === 95 || c === 36 || c > 127) {
        const start = i
        i++
        while (i < len) {
          const ch = text.charCodeAt(i)
          if ((ch >= 65 && ch <= 90) || (ch >= 97 && ch <= 122) || (ch >= 48 && ch <= 57) || ch === 95 || ch === 36 || ch > 127) i++
          else break
        }
        const matchesFirst = c < 128 ? this.asciiFirstUnits[c] === 1 : this.nonAsciiFirstUnits?.has(c) === true
        if (matchesFirst && this.lengths[Math.min(i - start, 64)] === 1) {
          const word = text.substring(start, i)
          const candidate = this.names.get(word)
          if (candidate !== undefined) {
            words.add(word)
            if (candidate.kind === 'function' || candidate.kind === 'variable') mentionsValue = true
            else if (!this.hasValueDecl && !hasColliding && words.size === this.size) return false
          }
        }
      }
      else {
        i++
      }
    }
    return mentionsValue
  }
}

/** Collect value references from an initializer without treating object keys as dependencies. */
function addInitializerReferences(text: string, references: Set<string>): void {
  let i = 0
  while (i < text.length) {
    const char = text.charCodeAt(i)
    if (char === CH_SQUOTE || char === CH_DQUOTE || char === CH_BACKTICK) {
      const quote = char
      i++
      while (i < text.length) {
        if (text.charCodeAt(i) === CH_BACKSLASH) i += 2
        else if (text.charCodeAt(i++) === quote) break
      }
      continue
    }
    if (char === CH_SLASH && text.charCodeAt(i + 1) === CH_SLASH) {
      i += 2
      while (i < text.length && text.charCodeAt(i) !== CH_LF && text.charCodeAt(i) !== CH_CR) i++
      continue
    }
    if (char === CH_SLASH && text.charCodeAt(i + 1) === CH_STAR) {
      const close = text.indexOf('*/', i + 2)
      i = close === -1 ? text.length : close + 2
      continue
    }
    if (!isIdentStart(char)) {
      i++
      continue
    }

    const start = i++
    while (i < text.length && isIdentChar(text.charCodeAt(i))) i++
    let before = start - 1
    let after = i
    while (before >= 0 && isWhitespace(text.charCodeAt(before))) before--
    while (after < text.length && isWhitespace(text.charCodeAt(after))) after++
    const previous = before >= 0 ? text.charCodeAt(before) : 0
    const next = after < text.length ? text.charCodeAt(after) : 0

    // Exclude object property/method names and dotted member suffixes.
    const isSpreadReference = start >= 3 && text.slice(start - 3, start) === '...'
    if (next === CH_COLON || (previous === CH_DOT && !isSpreadReference)) continue
    if (next === CH_LPAREN && (previous === CH_LBRACE || previous === CH_COMMA)) continue
    references.add(text.slice(start, i))
  }
}

/** Resolve non-exported types that are referenced by exported declarations */
function resolveReferencedTypes(declarations: Declaration[], nonExportedTypes: Map<string, Declaration>, nonExportedFunctionGroups: ReadonlyMap<string, readonly Declaration[]>, privateTypeGroups: ReadonlyMap<string, readonly Declaration[]>, externalModule: boolean): void {
  // A class can merge with a separately scanned interface or namespace. Keep
  // its candidate independently of the latest declaration for that name.
  const privateClasses = new Map<string, Declaration>()
  if (externalModule) {
    let kept = 0
    for (const declaration of declarations) {
      if (declaration.kind === 'class' && !declaration.isExported) {
        privateClasses.set(declaration.name, declaration)
        if (!nonExportedTypes.has(declaration.name)) nonExportedTypes.set(declaration.name, declaration)
      }
      else if (!declaration.isExported && (declaration.kind === 'type' || declaration.kind === 'interface') && ['variable', 'function'].includes(nonExportedTypes.get(declaration.name)?.kind ?? '')) {
        // Colliding private type bindings are closure candidates, independently
        // of their value binding. A type root must not reserve the value name.
      }
      else declarations[kept++] = declaration
    }
    declarations.length = kept
  }
  const emitted = new Set(declarations)
  // Iteratively resolve referenced non-exported types (transitive closure)
  const resolved = new Set<string>()
  const declNames = new Set<string>()
  const valueDeclNames = new Set<string>()
  for (const d of declarations) {
    declNames.add(d.name)
    if (d.kind !== 'type' && d.kind !== 'interface') valueDeclNames.add(d.name)
  }

  const collidingTypes = new Map<string, Declaration>()
  for (const [name, group] of privateTypeGroups) {
    const value = nonExportedTypes.get(name)
    if (value?.kind === 'variable' || value?.kind === 'function') collidingTypes.set(name, group[0])
  }

  // Filter out candidates already emitted in `declarations` before scanning any
  // declaration text (unless merged via privateClasses or collidingTypes).
  const activeCandidates = new Map<string, Declaration>()
  for (const [name, decl] of nonExportedTypes) {
    const valueOnly = decl.kind === 'function' || decl.kind === 'variable'
    const alreadyEmitted = valueOnly ? valueDeclNames.has(name) : declNames.has(name)
    if (!alreadyEmitted || privateClasses.has(name) || collidingTypes.has(name)) {
      activeCandidates.set(name, decl)
    }
  }
  if (activeCandidates.size === 0 && collidingTypes.size === 0) return

  const candidates = new CandidateNames(activeCandidates)
  const hasColliding = collidingTypes.size > 0
  const typeReferences = new Set<string>()
  const resolvedTypes = new Set<string>()
  const wordSet = new Set<string>()
  const valueReferences = new Set<string>()
  const addReferences = (declaration: Declaration): void => {
    if (candidates.scan(declaration.text, wordSet, valueReferences, hasColliding)) collectDeclarationValueReferences(declaration, valueReferences, hasColliding ? { candidates: collidingTypes, references: typeReferences } : undefined)
  }
  const initializerReferences = new Set<string>()
  for (let i = 0; i < declarations.length; i++) {
    if (!candidates.hasValueDecl && !hasColliding && wordSet.size === candidates.size) break
    const declaration = declarations[i]
    if (declaration.kind !== 'import') {
      addReferences(declaration)
      if (candidates.hasNonFunction && typeof declaration.value === 'string') addInitializerReferences(declaration.value, initializerReferences)
    }
  }

  for (;; ) {
    // Collect referenced non-exported types not yet resolved — O(1) per type
    const toInsert: Declaration[] = []
    for (const [name, decl] of activeCandidates) {
      if (resolved.has(name))
        continue
      const references = decl.kind === 'function' || decl.kind === 'variable' ? valueReferences : wordSet
      if (references.has(name) || (decl.kind !== 'function' && initializerReferences.has(name))) {
        const mergedClass = privateClasses.get(name)
        if (mergedClass) {
          for (const member of [mergedClass, decl]) {
            if (!emitted.has(member)) { toInsert.push(member); emitted.add(member) }
          }
          declNames.add(name)
        }
        else if (!(decl.kind === 'function' || decl.kind === 'variable' ? valueDeclNames : declNames).has(name)) {
          const group = decl.kind === 'function' ? nonExportedFunctionGroups.get(name) : undefined
          if (group) {
            for (const member of group) toInsert.push(member)
          }
          else toInsert.push(decl)
          declNames.add(name)
          if (decl.kind === 'function' || decl.kind === 'variable') valueDeclNames.add(name)
        }
        resolved.add(name)
      }
    }

    for (const [name, group] of privateTypeGroups) {
      if (!collidingTypes.has(name) || resolvedTypes.has(name) || !typeReferences.has(name)) continue
      for (const declaration of group) {
        if (!emitted.has(declaration)) { toInsert.push(declaration); emitted.add(declaration) }
      }
      resolvedTypes.add(name)
    }

    if (toInsert.length === 0)
      break

    // Merge at correct source positions in a single O(n+k) pass (avoids O(k*n) splice)
    toInsert.sort((a, b) => (a.start ?? Infinity) - (b.start ?? Infinity))
    const merged: Declaration[] = []
    let ti = 0
    for (let i = 0; i < declarations.length; i++) {
      const candidateStart = declarations[i].start ?? Infinity
      while (ti < toInsert.length && (toInsert[ti].start ?? Infinity) <= candidateStart) {
        merged.push(toInsert[ti++])
      }
      merged.push(declarations[i])
    }
    while (ti < toInsert.length) merged.push(toInsert[ti++])
    declarations.length = 0
    for (let i = 0; i < merged.length; i++) declarations.push(merged[i])

    // Incrementally add new words from inserted declarations
    for (const decl of toInsert) {
      if (decl.kind !== 'import') {
        addReferences(decl)
        if (candidates.hasNonFunction && typeof decl.value === 'string') addInitializerReferences(decl.value, initializerReferences)
      }
    }
  }
}

/** Shared grammatical module literals for graph discovery and declaration rewriting. */
import { canStartJsx, createJsxTagReader, isIdentChar, isIdentStart, isRegexPrefixCharacter, isRegexPrefixWord, isRegexStart, skipRegexLiteral } from './lexical'

export interface SyntaxToken {
  start: number
  end: number
  kind: 'word' | 'quoted' | 'punctuation' | 'literal'
}

export interface ModuleReference {
  /** Decoded JavaScript string value, shared with native context lookup. */
  specifier: string
  kind: 'export-star' | 'export-star-as' | 'export-named' | 'import'
  isTypeOnly: boolean
  category: 'export' | 'static-import' | 'import-type' | 'augmentation'
  /** Absolute UTF-16 offsets including the original quote characters. */
  start: number
  end: number
}

export function tokenizeDeclarationSyntax(source: string): SyntaxToken[] {
  const tokens: SyntaxToken[] = []
  const length = source.length
  const jsxSyntaxSlashes = new Set<number>()
  const readJsxTag = createJsxTagReader(source, jsxSyntaxSlashes)
  let position = 0

  // Character codes are compared directly; indexing would allocate a
  // one-character string per byte inspected.
  function template(): void {
    let rawStart = position++
    while (position < length) {
      const code = source.charCodeAt(position)
      if (code === 92 /* \ */) position += 2
      else if (code === 96 /* ` */) {
        tokens.push({ start: rawStart, end: ++position, kind: 'literal' })
        return
      }
      else if (code === 36 /* $ */ && source.charCodeAt(position + 1) === 123 /* { */) {
        tokens.push({ start: rawStart, end: position + 1, kind: 'literal' })
        tokens.push({ start: position + 1, end: position + 2, kind: 'punctuation' })
        position += 2
        code_(true)
        rawStart = position
      }
      else position++
    }
    tokens.push({ start: rawStart, end: position, kind: 'literal' })
  }

  function code_(substitution = false): void {
    let braces = 0
    let jsxDepth = 0
    const parentheses: boolean[] = []
    let previous = substitution ? '{' : ''
    let beforePrevious = ''
    let regexAllowed = true
    let skipDoubleAt = -1
    const onLiteral = (): void => {
      beforePrevious = previous
      previous = 'literal'
      regexAllowed = false
    }
    while (position < length) {
      const start = position
      const code = source.charCodeAt(position)
      if (code === 60 && (jsxDepth > 0 || (source[position + 1] !== '/' && canStartJsx(source, position, tokens.at(-1)?.end ?? 0)))) {
        const tag = readJsxTag(position)
        if (tag) {
          jsxDepth = Math.max(0, jsxDepth + tag.delta)
          if (tag.delta < 0) {
            position = tag.end + 1
            tokens.push({ start, end: position, kind: 'literal' })
            onLiteral()
            continue
          }
        }
      }
      // ASCII whitespace inline; only non-ASCII units need the Unicode \s test.
      if (code === 32 || (code >= 9 && code <= 13) || (code > 127 && /\s/.test(source[position]))) { position++; continue }
      if (code === 47 /* / */) {
        const next = source.charCodeAt(position + 1)
        if (next === 47) {
          const end = source.indexOf('\n', position + 2)
          position = end === -1 ? length : end + 1
          continue
        }
        if (next === 42 /* * */) {
          const end = source.indexOf('*/', position + 2)
          position = end === -1 ? length : end + 2
          continue
        }
        if (!jsxSyntaxSlashes.has(position) && regexAllowed) {
          position = skipRegexLiteral(source, position)
          tokens.push({ start, end: position, kind: 'literal' })
          onLiteral()
          continue
        }
      }
      else if (code === 96) {
        template()
        onLiteral()
        continue
      }
      else if (code === 34 || code === 39) {
        position++
        let closed = false
        while (position < length) {
          const next = source.charCodeAt(position++)
          if (next === 92) position++
          else if (next === code) { closed = true; break }
        }
        tokens.push({ start, end: Math.min(position, length), kind: closed ? 'quoted' : 'literal' })
        onLiteral()
        continue
      }
      else if (isIdentStart(code)) {
        while (isIdentChar(source.charCodeAt(++position))) {}
        const word = source.slice(start, position)
        tokens.push({ start, end: position, kind: 'word' })
        const allows = previous !== '.' && previous !== '#' && isRegexPrefixWord(word)
        beforePrevious = previous
        previous = word
        regexAllowed = allows
        continue
      }
      tokens.push({ start, end: ++position, kind: 'punctuation' })
      if (skipDoubleAt === start) {
        skipDoubleAt = -1
      }
      else {
        skipDoubleAt = -1
        if ((code === 43 /* + */ || code === 45 /* - */) && start + 1 < length && source.charCodeAt(start + 1) === code) {
          beforePrevious = previous
          previous = source.slice(start, start + 2)
          skipDoubleAt = start + 1
        }
        else if (code === 33 /* ! */ && (start + 1 >= length || source.charCodeAt(start + 1) !== 61 /* = */)) {
          beforePrevious = previous
          previous = '!'
        }
        else if (code === 40 /* ( */) {
          const control = beforePrevious !== '.' && beforePrevious !== '#' && (previous === 'if' || previous === 'while'
            || previous === 'for' || previous === 'with' || previous === 'switch'
            || previous === 'catch' || (previous === 'await' && beforePrevious === 'for'))
          parentheses.push(control)
          beforePrevious = previous
          previous = '('
          regexAllowed = true
        }
        else if (code === 41 /* ) */) {
          const control = parentheses.pop() ?? false
          beforePrevious = previous
          previous = ')'
          regexAllowed = control
        }
        else {
          beforePrevious = previous
          previous = source[start]
          regexAllowed = code === 47 /* / */ || isRegexPrefixCharacter(code)
        }
      }
      if (substitution) {
        if (code === 123) braces++
        else if (code === 125) {
          if (braces === 0) return
          braces--
        }
      }
    }
  }

  code_()
  return tokens
}

let memoSource: string | undefined
let memoTokens: readonly SyntaxToken[] = []

/**
 * Tokens of a whole source file, shared by the analyses of one scan (module
 * detection, expando properties, call inference) instead of re-lexing the
 * same text for each. The array is read-only and reused for the same string.
 */
export function sourceSyntaxTokens(source: string): readonly SyntaxToken[] {
  if (source !== memoSource) {
    memoTokens = tokenizeDeclarationSyntax(source)
    memoSource = source
  }
  return memoTokens
}

/** Whether whole-source syntax tokens are already memoized for `source`. */
export function hasCachedSourceSyntaxTokens(source: string): boolean {
  return source === memoSource
}

/** Drop the shared whole-source tokens (part of clearing extraction caches). */
export function clearSourceSyntaxTokens(): void {
  memoSource = undefined
  memoTokens = []
}

/** Decode a quoted module literal without executing or transpiling source. */
export function decodeStringLiteral(literal: string): string | undefined {
  let value = ''
  const end = literal.length - 1
  for (let position = 1; position < end; position++) {
    if (literal[position] !== '\\') { value += literal[position]; continue }
    const escaped = literal[++position]
    if (position >= end) return undefined
    switch (escaped) {
      case '\n': break
      case '\r': if (literal[position + 1] === '\n') position++; break
      case 'n': value += '\n'; break
      case 'r': value += '\r'; break
      case 't': value += '\t'; break
      case 'b': value += '\b'; break
      case 'f': value += '\f'; break
      case 'v': value += '\v'; break
      case '0':
        if (/\d/.test(literal[position + 1] ?? '')) return undefined
        value += '\0'
        break
      case 'x':
      case 'u': {
        const braced = escaped === 'u' && literal[position + 1] === '{'
        const start = position + (braced ? 2 : 1)
        const finish = braced ? literal.indexOf('}', start) : start + (escaped === 'x' ? 2 : 4)
        const digits = literal.slice(start, finish)
        if (finish < start || finish > end || !/^[\da-f]+$/i.test(digits) || (braced && digits.length > 6)) return undefined
        const point = Number.parseInt(digits, 16)
        if (point > 0x10FFFF) return undefined
        value += String.fromCodePoint(point)
        position = braced ? finish : finish - 1
        break
      }
      default:
        if (/\d/.test(escaped)) return undefined
        value += escaped
    }
  }
  return value
}

/** Preserve the caller's quote style while safely spelling a new module value. */
export function quoteModuleSpecifier(value: string, quote: string): string {
  let result = quote
  for (const character of value) {
    const code = character.charCodeAt(0)
    if (character === quote || character === '\\') result += `\\${character}`
    else if (code < 32 || code === 0x2028 || code === 0x2029 || (character.length === 1 && code >= 0xD800 && code <= 0xDFFF))
      result += `\\u${code.toString(16).padStart(4, '0')}`
    else result += character
  }
  return result + quote
}

/** Parse one complete external import-equals declaration, including trivia. */
export function parseImportEquals(source: string): { name: string, source: string, isTypeOnly: boolean, end: number } | undefined {
  const items = tokenizeDeclarationSyntax(source)
  const text = (index: number): string => items[index] ? source.slice(items[index].start, items[index].end) : ''
  if (text(0) !== 'import') return undefined
  const isTypeOnly = text(1) === 'type' && text(2) !== '='
  const binding = isTypeOnly ? 2 : 1
  if (items[binding]?.kind !== 'word' || text(binding + 1) !== '=' || text(binding + 2) !== 'require'
    || text(binding + 3) !== '(' || items[binding + 4]?.kind !== 'quoted' || text(binding + 5) !== ')') return undefined
  const end = binding + 6
  if (items.length !== end && !(items.length === end + 1 && text(end) === ';')) return undefined
  const specifier = decodeStringLiteral(text(binding + 4))
  if (specifier === undefined) return undefined
  return { name: text(binding), source: specifier, isTypeOnly, end: items[items.length - 1].end }
}

/** Zero-tokenization depth-0 scanner for standard static import/export statements. */
function scanStaticModuleReferencesFast(source: string): ModuleReference[] | null {
  const references: ModuleReference[] = []
  const n = source.length
  let i = 0
  let depth = 0
  let prevNonWs = 0
  const templateBraceDepths: number[] = []
  let inTemplate = false

  const skipTrivia = (pos: number): number => {
    let p = pos
    while (p < n) {
      const c = source.charCodeAt(p)
      if (c === 32 || c === 9 || c === 10 || c === 13 || c === 12 || c === 11) {
        p++
        continue
      }
      if (c === 47 /* / */ && p + 1 < n) {
        const next = source.charCodeAt(p + 1)
        if (next === 47 /* / */) {
          const nl = source.indexOf('\n', p + 2)
          p = nl === -1 ? n : nl + 1
          continue
        }
        if (next === 42 /* * */) {
          const close = source.indexOf('*/', p + 2)
          p = close === -1 ? n : close + 2
          continue
        }
      }
      break
    }
    return p
  }

  const readWordEnd = (pos: number): number => {
    let p = pos
    if (p < n && isIdentStart(source.charCodeAt(p))) {
      p++
      while (p < n && isIdentChar(source.charCodeAt(p))) p++
    }
    return p
  }

  const readQuotedEnd = (pos: number): number => {
    const q = source.charCodeAt(pos)
    let p = pos + 1
    while (p < n) {
      const c = source.charCodeAt(p)
      if (c === 92 /* \ */) {
        p += (p + 2 < n && source.charCodeAt(p + 1) === 13 && source.charCodeAt(p + 2) === 10) ? 3 : 2
        continue
      }
      if (c === q) return p + 1
      if (c === 10 || c === 13) return -1
      p++
    }
    return -1
  }

  const readBraceEnd = (pos: number): number => {
    let p = pos + 1
    let d = 1
    while (p < n && d > 0) {
      const c = source.charCodeAt(p)
      if (c === 123 /* { */) { d++; p++ }
      else if (c === 125 /* } */) { d--; p++ }
      else if (c === 39 || c === 34) {
        const qEnd = readQuotedEnd(p)
        if (qEnd < 0) return -1
        p = qEnd
      }
      else if (c === 47 && p + 1 < n && (source.charCodeAt(p + 1) === 47 || source.charCodeAt(p + 1) === 42)) {
        p = skipTrivia(p)
      }
      else if (c === 59 /* ; */ || c === 96 /* ` */) {
        return -1
      }
      else { p++ }
    }
    return d === 0 ? p : -1
  }

  const pushQuoted = (start: number, kind: ModuleReference['kind'], isTypeOnly: boolean, category: ModuleReference['category']): number => {
    if (start >= n) return start
    const q = source.charCodeAt(start)
    if (q !== 39 && q !== 34) return start
    const end = readQuotedEnd(start)
    if (end < 0) return start
    const raw = source.slice(start, end)
    const specifier = raw.includes('\\') ? decodeStringLiteral(raw) : raw.slice(1, -1)
    if (specifier !== undefined) {
      references.push({ specifier, kind, isTypeOnly, category, start, end })
    }
    return end
  }

  while (i < n) {
    if (inTemplate) {
      const c = source.charCodeAt(i)
      if (c === 92 /* \ */) { i += 2; continue }
      if (c === 96 /* ` */) { inTemplate = false; prevNonWs = 96; i++; continue }
      if (c === 36 /* $ */ && i + 1 < n && source.charCodeAt(i + 1) === 123 /* { */) {
        templateBraceDepths.push(depth)
        depth++
        inTemplate = false
        prevNonWs = 123
        i += 2
        continue
      }
      i++
      continue
    }

    const c = source.charCodeAt(i)
    if (c <= 32) { i++; continue }
    if (c === 47 /* / */) {
      const next = source.charCodeAt(i + 1)
      if (next === 47) {
        const nl = source.indexOf('\n', i + 2)
        i = nl === -1 ? n : nl + 1
        continue
      }
      if (next === 42) {
        const close = source.indexOf('*/', i + 2)
        i = close === -1 ? n : close + 2
        continue
      }
      if (isRegexStart(source, i)) {
        i = skipRegexLiteral(source, i)
        prevNonWs = 47
        continue
      }
      prevNonWs = 47
      i++
      continue
    }
    if (c === 39 || c === 34) {
      const qEnd = readQuotedEnd(i)
      i = qEnd < 0 ? n : qEnd
      prevNonWs = c
      continue
    }
    if (c === 96 /* ` */) { inTemplate = true; i++; continue }
    if (c === 123 || c === 40 || c === 91) { depth++; prevNonWs = c; i++; continue }
    if (c === 125 || c === 41 || c === 93) {
      if (depth > 0) depth--
      if (c === 125 && templateBraceDepths.length > 0 && depth === templateBraceDepths[templateBraceDepths.length - 1]) {
        templateBraceDepths.pop()
        inTemplate = true
      }
      prevNonWs = c
      i++
      continue
    }

    if (depth === 0 && prevNonWs !== 46 /* . */ && prevNonWs !== 35 /* # */ && (c === 101 /* e */ || c === 105 /* i */)) {
      const wEnd = readWordEnd(i)
      const wLen = wEnd - i
      if (c === 101 && wLen === 6 && source.startsWith('export', i)) {
        let p = skipTrivia(wEnd)
        let isTypeOnly = false
        if (source.startsWith('type', p) && (p + 4 >= n || !isIdentChar(source.charCodeAt(p + 4)))) {
          const afterType = skipTrivia(p + 4)
          const tc = source.charCodeAt(afterType)
          if (tc === 42 /* * */ || tc === 123 /* { */) {
            isTypeOnly = true
            p = afterType
          }
        }
        const pc = source.charCodeAt(p)
        if (pc === 42 /* * */) {
          let afterStar = skipTrivia(p + 1)
          let kind: ModuleReference['kind'] = 'export-star'
          if (source.startsWith('as', afterStar) && (afterStar + 2 >= n || !isIdentChar(source.charCodeAt(afterStar + 2)))) {
            const afterAs = skipTrivia(afterStar + 2)
            const ac = source.charCodeAt(afterAs)
            const nameEnd = (ac === 39 || ac === 34) ? readQuotedEnd(afterAs) : readWordEnd(afterAs)
            if (nameEnd > afterAs) {
              kind = 'export-star-as'
              afterStar = skipTrivia(nameEnd)
            }
          }
          if (source.startsWith('from', afterStar) && (afterStar + 4 >= n || !isIdentChar(source.charCodeAt(afterStar + 4)))) {
            const qStart = skipTrivia(afterStar + 4)
            const qEnd = pushQuoted(qStart, kind, isTypeOnly, 'export')
            if (qEnd > qStart) { i = qEnd; prevNonWs = 39; continue }
          }
        }
        else if (pc === 123 /* { */) {
          const bEnd = readBraceEnd(p)
          if (bEnd > 0) {
            const afterBrace = skipTrivia(bEnd)
            if (source.startsWith('from', afterBrace) && (afterBrace + 4 >= n || !isIdentChar(source.charCodeAt(afterBrace + 4)))) {
              const qStart = skipTrivia(afterBrace + 4)
              const qEnd = pushQuoted(qStart, 'export-named', isTypeOnly, 'export')
              if (qEnd > qStart) { i = qEnd; prevNonWs = 39; continue }
            }
            i = bEnd
            prevNonWs = 125
            continue
          }
        }
        prevNonWs = 97
        i = wEnd
        continue
      }
      if (c === 105 && wLen === 6 && source.startsWith('import', i)) {
        let p = skipTrivia(wEnd)
        const pc0 = source.charCodeAt(p)
        if (pc0 === 40 /* ( */) return null
        if (pc0 === 39 || pc0 === 34) {
          const qEnd = pushQuoted(p, 'import', false, 'static-import')
          if (qEnd > p) { i = qEnd; prevNonWs = 39; continue }
        }
        let isTypeOnly = false
        if (source.startsWith('type', p) && (p + 4 >= n || !isIdentChar(source.charCodeAt(p + 4)))) {
          const afterType = skipTrivia(p + 4)
          const tc = source.charCodeAt(afterType)
          const isFrom = source.startsWith('from', afterType) && (afterType + 4 >= n || !isIdentChar(source.charCodeAt(afterType + 4)))
          if (!isFrom && tc !== 61 /* = */ && tc !== 44 /* , */) {
            isTypeOnly = true
            p = afterType
          }
        }
        else if (source.startsWith('defer', p) && (p + 5 >= n || !isIdentChar(source.charCodeAt(p + 5)))) {
          const afterDefer = skipTrivia(p + 5)
          if (source.charCodeAt(afterDefer) === 42 /* * */) p = afterDefer
        }
        const pc = source.charCodeAt(p)
        let afterClause = -1
        if (isIdentStart(pc)) {
          const afterIdent = skipTrivia(readWordEnd(p))
          if (source.charCodeAt(afterIdent) === 44 /* , */) {
            const afterComma = skipTrivia(afterIdent + 1)
            const cc = source.charCodeAt(afterComma)
            if (cc === 42 /* * */) {
              const afterAs = skipTrivia(afterComma + 1)
              if (source.startsWith('as', afterAs) && (afterAs + 2 >= n || !isIdentChar(source.charCodeAt(afterAs + 2)))) {
                const nsEnd = readWordEnd(skipTrivia(afterAs + 2))
                afterClause = skipTrivia(nsEnd)
              }
            }
            else if (cc === 123 /* { */) {
              const bEnd = readBraceEnd(afterComma)
              if (bEnd > 0) afterClause = skipTrivia(bEnd)
            }
          }
          else {
            afterClause = afterIdent
          }
        }
        else if (pc === 42 /* * */) {
          const afterAs = skipTrivia(p + 1)
          if (source.startsWith('as', afterAs) && (afterAs + 2 >= n || !isIdentChar(source.charCodeAt(afterAs + 2)))) {
            const nsEnd = readWordEnd(skipTrivia(afterAs + 2))
            afterClause = skipTrivia(nsEnd)
          }
        }
        else if (pc === 123 /* { */) {
          const bEnd = readBraceEnd(p)
          if (bEnd > 0) afterClause = skipTrivia(bEnd)
        }
        if (afterClause >= 0 && source.startsWith('from', afterClause) && (afterClause + 4 >= n || !isIdentChar(source.charCodeAt(afterClause + 4)))) {
          const qStart = skipTrivia(afterClause + 4)
          const qEnd = pushQuoted(qStart, 'import', isTypeOnly, 'static-import')
          if (qEnd > qStart) { i = qEnd; prevNonWs = 39; continue }
        }
        prevNonWs = 97
        i = wEnd
        continue
      }
    }

    if (isIdentStart(c)) {
      const wEnd = readWordEnd(i)
      if (c === 105 && wEnd - i === 6 && prevNonWs !== 46 /* . */ && prevNonWs !== 35 /* # */ && source.startsWith('import', i)) {
        if (source.charCodeAt(skipTrivia(wEnd)) === 40 /* ( */) return null
      }
      i = wEnd
      prevNonWs = 97
    }
    else {
      prevNonWs = c
      i++
    }
  }
  return references
}

/** Source-order grammatical module literals, retaining spans for safe rewriting. */
export function scanModuleReferences(source: string): ModuleReference[] {
  if (!source.includes('import') && !source.includes('from') && !source.includes('module')) {
    return []
  }
  if (!source.includes('import(') && !source.includes('require') && !(source.includes('declare') && source.includes('module'))) {
    const fast = scanStaticModuleReferencesFast(source)
    if (fast !== null) return fast
  }
  const tokens = tokenizeDeclarationSyntax(source)
  const references: ModuleReference[] = []
  const seen = new Set<number>()
  const text = (index: number): string => index >= 0 && index < tokens.length ? source.slice(tokens[index].start, tokens[index].end) : ''
  const quoted = (index: number): boolean => tokens[index]?.kind === 'quoted'
  const word = (index: number): boolean => tokens[index]?.kind === 'word'
  const augmentations: number[] = []
  let externalModule = false
  let depth = 0
  if (source.includes('declare') && source.includes('module')) {
    for (let index = 0; index < tokens.length; index++) {
      const current = text(index)
      if (depth === 0 && word(index) && text(index - 1) !== '.' && text(index - 1) !== '#') {
        if (current === 'export' || current === 'import' && text(index + 1) !== '(' && text(index + 1) !== '.') externalModule = true
        if (current === 'declare' && text(index + 1) === 'module' && quoted(index + 2) && text(index + 3) === '{') augmentations.push(index + 2)
      }
      if (current === '{' || current === '(' || current === '[') depth++
      else if (current === '}' || current === ')' || current === ']') depth--
    }
  }

  function bindingEnd(start: number, exporting = false): number {
    if (text(start) === '*') {
      if (text(start + 1) === 'as') return word(start + 2) || (exporting && quoted(start + 2)) ? start + 3 : -1
      return exporting ? start + 1 : -1
    }
    if (text(start) !== '{') return -1
    let depth = 1
    for (let index = start + 1; index < tokens.length; index++) {
      if (text(index) === '{') depth++
      else if (text(index) === '}' && --depth === 0) return index + 1
      else if (tokens[index].kind === 'literal' || text(index) === ';') return -1
    }
    return -1
  }

  function add(index: number, kind: ModuleReference['kind'], isTypeOnly: boolean, category: ModuleReference['category']): void {
    const token = tokens[index]
    if (!token || token.kind !== 'quoted' || seen.has(token.start)) return
    const specifier = decodeStringLiteral(source.slice(token.start, token.end))
    if (specifier === undefined) return
    seen.add(token.start)
    references.push({ specifier, kind, isTypeOnly, category, start: token.start, end: token.end })
  }

  for (let index = 0; index < tokens.length; index++) {
    if (!word(index) || text(index - 1) === '.' || text(index - 1) === '#') continue
    const keyword = text(index)
    let next = index + 1
    if (keyword === 'export') {
      const typeOnly = text(next) === 'type'
      if (typeOnly) next++
      const kind = text(next) === '*' ? (text(next + 1) === 'as' ? 'export-star-as' : 'export-star') : 'export-named'
      const afterBinding = bindingEnd(next, true)
      if (afterBinding >= 0 && text(afterBinding) === 'from') add(afterBinding + 1, kind, typeOnly, 'export')
    }
    else if (keyword === 'import') {
      if (quoted(next)) { add(next, 'import', false, 'static-import'); continue }
      if (text(next) === '(') {
        if (text(next + 2) === ')' || text(next + 2) === ',') add(next + 1, 'import', false, 'import-type')
        continue
      }
      const typeOnly = text(next) === 'type' && text(next + 1) !== 'from' && text(next + 1) !== '=' && text(next + 1) !== ','
      if (typeOnly) next++
      if (!typeOnly && text(next) === 'defer' && text(next + 1) === '*') next++
      if (word(next)) {
        next++
        if (text(next) === '=') {
          if (text(next + 1) === 'require' && text(next + 2) === '(' && text(next + 4) === ')') add(next + 3, 'import', typeOnly, 'static-import')
          continue
        }
        if (text(next) === ',') next = bindingEnd(next + 1)
      }
      else next = bindingEnd(next)
      if (next >= 0 && text(next) === 'from') add(next + 1, 'import', typeOnly, 'static-import')
    }
  }
  if (externalModule && augmentations.length) {
    for (const index of augmentations) add(index, 'import', true, 'augmentation')
    references.sort((left, right) => left.start - right.start)
  }
  return references
}

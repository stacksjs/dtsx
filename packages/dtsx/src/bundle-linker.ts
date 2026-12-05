/**
 * Declaration bundle linker.
 *
 * Links the per-file declarations dtsx already generated into one
 * self-contained `.d.ts` per entrypoint, the way rollup-plugin-dts and
 * api-extractor roll declarations up:
 *
 * - every declaration of every reachable file is inlined once, unexported;
 * - relative imports and re-exports are resolved to those declarations
 *   instead of being dropped, so `export { a as b } from './x'`,
 *   `export { default as X } from './x'`, `export * as ns from './x'` and
 *   `import * as ns from './x'` keep working (#3090);
 * - names that collide across files are renamed in the file that declares
 *   them second, and aliased imports are rewritten to the name they point at;
 * - the entry's export surface is written as one export clause at the end.
 *
 * It works on generated declaration text rather than on source, so every
 * inferred type is the one per-file generation produced.
 */
import { dirname, extname, join, relative, resolve } from 'node:path'
import { isExternalModuleSource } from './declaration-references'
import { scanAmbientDeclarationMembers } from './extractor/scanner'
import { resolveRelativeSpecifier } from './module-graph'
import { decodeStringLiteral, tokenizeDeclarationSyntax } from './module-references'
import { parseImportDetailed } from './processor/imports'

export interface LinkBundleOptions {
  /** Base for the `// From:` file headers */
  cwd: string
  /** Keep leading comments (JSDoc) on inlined declarations */
  keepComments?: boolean
}

export interface LinkBundleResult {
  content: string
  /** Files whose declarations were inlined */
  files: string[]
  /** Names exported from the bundle */
  exportCount: number
  /** Problems that could not be linked; the bundle is still written */
  warnings: string[]
}

export interface DeclarationStatement {
  text: string
  comments: string[]
}

type Binding =
| { kind: 'local', name: string }
| { kind: 'namespace', file: string }
| { kind: 'external', source: string, imported: string }
| { kind: 'external-namespace', source: string }

interface ExportSpecifier {
  local: string
  exported: string
}

interface ModuleInfo {
  file: string
  declarations: Array<{ statement: DeclarationStatement, name: string | null, emit: string }>
  /** Local name -> declaration name in this file (always the same name) */
  declared: Set<string>
  /** Local import binding -> what it imports */
  imports: Map<string, { specifier: string, imported: string }>
  /** Exported name -> local name, for `export <decl>`, `export { a as b }` and `export default X` */
  localExports: Map<string, string>
  /** `export { a as b } from 'x'` */
  namedReExports: Array<{ specifier: string, imported: string, exported: string }>
  /** `export * from 'x'` */
  starReExports: string[]
  /** `export * as ns from 'x'` */
  namespaceReExports: Array<{ specifier: string, exported: string }>
  /** `declare module 'x'`, `declare global`, `export as namespace` */
  verbatim: DeclarationStatement[]
  augmentations: Array<{ statement: DeclarationStatement, specifier: string, body: string }>
  /** Triple-slash directives */
  directives: string[]
}

function ambientBlock(text: string): { specifier?: string, body: string, start: number, end: number } | undefined {
  if (!text.startsWith('declare') && !(text.startsWith('export') && text.includes('declare'))) return undefined
  if (!text.includes('module') && !text.includes('global')) return undefined
  const tokens = tokenizeDeclarationSyntax(text)
  const word = (index: number): string => tokens[index] ? text.slice(tokens[index].start, tokens[index].end) : ''
  let index = word(0) === 'export' ? 1 : 0
  if (word(index++) !== 'declare') return undefined
  let specifier: string | undefined
  if (word(index) === 'module' && tokens[index + 1]?.kind === 'quoted') {
    specifier = decodeStringLiteral(word(index + 1))
    if (specifier === undefined) return undefined
    index += 2
  }
  else if (word(index++) !== 'global') return undefined
  if (word(index) !== '{') return undefined
  const start = tokens[index].end
  let depth = 1
  for (index++; index < tokens.length; index++) {
    if (word(index) === '{') depth++
    else if (word(index) === '}' && --depth === 0) return { specifier, body: text.slice(start, tokens[index].start), start, end: tokens[index].start }
  }
  return undefined
}

function isStmtStartChar(code: number): boolean {
  return (code >= 65 && code <= 90)
    || (code >= 97 && code <= 122)
    || (code >= 48 && code <= 57)
    || code === 95 // _
    || code === 36 // $
    || code === 64 // @
    || code === 47 // /
}

function isIdentStartCode(code: number): boolean {
  return (code >= 65 && code <= 90) || (code >= 97 && code <= 122) || code === 95 || code === 36
}

function isIdentPartCode(code: number): boolean {
  return (code >= 65 && code <= 90) || (code >= 97 && code <= 122) || (code >= 48 && code <= 57) || code === 95 || code === 36
}

function isWhitespaceCode(code: number): boolean {
  return code === 32 || code === 9 || code === 10 || code === 13 || code === 12 || code === 11 || code === 0xFEFF
}

/**
 * Split generated declaration text into top-level statements, each with the
 * comments that lead it. dtsx writes one top-level statement per line start;
 * nested lines are indented, and a continuation at column 0 starts with a
 * bracket or an operator, never an identifier.
 */
export function splitTopLevelStatements(text: string): DeclarationStatement[] {
  const statements: DeclarationStatement[] = []
  let pendingComments: string[] = []
  let start = 0
  let depth = 0
  // Stack of open template literals; each entry is the brace depth at which
  // its `${` was opened.
  const templates: number[] = []
  let inTemplate = false
  let i = 0
  const n = text.length

  const flush = (end: number): void => {
    const chunk = text.slice(start, end).trim()
    start = end
    if (!chunk) return
    if (isCommentOnly(chunk)) {
      pendingComments.push(chunk)
      return
    }
    statements.push({ text: chunk, comments: pendingComments })
    pendingComments = []
  }

  while (i < n) {
    const c = text.charCodeAt(i)
    if (inTemplate) {
      if (c === 92 /* \ */) { i += 2; continue }
      if (c === 96 /* ` */) { inTemplate = false; i++; continue }
      if (c === 36 /* $ */ && text.charCodeAt(i + 1) === 123 /* { */) {
        templates.push(depth)
        depth++
        inTemplate = false
        i += 2
        continue
      }
      i++
      continue
    }
    if (c === 47 /* / */) {
      const next = text.charCodeAt(i + 1)
      if (next === 42 /* * */) {
        const end = text.indexOf('*/', i + 2)
        i = end === -1 ? n : end + 2
        continue
      }
      if (next === 47 /* / */) {
        const end = text.indexOf('\n', i)
        i = end === -1 ? n : end
        continue
      }
    }
    if (c === 39 /* ' */ || c === 34 /* " */) {
      i++
      while (i < n) {
        const sc = text.charCodeAt(i)
        if (sc === c || sc === 10) break
        if (sc === 92 /* \ */) i++
        i++
      }
      i++
      continue
    }
    if (c === 96 /* ` */) { inTemplate = true; i++; continue }
    if (c === 40 /* ( */ || c === 91 /* [ */ || c === 123 /* { */) { depth++; i++; continue }
    if (c === 41 /* ) */ || c === 93 /* ] */ || c === 125 /* } */) {
      depth--
      if (templates.length > 0 && c === 125 && depth === templates[templates.length - 1]) {
        templates.pop()
        inTemplate = true
      }
      i++
      continue
    }
    if (depth === 0 && c === 59 /* ; */) {
      flush(i + 1)
      i++
      continue
    }
    if (depth === 0 && c === 10 /* \n */) {
      if (i + 1 < n && isStmtStartChar(text.charCodeAt(i + 1))) flush(i + 1)
      i++
      continue
    }
    i++
  }
  flush(n)
  return statements
}

function isCommentOnly(chunk: string): boolean {
  let i = 0
  while (i < chunk.length) {
    while (i < chunk.length && isWhitespaceCode(chunk.charCodeAt(i))) i++
    if (i >= chunk.length) return true
    if (chunk.startsWith('//', i)) {
      const end = chunk.indexOf('\n', i)
      i = end === -1 ? chunk.length : end
      continue
    }
    if (chunk.startsWith('/*', i)) {
      const end = chunk.indexOf('*/', i + 2)
      if (end === -1) return true
      i = end + 2
      continue
    }
    return false
  }
  return true
}

function parseSpecifierList(list: string): ExportSpecifier[] {
  const result: ExportSpecifier[] = []
  for (const raw of list.split(',')) {
    const part = raw.replace(/\/\*[\s\S]*?\*\//g, '').trim().replace(/^type\s+/, '')
    if (!part) continue
    const match = part.match(/^([\w$]+)(?:\s+as\s+([\w$]+))?$/)
    if (!match) continue
    result.push({ local: match[1], exported: match[2] ?? match[1] })
  }
  return result
}

const DECLARATION_HEAD = /^(?:export\s+)?(default\s+)?(?:declare\s+)?(abstract\s+)?(class|interface|type|function\s*\*?|enum|const\s+enum|namespace|module|const|let|var|async\s+function)\b\s*([\w$]+)?/

/** Turn an `export`ed statement into its unexported, ambient form. */
function toLocalDeclaration(text: string, name: string): string {
  let body = text.replace(/^export\s+/, '')
  const isDefault = /^default\s+/.test(body)
  body = body.replace(/^default\s+/, '')
  if (isDefault) {
    // An anonymous default declaration takes the synthesized name.
    body = body.replace(/^((?:declare\s+)?(?:abstract\s+)?(?:class|function\s*\*?|async\s+function\s*\*?))\s*(?=[(<{])/, (_, head: string) => `${head.trimEnd()} ${name}`)
  }
  if (/^(?:interface|type)\b/.test(body) || /^declare\b/.test(body)) return body
  return `declare ${body}`
}

function parseModule(file: string, dts: string, nested = false): ModuleInfo {
  const info: ModuleInfo = {
    file,
    declarations: [],
    declared: new Set(),
    imports: new Map(),
    localExports: new Map(),
    namedReExports: [],
    starReExports: [],
    namespaceReExports: [],
    verbatim: [],
    augmentations: [],
    directives: [],
  }

  const statements = nested
    ? scanAmbientDeclarationMembers(dts, file).map(declaration => ({ text: declaration.text, comments: [...declaration.leadingComments ?? []] }))
    : splitTopLevelStatements(dts)
  let externalModule: boolean | undefined
  for (const statement of statements) {
    // Triple-slash directives arrive as leading comments; keep them apart.
    statement.comments = statement.comments.filter((comment) => {
      if (/^\/\/\/\s*</.test(comment)) {
        info.directives.push(...comment.split('\n').map(line => line.trim()).filter(line => line.startsWith('///')))
        return false
      }
      return true
    })

    const text = statement.text.replace(/;\s*$/, '').trim()

    if (text.startsWith('import')) {
      const imported = parseImportDetailed(text)
      if (imported && !imported.isImportEquals) {
        const specifier = imported.source
        if (imported.defaultName) info.imports.set(imported.defaultName, { specifier, imported: 'default' })
        if (imported.namespaceName) info.imports.set(imported.namespaceName, { specifier, imported: '*' })
        for (const named of imported.namedItems) info.imports.set(named.name, { specifier, imported: /^['"]/.test(named.originalName) ? decodeStringLiteral(named.originalName)! : named.originalName })
        continue
      }
      if (/^import\s+['"]/.test(text)) {
        info.verbatim.push(statement)
        continue
      }
    }

    if (text.startsWith('export')) {
      let match = text.match(/^export\s+(?:type\s+)?\*\s+as\s+([\w$]+)\s+from\s+(['"])([^'"]+)\2/)
      if (match) {
        info.namespaceReExports.push({ specifier: match[3], exported: match[1] })
        continue
      }
      match = text.match(/^export\s+(?:type\s+)?\*\s+from\s+(['"])([^'"]+)\1/)
      if (match) {
        info.starReExports.push(match[2])
        continue
      }
      match = text.match(/^export\s+(?:type\s+)?\{([\s\S]*)\}\s+from\s+(['"])([^'"]+)\2/)
      if (match) {
        for (const spec of parseSpecifierList(match[1])) info.namedReExports.push({ specifier: match[3], imported: spec.local, exported: spec.exported })
        continue
      }
      match = text.match(/^export\s+(?:type\s+)?\{([\s\S]*)\}$/)
      if (match) {
        for (const spec of parseSpecifierList(match[1])) info.localExports.set(spec.exported, spec.local)
        continue
      }
      match = text.match(/^export\s+default\s+([\w$]+)$/)
      if (match && isIdentStartCode(match[1].charCodeAt(0))) {
        info.localExports.set('default', match[1])
        continue
      }
    }
    const block = ambientBlock(text)
    if (block?.specifier !== undefined && (externalModule ??= isExternalModuleSource(dts))) {
      info.augmentations.push({ statement, specifier: block.specifier, body: block.body })
      continue
    }
    if (/^export\s+as\s+namespace\b/.test(text) || block) {
      info.verbatim.push(statement)
      continue
    }

    const head = text.match(DECLARATION_HEAD)
    if (head) {
      const isDefault = !!head[1]
      const name = head[4] ?? (isDefault ? '_default' : null)
      if (name) {
        info.declared.add(name)
        if (/^export\s/.test(text)) info.localExports.set(isDefault ? 'default' : name, name)
        info.declarations.push({ statement, name, emit: toLocalDeclaration(statement.text, name) })
        continue
      }
    }

    // `export =` and anything unrecognised is kept as written.
    info.declarations.push({ statement, name: null, emit: statement.text })
  }

  return info
}

const MEMBER_MODIFIERS = new Set([
  'readonly', 'static', 'public', 'protected', 'private', 'abstract', 'override', 'accessor', 'get', 'set', 'async', 'declare',
])

const renameFilterCache = new WeakMap<Map<string, string>, { firstAscii: Uint8Array, hasNonAscii: boolean, minLen: number, maxLen: number }>()

function hasAnyRenamedIdentifier(text: string, renames: Map<string, string>): boolean {
  if (renames.size <= 16) {
    for (const key of renames.keys()) {
      if (text.includes(key)) return true
    }
    return false
  }
  let filter = renameFilterCache.get(renames)
  if (!filter) {
    const firstAscii = new Uint8Array(128)
    let hasNonAscii = false
    let minLen = Number.POSITIVE_INFINITY
    let maxLen = 0
    for (const key of renames.keys()) {
      if (key.length === 0) continue
      const c = key.charCodeAt(0)
      if (c < 128) firstAscii[c] = 1
      else hasNonAscii = true
      if (!hasNonAscii) {
        for (let k = 1; k < key.length; k++) {
          if (key.charCodeAt(k) >= 128) { hasNonAscii = true; break }
        }
      }
      if (key.length < minLen) minLen = key.length
      if (key.length > maxLen) maxLen = key.length
    }
    filter = { firstAscii, hasNonAscii, minLen, maxLen }
    renameFilterCache.set(renames, filter)
  }
  const { firstAscii, hasNonAscii, minLen, maxLen } = filter
  if (hasNonAscii) return true
  const n = text.length
  if (n < minLen) return false
  for (let i = 0; i < n; ) {
    const c = text.charCodeAt(i)
    if (!isIdentStartCode(c)) { i++; continue }
    const start = i++
    while (i < n && isIdentPartCode(text.charCodeAt(i))) i++
    const len = i - start
    if (len >= minLen && len <= maxLen && firstAscii[c] === 1) {
      if (renames.has(text.slice(start, i))) return true
    }
  }
  return false
}

/**
 * Rename identifier references in declaration text. Strings, comments,
 * qualified-name members (`a.b`) and property or parameter names (`{ b: T }`,
 * `(b: T)`) are left alone.
 */
export function renameIdentifiers(text: string, renames: Map<string, string>): string {
  if (renames.size === 0 || !hasAnyRenamedIdentifier(text, renames)) return text
  const hasGenerics = text.includes('<')
  const hasNamespace = text.includes('namespace') || text.includes('module')
  const hasBacktick = text.includes('`')
  let literalEnds: Map<number, number> | undefined
  let shadowed: Set<number> | undefined

  if (hasGenerics || hasNamespace || hasBacktick) {
    const tokens = tokenizeDeclarationSyntax(text)
    const tokenCount = tokens.length
    if (hasBacktick) {
      for (let idx = 0; idx < tokenCount; idx++) {
        if (tokens[idx].kind === 'literal') {
          literalEnds ??= new Map()
          literalEnds.set(tokens[idx].start, tokens[idx].end)
        }
      }
    }
    if (hasGenerics || hasNamespace) {
      const texts = new Array<string>(tokenCount)
      for (let idx = 0; idx < tokenCount; idx++) texts[idx] = text.slice(tokens[idx].start, tokens[idx].end)
      const tokenText = (index: number): string => (index >= 0 && index < tokenCount) ? texts[index] : ''
      const pairs = new Int32Array(tokenCount).fill(-1)
      const stack: number[] = []
      for (let index = 0; index < tokenCount; index++) {
        const word = texts[index]
        if (word.length === 1) {
          if (word === '(' || word === '[' || word === '{' || word === '<') stack.push(index)
          else if ((word === ')' || word === ']' || word === '}' || word === '>') && !(word === '>' && tokenText(index - 1) === '=')) {
            const open = stack.length > 0 ? stack[stack.length - 1] : -1
            if (open !== -1) {
              const opener = texts[open]
              if ((opener === '(' && word === ')') || (opener === '[' && word === ']') || (opener === '{' && word === '}') || (opener === '<' && word === '>')) {
                stack.pop()
                pairs[open] = index
              }
            }
          }
        }
      }
      const signatureEnd = (start: number): number => {
        for (let index = start; index < tokenCount; index++) {
          const w = texts[index]
          if (w === ';' || w === ',' || w === ')' || w === ']' || w === '}' || (w === '>' && tokenText(index - 1) !== '=')) return index
          const close = pairs[index]
          if (close !== -1) index = close
        }
        return tokenCount
      }
      if (hasGenerics) {
        for (let open = 0; open < tokenCount; open++) {
          if (texts[open] !== '<') continue
          const close = pairs[open]
          if (close === -1) continue
          const prev2 = tokenText(open - 2)
          const declaration = prev2 === 'class' || prev2 === 'interface' || prev2 === 'type'
          if (!declaration && tokenText(close + 1) !== '(') continue
          const names = new Set<string>()
          for (let index = open + 1; index < close; index++) {
            if (index === open + 1 || tokenText(index - 1) === ',') {
              while (index < close && (texts[index] === 'const' || texts[index] === 'in' || texts[index] === 'out')) index++
              if (index < close && tokens[index].kind === 'word' && renames.has(texts[index])) names.add(texts[index])
            }
            const nested = pairs[index]
            if (nested !== -1) index = nested
          }
          if (names.size === 0) continue
          let end = signatureEnd(close + 1)
          if (declaration && prev2 !== 'type') {
            for (let index = close + 1; index < tokenCount; index++) {
              if (texts[index] === '{') {
                const closeBrace = pairs[index]
                if (closeBrace !== -1) end = closeBrace
                break
              }
              const nested = pairs[index]
              if (nested !== -1) index = nested
            }
          }
          for (let index = open + 1; index < end; index++) {
            const valueHeritage = prev2 === 'class' && index > close && tokenText(index - 1) === 'extends'
            if (names.has(texts[index]) && tokenText(index - 1) !== 'typeof' && !valueHeritage) {
              shadowed ??= new Set()
              shadowed.add(tokens[index].start)
            }
          }
        }
      }
      if (hasNamespace) {
        for (let index = 0; index < tokenCount; index++) {
          const w = texts[index]
          if ((w !== 'namespace' && w !== 'module') || tokens[index + 1]?.kind !== 'word' || tokenText(index + 2) !== '{') continue
          const close = pairs[index + 2]
          if (close === -1) continue
          const declarations = scanAmbientDeclarationMembers(text.slice(tokens[index + 2].end, tokens[close].start), 'bundle-namespace.ts')
          const typeNames = new Set<string>()
          const valueNames = new Set<string>()
          for (const item of declarations) {
            if (!renames.has(item.name)) continue
            if (item.kind === 'class' || item.kind === 'interface' || item.kind === 'type' || item.kind === 'enum' || item.kind === 'module' || item.kind === 'namespace') typeNames.add(item.name)
            if (item.kind === 'class' || item.kind === 'variable' || item.kind === 'function' || item.kind === 'enum' || item.kind === 'module' || item.kind === 'namespace') valueNames.add(item.name)
          }
          if (typeNames.size === 0 && valueNames.size === 0) continue
          for (let member = index + 3; member < close; member++) {
            const names = tokenText(member - 1) === 'typeof' ? valueNames : typeNames
            if (names.has(texts[member])) {
              shadowed ??= new Set()
              shadowed.add(tokens[member].start)
            }
          }
        }
      }
    }
  }

  let out = ''
  let chunkStart = 0
  let i = 0
  const n = text.length
  let lastSignificant = 10 // '\n'
  let lastNonNewline = 59 // ';'
  let atMemberStart = true
  const containers: number[] = []
  while (i < n) {
    if (literalEnds !== undefined) {
      const literalEnd = literalEnds.get(i)
      if (literalEnd !== undefined) {
        i = literalEnd
        lastSignificant = 96 // '`'
        lastNonNewline = 96
        atMemberStart = false
        continue
      }
    }
    const code = text.charCodeAt(i)
    if (code === 47) { // '/'
      const next = text.charCodeAt(i + 1)
      if (next === 42) { // '*'
        const end = text.indexOf('*/', i + 2)
        i = end === -1 ? n : end + 2
        continue
      }
      if (next === 47) { // '/'
        const end = text.indexOf('\n', i)
        i = end === -1 ? n : end
        continue
      }
    }
    if (code === 39 || code === 34) { // '\'' or '"'
      let j = i + 1
      while (j < n) {
        const jc = text.charCodeAt(j)
        if (jc === code || jc === 10) break
        if (jc === 92) j++
        j++
      }
      i = j + 1
      lastSignificant = code
      lastNonNewline = code
      atMemberStart = false
      continue
    }
    if (isIdentStartCode(code)) {
      let j = i + 1
      while (j < n && isIdentPartCode(text.charCodeAt(j))) j++
      const word = text.slice(i, j)
      const replacement = renames.get(word)
      const container = containers.length > 0 ? containers[containers.length - 1] : 0
      const isModifierPos: boolean = atMemberStart && MEMBER_MODIFIERS.has(word)
      if (replacement !== undefined && lastSignificant !== 46 /* '.' */ && !shadowed?.has(i)) {
        let k = j
        while (k < n && (text.charCodeAt(k) === 32 || text.charCodeAt(k) === 9)) k++
        const kc = text.charCodeAt(k)
        const isPropOrParamKey = atMemberStart
          && (kc === 58 /* ':' */ || (kc === 63 /* '?' */ && text.charCodeAt(k + 1) === 58))
        let isMethodName = false
        if (atMemberStart && container === 123 /* '{' */) {
          if (kc === 40 /* '(' */ || (kc === 63 /* '?' */ && text.charCodeAt(k + 1) === 40)) {
            isMethodName = true
          }
          else if (kc === 60 /* '<' */) {
            let depth = 1
            let m = k + 1
            while (m < n && depth > 0) {
              const mc = text.charCodeAt(m)
              if (mc === 60) depth++
              else if (mc === 62 && text.charCodeAt(m - 1) !== 61) depth--
              m++
            }
            while (m < n && (text.charCodeAt(m) === 32 || text.charCodeAt(m) === 9)) m++
            if (depth === 0 && text.charCodeAt(m) === 40 /* '(' */) isMethodName = true
          }
        }
        if (!isPropOrParamKey && !isMethodName) {
          out += text.slice(chunkStart, i) + replacement
          chunkStart = j
        }
      }
      lastSignificant = 97 // 'a'
      lastNonNewline = 97
      atMemberStart = isModifierPos
      i = j
      continue
    }
    if (code === 123 /* '{' */ || code === 40 /* '(' */ || code === 91 /* '[' */) {
      containers.push(code)
      lastSignificant = code
      lastNonNewline = code
      atMemberStart = code === 123 || code === 40
    }
    else if (code === 125 /* '}' */ || code === 41 /* ')' */ || code === 93 /* ']' */) {
      if (containers.length > 0) containers.pop()
      lastSignificant = code
      lastNonNewline = code
      atMemberStart = code === 125
    }
    else if (code === 10) {
      lastSignificant = 10
      // A newline only begins a member when the previous token ended a
      // statement/member, never after `?`, `:`, `=`, `|`, `&`, `>` (e.g.
      // multiline conditional types `T extends string ?\n  Foo : number`).
      if (lastNonNewline === 123 || lastNonNewline === 59 || lastNonNewline === 44 || lastNonNewline === 40 || lastNonNewline === 125) {
        atMemberStart = true
      }
    }
    else if (!isWhitespaceCode(code)) {
      lastSignificant = code
      lastNonNewline = code
      atMemberStart = code === 59 /* ';' */ || code === 44 /* ',' */
    }
    i++
  }
  return chunkStart === 0 ? text : out + text.slice(chunkStart)
}

/**
 * Link one entrypoint's reachable declarations into a single declaration
 * file. `dtsContents` maps each source file to the declaration text dtsx
 * generated for it.
 */
export function linkBundle(
  entry: string,
  files: string[],
  dtsContents: Map<string, string>,
  options: LinkBundleOptions,
): LinkBundleResult {
  const warnings: string[] = []
  const modules = new Map<string, ModuleInfo>()
  const order = [entry, ...files.filter(file => file !== entry)]
  for (const file of order) {
    const dts = dtsContents.get(file)
    if (dts === undefined) {
      warnings.push(`No declarations were generated for ${relative(options.cwd, file)}; it is left out of the bundle`)
      continue
    }
    modules.set(file, parseModule(file, dts))
  }

  const resolveCache = new Map<string, string | null>()
  const bundleExtensions = ['.ts', '.tsx', '.mts', '.cts', '.d.ts', '.d.mts', '.d.cts']
  const runtimeMappings: Record<string, readonly string[]> = {
    '.js': ['.ts', '.tsx', '.d.ts'],
    '.jsx': ['.tsx', '.ts', '.d.ts'],
    '.mjs': ['.mts', '.d.mts'],
    '.cjs': ['.cts', '.d.cts'],
  }
  const resolveFile = (specifier: string, from: string): string | null => {
    if (!specifier.startsWith('.') && !specifier.startsWith('/')) return null
    const cacheKey = `${from}\0${specifier}`
    const cached = resolveCache.get(cacheKey)
    if (cached !== undefined) return cached
    // Fast in-memory lookup against already-bundled module paths before hitting disk.
    const cleanSpecifier = specifier.includes('?') || specifier.includes('#') ? specifier.replace(/[?#].*$/, '') : specifier
    const candidate = resolve(dirname(from), cleanSpecifier)
    let hit: string | null = null
    if (modules.has(candidate)) {
      hit = candidate
    }
    else {
      const ext = extname(candidate)
      const mapped = runtimeMappings[ext]
      if (mapped) {
        const stem = candidate.slice(0, -ext.length)
        for (const sourceExt of mapped) {
          const target = stem + sourceExt
          if (modules.has(target)) { hit = target; break }
        }
      }
      if (!hit) {
        for (const sourceExt of bundleExtensions) {
          const target = candidate + sourceExt
          if (modules.has(target)) { hit = target; break }
        }
      }
      if (!hit) {
        for (const sourceExt of bundleExtensions) {
          const target = join(candidate, `index${sourceExt}`)
          if (modules.has(target)) { hit = target; break }
        }
      }
    }
    if (!hit) {
      const resolved = resolveRelativeSpecifier(specifier, from).resolved
      hit = resolved && modules.has(resolved) ? resolved : null
    }
    resolveCache.set(cacheKey, hit)
    return hit
  }
  const isRelative = (specifier: string): boolean => specifier.startsWith('.') || specifier.startsWith('/')

  // 1. Bundle names: one per declared name per file, and one per external
  //    import binding. The first file to claim a name keeps it.
  const taken = new Set<string>()
  const allocate = (preferred: string): string => {
    let candidate = preferred
    for (let suffix = 1; taken.has(candidate); suffix++) candidate = `${preferred}_${suffix}`
    taken.add(candidate)
    return candidate
  }
  const bundleNames = new Map<string, Map<string, string>>()
  for (const [file, info] of modules) {
    const names = new Map<string, string>()
    for (const name of info.declared) names.set(name, allocate(name))
    bundleNames.set(file, names)
  }

  // External imports share one binding per (source, imported name).
  const externalNames = new Map<string, string>()
  const externalBinding = (source: string, imported: string, preferred: string): string => {
    const key = `${source}\0${imported}`
    let name = externalNames.get(key)
    if (!name) {
      name = allocate(preferred)
      externalNames.set(key, name)
    }
    return name
  }

  // 2. What each module exports, following re-exports.
  const exportCache = new Map<string, Map<string, Binding>>()
  const externalStars = new Map<string, Set<string>>()
  const inProgress = new Set<string>()
  const augmentationExports = new Map<string, Map<string, Binding>>()
  let discoveringAugmentations = true

  const resolveImport = (info: ModuleInfo, specifier: string, imported: string): Binding | null => {
    const target = resolveFile(specifier, info.file)
    if (target) {
      if (imported === '*') return { kind: 'namespace', file: target }
      const binding = exportsOf(target).get(imported)
      if (!binding && !discoveringAugmentations) warnings.push(`${relative(options.cwd, info.file)}: '${imported}' is not exported by '${specifier}'`)
      return binding ?? null
    }
    if (isRelative(specifier)) {
      warnings.push(`${relative(options.cwd, info.file)}: '${specifier}' is not part of the bundle`)
      return null
    }
    return imported === '*' ? { kind: 'external-namespace', source: specifier } : { kind: 'external', source: specifier, imported }
  }

  const resolveLocal = (info: ModuleInfo, name: string): Binding | null => {
    if (info.declared.has(name)) return { kind: 'local', name: bundleNames.get(info.file)!.get(name)! }
    const imported = info.imports.get(name)
    if (imported) return resolveImport(info, imported.specifier, imported.imported)
    warnings.push(`${relative(options.cwd, info.file)}: cannot resolve exported name '${name}'`)
    return null
  }

  function exportsOf(file: string): Map<string, Binding> {
    const cached = exportCache.get(file)
    if (cached) return cached
    const result = new Map<string, Binding>()
    const info = modules.get(file)
    if (!info || inProgress.has(file)) return result
    inProgress.add(file)
    const stars = new Set<string>()

    for (const [exported, local] of info.localExports) {
      const binding = resolveLocal(info, local)
      if (binding) result.set(exported, binding)
    }
    for (const reExport of info.namedReExports) {
      const binding = resolveImport(info, reExport.specifier, reExport.imported)
      if (binding) result.set(reExport.exported, binding)
    }
    for (const reExport of info.namespaceReExports) {
      const binding = resolveImport(info, reExport.specifier, '*')
      if (binding) result.set(reExport.exported, binding)
    }
    for (const specifier of info.starReExports) {
      const target = resolveFile(specifier, file)
      if (target) {
        for (const [name, binding] of exportsOf(target)) {
          if (name !== 'default' && !result.has(name)) result.set(name, binding)
        }
        for (const source of externalStars.get(target) ?? []) stars.add(source)
      }
      else if (isRelative(specifier)) {
        warnings.push(`${relative(options.cwd, file)}: '${specifier}' is not part of the bundle`)
      }
      else {
        stars.add(specifier)
      }
    }
    for (const [name, binding] of augmentationExports.get(file) ?? []) result.set(name, binding)

    inProgress.delete(file)
    exportCache.set(file, result)
    externalStars.set(file, stars)
    return result
  }

  // Augmentations can introduce exported interfaces/types as well as merge an
  // existing binding. Register those identities before resolving entry exports.
  const parsedAugmentations = new Map<object, ModuleInfo>()
  for (const [file, info] of modules) {
    for (const augmentation of info.augmentations) {
      const target = resolveFile(augmentation.specifier, file)
      if (!target) continue
      const parsed = parseModule(file, augmentation.body, true)
      parsedAugmentations.set(augmentation, parsed)
      const targetExports = exportsOf(target)
      let added = false
      for (const name of parsed.declared) {
        if (targetExports.has(name)) continue
        let additions = augmentationExports.get(target)
        if (!additions) { additions = new Map(); augmentationExports.set(target, additions) }
        if (!additions.has(name)) {
          additions.set(name, { kind: 'local', name: allocate(name) })
          added = true
        }
      }
      if (added) exportCache.clear()
    }
  }
  discoveringAugmentations = false
  exportCache.clear()
  externalStars.clear()

  // 3. Namespaces for `import * as ns` / `export * as ns` of bundled files.
  const namespaceNames = new Map<string, string>()
  const namespaceDeclarations: string[] = []
  const bindingName = (binding: Binding, preferred: string): string => {
    switch (binding.kind) {
      case 'local': return binding.name
      case 'external': return externalBinding(binding.source, binding.imported, binding.imported === 'default' ? preferred : binding.imported)
      case 'external-namespace': return externalBinding(binding.source, '*', preferred)
      case 'namespace': return namespaceFor(binding.file, preferred)
    }
  }
  function namespaceFor(file: string, preferred: string): string {
    const existing = namespaceNames.get(file)
    if (existing) return existing
    const name = allocate(preferred)
    namespaceNames.set(file, name)
    const members: string[] = []
    for (const [exported, binding] of exportsOf(file)) {
      if (exported === 'default') continue
      const local = bindingName(binding, exported)
      members.push(local === exported ? exported : `${local} as ${exported}`)
    }
    if (externalStars.get(file)?.size) {
      warnings.push(`${relative(options.cwd, file)}: 'export * from' an external module cannot be expressed inside namespace '${name}'`)
    }
    namespaceDeclarations.push(`declare namespace ${name} {\n  export { ${members.join(', ')} };\n}`)
    return name
  }

  // 4. Rewrite each file's declarations so every reference uses its bundle name.
  const declarationBlocks: string[] = []
  const verbatim: string[] = []
  const directives = new Set<string>()
  for (const [file, info] of modules) {
    for (const directive of info.directives) directives.add(directive)
    const renames = new Map<string, string>()
    for (const [name, bundleName] of bundleNames.get(file)!) {
      if (name !== bundleName) renames.set(name, bundleName)
    }
    for (const [local, imported] of info.imports) {
      if (info.declared.has(local)) continue
      const binding = resolveImport(info, imported.specifier, imported.imported)
      if (!binding) continue
      const target = bindingName(binding, local)
      if (target !== local) renames.set(local, target)
    }

    const lines: string[] = []
    for (const declaration of info.declarations) {
      if (options.keepComments) lines.push(...declaration.statement.comments)
      let emit = renameIdentifiers(declaration.emit, renames)
      if (!/[;}]$/.test(emit)) emit += ';'
      lines.push(emit)
    }
    for (const statement of info.verbatim) {
      if (options.keepComments) verbatim.push(...statement.comments)
      const block = ambientBlock(statement.text)
      if (block) {
        const scoped = new Map(renames)
        for (const name of parseModule(file, block.body, true).declared) scoped.delete(name)
        verbatim.push(statement.text.slice(0, block.start) + renameIdentifiers(block.body, scoped) + statement.text.slice(block.end))
      }
      else {
        const sideEffect = tokenizeDeclarationSyntax(statement.text)
        const module = sideEffect[1]?.kind === 'quoted' ? decodeStringLiteral(statement.text.slice(sideEffect[1].start, sideEffect[1].end)) : undefined
        if (module === undefined || !resolveFile(module, file)) verbatim.push(renameIdentifiers(statement.text, renames))
      }
    }
    for (const augmentation of info.augmentations) {
      const target = resolveFile(augmentation.specifier, file)
      const members = parsedAugmentations.get(augmentation) ?? parseModule(file, augmentation.body, true)
      const scoped = new Map(renames)
      if (!target) {
        for (const name of members.declared) scoped.delete(name)
        const block = ambientBlock(augmentation.statement.text)!
        if (options.keepComments) verbatim.push(...augmentation.statement.comments)
        verbatim.push(augmentation.statement.text.slice(0, block.start) + renameIdentifiers(block.body, scoped) + augmentation.statement.text.slice(block.end))
        continue
      }
      for (const [name, binding] of exportsOf(target)) scoped.set(name, bindingName(binding, name))
      if (options.keepComments) lines.push(...augmentation.statement.comments)
      for (const member of members.declarations) {
        if (!member.name || !exportsOf(target).has(member.name)) throw new Error(`Cannot link augmentation '${augmentation.specifier}' member '${member.name ?? member.emit}'`)
        if (options.keepComments) lines.push(...member.statement.comments)
        lines.push(renameIdentifiers(member.emit, scoped))
      }
    }
    if (lines.length > 0) declarationBlocks.push(`// From: ${relative(options.cwd, file)}\n${lines.join('\n')}`)
  }

  // 5. The entry's export surface.
  const entryExports = exportsOf(entry)
  const clause: string[] = []
  const externalReExports: string[] = []
  for (const [exported, binding] of entryExports) {
    if (binding.kind === 'external') {
      externalReExports.push(`export { ${binding.imported === exported ? exported : `${binding.imported} as ${exported}`} } from '${binding.source}';`)
      continue
    }
    if (binding.kind === 'external-namespace') {
      externalReExports.push(`export * as ${exported} from '${binding.source}';`)
      continue
    }
    const local = bindingName(binding, exported === 'default' ? '_default' : exported)
    clause.push(local === exported ? exported : `${local} as ${exported}`)
  }
  for (const source of externalStars.get(entry) ?? []) externalReExports.push(`export * from '${source}';`)

  // 6. External imports, grouped per source.
  const importsBySource = new Map<string, { named: string[], defaults: string[], namespaces: string[] }>()
  for (const [key, local] of externalNames) {
    const [source, imported] = key.split('\0')
    const group = importsBySource.get(source) ?? { named: [], defaults: [], namespaces: [] }
    importsBySource.set(source, group)
    if (imported === '*') group.namespaces.push(local)
    else if (imported === 'default') group.defaults.push(local)
    else group.named.push(imported === local ? local : `${imported} as ${local}`)
  }
  const importLines: string[] = []
  for (const [source, group] of [...importsBySource].sort(([a], [b]) => a.localeCompare(b))) {
    for (const local of group.defaults) importLines.push(`import ${local} from '${source}';`)
    for (const local of group.namespaces) importLines.push(`import * as ${local} from '${source}';`)
    if (group.named.length > 0) importLines.push(`import { ${group.named.join(', ')} } from '${source}';`)
  }

  const sections: string[] = []
  if (directives.size > 0) sections.push([...directives].join('\n'))
  sections.push(`/**\n * Bundled TypeScript declarations\n * Generated from ${modules.size} source files\n */`)
  if (importLines.length > 0) sections.push(importLines.join('\n'))
  sections.push(...declarationBlocks)
  if (namespaceDeclarations.length > 0) sections.push(namespaceDeclarations.join('\n'))
  if (verbatim.length > 0) sections.push(verbatim.join('\n'))
  const exportLines: string[] = []
  if (clause.length > 0) exportLines.push(`export { ${clause.join(', ')} };`)
  exportLines.push(...externalReExports)
  if (exportLines.length === 0) exportLines.push('export {};')
  sections.push(exportLines.join('\n'))

  return {
    content: `${sections.join('\n\n')}\n`,
    files: [...modules.keys()],
    exportCount: entryExports.size,
    warnings,
  }
}

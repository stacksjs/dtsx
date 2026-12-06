/**
 * Formatter module for pretty-printing generated declaration files
 * Supports Prettier integration and built-in formatting
 */

// Prettier types (optional dependency)
interface PrettierModule {
  format: (source: string, options?: Record<string, unknown>) => Promise<string>
  resolveConfig: (filePath: string) => Promise<Record<string, unknown> | null>
}

/**
 * Formatter configuration options
 */
export interface FormatterConfig {
  /** Use Prettier if available */
  usePrettier?: boolean
  /** Path to Prettier config file */
  prettierConfigPath?: string
  /** Prettier options override */
  prettierOptions?: PrettierOptions
  /** Built-in formatter options (used when Prettier unavailable) */
  builtIn?: BuiltInFormatterOptions
}

/**
 * Prettier-compatible options
 */
export interface PrettierOptions {
  /** Print width (default: 80) */
  printWidth?: number
  /** Tab width (default: 2) */
  tabWidth?: number
  /** Use tabs instead of spaces */
  useTabs?: boolean
  /** Add semicolons */
  semi?: boolean
  /** Use single quotes */
  singleQuote?: boolean
  /** Trailing commas: 'none' | 'es5' | 'all' */
  trailingComma?: 'none' | 'es5' | 'all'
  /** Bracket spacing in objects */
  bracketSpacing?: boolean
  /** Parser to use */
  parser?: string
}

/**
 * Built-in formatter options (when Prettier is not available)
 */
export interface BuiltInFormatterOptions {
  /** Indentation size */
  indentSize?: number
  /** Use tabs instead of spaces */
  useTabs?: boolean
  /** Maximum line width before wrapping */
  maxLineWidth?: number
  /** Add trailing newline */
  trailingNewline?: boolean
  /** Normalize whitespace */
  normalizeWhitespace?: boolean
  /** Sort imports */
  sortImports?: boolean
  /** Group imports by type */
  groupImports?: boolean
}

/**
 * Result of formatting operation
 */
export interface FormatResult {
  /** Formatted content */
  content: string
  /** Whether Prettier was used */
  usedPrettier: boolean
  /** Any warnings or notes */
  warnings?: string[]
}

// Cache for Prettier availability check
let prettierAvailable: boolean | null = null
let prettierModule: PrettierModule | null = null

/**
 * Check if Prettier is available
 */
async function checkPrettierAvailable(): Promise<boolean> {
  if (prettierAvailable !== null) {
    return prettierAvailable
  }

  try {
    prettierModule = await import('prettier') as PrettierModule
    prettierAvailable = true
    return true
  }
  catch {
    prettierAvailable = false
    return false
  }
}

/**
 * Load Prettier config from file or defaults
 */
async function loadPrettierConfig(
  configPath?: string,
  filePath?: string,
): Promise<PrettierOptions | null> {
  if (!prettierModule)
    return null

  try {
    // Try to resolve config from file path
    if (filePath && prettierModule.resolveConfig) {
      const config = await prettierModule.resolveConfig(filePath)
      if (config)
        return config
    }

    // Try explicit config path
    if (configPath && prettierModule.resolveConfig) {
      const config = await prettierModule.resolveConfig(configPath)
      if (config)
        return config
    }

    return null
  }
  catch {
    return null
  }
}

/**
 * Format content using Prettier
 */
async function formatWithPrettier(
  content: string,
  options: PrettierOptions,
): Promise<string> {
  if (!prettierModule) {
    throw new Error('Prettier is not available')
  }

  const formatOptions = {
    ...options,
    parser: options.parser || 'typescript',
  }

  return prettierModule.format(content, formatOptions)
}

/**
 * Built-in formatter for when Prettier is not available
 */
function formatBuiltIn(content: string, options: BuiltInFormatterOptions = {}): string {
  const {
    indentSize = 2,
    useTabs = false,
    maxLineWidth = 100,
    trailingNewline = true,
    normalizeWhitespace = true,
    sortImports = true,
    groupImports = true,
  } = options

  let result = content
  const indent = useTabs ? '\t' : ' '.repeat(indentSize)

  // Normalize line endings — skip the replace entirely if no \r\n is present.
  if (result.indexOf('\r\n') !== -1) result = result.replace(/\r\n/g, '\n')

  // Normalize whitespace
  if (normalizeWhitespace) {
    // Remove trailing whitespace from lines (gated to avoid full-string scan when clean)
    if (/[ \t]\n/.test(result) || /[ \t]$/.test(result)) result = result.replace(/[ \t]+$/gm, '')

    // Collapse multiple blank lines to maximum of 2 (gated)
    if (result.indexOf('\n\n\n') !== -1) result = result.replace(/\n{3,}/g, '\n\n')

    // Ensure consistent indentation
    result = normalizeIndentation(result, indent)
  }

  // Sort and group imports
  if (sortImports || groupImports) {
    result = formatImports(result, { sort: sortImports, group: groupImports })
  }

  // Handle long lines (basic wrapping for type definitions)
  if (maxLineWidth > 0) {
    result = wrapLongLines(result, maxLineWidth, indent)
  }

  // Ensure trailing newline
  if (trailingNewline && !result.endsWith('\n')) {
    result += '\n'
  }

  return result
}

/**
 * Normalize indentation throughout the content
 */
function normalizeIndentation(content: string, indent: string): string {
  const lines = content.split('\n')
  const result: string[] = []

  for (const line of lines) {
    // Count leading whitespace
    const match = line.match(/^(\s*)(.*)$/)
    if (!match) {
      result.push(line)
      continue
    }

    const [, whitespace, rest] = match

    if (!rest) {
      // Empty line
      result.push('')
      continue
    }

    // Calculate indent level (assuming 2-space base)
    const spaces = whitespace.replace(/\t/g, '  ').length
    const level = Math.floor(spaces / 2)

    result.push(indent.repeat(level) + rest)
  }

  return result.join('\n')
}

/**
 * Format and organize imports
 */
function formatImports(
  content: string,
  options: { sort?: boolean, group?: boolean },
): string {
  const lines = content.split('\n')
  const imports: { line: string, source: string, isType: boolean }[] = []
  const otherLines: string[] = []
  let inImportBlock = false
  let _importBlockEnd = 0

  // Extract imports
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    const importMatch = line.match(/^(import\s+(?:type\s+)?.*from\s+['"])([^'"]+)(['"].*)$/)

    if (importMatch) {
      inImportBlock = true
      _importBlockEnd = i
      // Cheap startsWith check on the trimmed leading portion — previously
      // scanned the full line for "import type".
      const lt = importMatch[1] // "import ... from '"
      imports.push({
        line,
        source: importMatch[2],
        isType: lt.startsWith('import type ') || lt.startsWith('import type\t'),
      })
    }
    else if (inImportBlock && line.trim() === '') {
      // Skip blank lines in import block
      continue
    }
    else {
      if (inImportBlock) {
        inImportBlock = false
      }
      otherLines.push(line)
    }
  }

  if (imports.length === 0) {
    return content
  }

  // Sort imports
  if (options.sort) {
    imports.sort((a, b) => {
      // Type imports come after regular imports
      if (a.isType !== b.isType) {
        return a.isType ? 1 : -1
      }

      // Sort by source
      return compareImportSources(a.source, b.source)
    })
  }

  // Group imports
  let formattedImports: string[]
  if (options.group) {
    // Single-pass categorization — previously made 5 separate filter passes
    // over `imports`, allocating 5 intermediate arrays.
    const nodeImports: typeof imports = []
    const builtinImports: typeof imports = []
    const externalImports: typeof imports = []
    const scopedImports: typeof imports = []
    const relativeImports: typeof imports = []
    for (let i = 0; i < imports.length; i++) {
      const imp = imports[i]
      const src = imp.source
      if (src.charCodeAt(0) === 46 /* . */) relativeImports.push(imp)
      else if (src.startsWith('node:')) nodeImports.push(imp)
      else if (src.charCodeAt(0) === 64 /* @ */) scopedImports.push(imp)
      else if (src.includes('/')) externalImports.push(imp)
      else builtinImports.push(imp)
    }

    formattedImports = [
      ...nodeImports.map(i => i.line),
      ...(nodeImports.length > 0 && builtinImports.length > 0 ? [''] : []),
      ...builtinImports.map(i => i.line),
      ...((nodeImports.length > 0 || builtinImports.length > 0) && externalImports.length > 0 ? [''] : []),
      ...externalImports.map(i => i.line),
      ...(scopedImports.length > 0 && (nodeImports.length > 0 || builtinImports.length > 0 || externalImports.length > 0) ? [''] : []),
      ...scopedImports.map(i => i.line),
      ...(relativeImports.length > 0 ? [''] : []),
      ...relativeImports.map(i => i.line),
    ]
  }
  else {
    formattedImports = imports.map(i => i.line)
  }

  // Reconstruct content
  return [...formattedImports, '', ...otherLines].join('\n')
}

/**
 * Compare import sources for sorting
 */
function compareImportSources(a: string, b: string): number {
  // node: imports first
  const aNode = a.startsWith('node:')
  const bNode = b.startsWith('node:')
  if (aNode !== bNode)
    return aNode ? -1 : 1

  // Then external packages
  const aRelative = a.startsWith('.')
  const bRelative = b.startsWith('.')
  if (aRelative !== bRelative)
    return aRelative ? 1 : -1

  // Alphabetical within groups
  return a.localeCompare(b)
}

/**
 * Wrap long lines (basic implementation for type definitions)
 */
function wrapLongLines(content: string, maxWidth: number, indent: string): string {
  const lines = content.split('\n')
  const result: string[] = []

  for (const line of lines) {
    if (line.length <= maxWidth) {
      result.push(line)
      continue
    }

    // Don't wrap import statements (they're usually fine as-is)
    if (line.trimStart().startsWith('import ')) {
      result.push(line)
      continue
    }

    // Try to wrap at sensible points
    const currentIndent = line.match(/^(\s*)/)?.[1] || ''
    const nextIndent = currentIndent + indent

    /*
     * A module clause is a comma-separated list, not a body of members.
     * `wrapObjectLiteral` terminates every part it emits with `;`, which is
     * right for an interface and invalid for `export { a, b } from './x'` —
     * it produced `export {\n  a;\n  b;\n} from './x'`, which no TypeScript
     * parser accepts. Only the wrapped form was affected, so the break was
     * invisible until an export list grew past the width limit.
     */
    const exportClause = wrapModuleClause(line, currentIndent, nextIndent)
    if (exportClause) {
      result.push(...exportClause)
      continue
    }

    // Try to break at commas in object/interface definitions
    if (line.includes('{') && line.includes('}')) {
      const wrapped = wrapObjectLiteral(line, maxWidth, currentIndent, nextIndent)
      result.push(...wrapped)
      continue
    }

    // Try to break at union types
    if (line.includes(' | ')) {
      const wrapped = wrapUnionType(line, maxWidth, currentIndent, nextIndent)
      result.push(...wrapped)
      continue
    }

    // Fall back to keeping long line
    result.push(line)
  }

  return result.join('\n')
}

/**
 * Matches a whole-line `import`/`export` statement whose bindings are a braced
 * specifier list: `export { a, b } from './x';`, `export type { A } from './x'`,
 * `import { a as b } from './x';`, and the bare `export { a, b };` re-export.
 * An import-attributes clause (`with { type: 'json' }`) is carried along
 * whole — it is an object, not part of the specifier list.
 */
const MODULE_CLAUSE_RE = /^\s*(export|import)(\s+type)?\s*\{([^{}]*)\}\s*(from\s*(?:'[^']*'|"[^"]*")(?:\s*(?:with|assert)\s*\{[^{}]*\})?)?\s*;?\s*$/

/**
 * Wrap a long `import`/`export` specifier list across lines.
 *
 * Returns null when the line is not a module clause, so the caller falls
 * through to the object/union wrappers.
 */
function wrapModuleClause(
  line: string,
  currentIndent: string,
  nextIndent: string,
): string[] | null {
  const match = line.match(MODULE_CLAUSE_RE)
  if (!match)
    return null

  const [, keyword, typeModifier, body, fromClause] = match
  const specifiers = body.split(',').map(s => s.trim()).filter(Boolean)

  // Nothing to gain from wrapping a single specifier, and an empty clause
  // (`export {}`) must keep its braces on one line to stay meaningful.
  if (specifiers.length <= 1)
    return [line]

  const head = `${currentIndent}${keyword}${typeModifier ?? ''} {`
  const tail = fromClause ? `${currentIndent}} ${fromClause};` : `${currentIndent}};`

  return [
    head,
    ...specifiers.map(s => `${nextIndent}${s},`),
    tail,
  ]
}

/**
 * Split a braced member list on top-level separators without breaking nested
 * generics, function parameter lists, tuples, object types, or string literals.
 */
function splitBalancedMembers(content: string, isEnum: boolean): string[] {
  const parts: string[] = []
  let depth = 0
  let start = 0
  for (let i = 0; i < content.length; i++) {
    const ch = content[i]
    if (ch === '\'' || ch === '"' || ch === '`') {
      i++
      while (i < content.length) {
        if (content[i] === '\\') { i += 2; continue }
        if (content[i] === ch) break
        i++
      }
      continue
    }
    if (ch === '(' || ch === '[' || ch === '{' || ch === '<') {
      depth++
      continue
    }
    if (ch === ')' || ch === ']' || ch === '}' || (ch === '>' && content[i - 1] !== '=')) {
      if (depth > 0) depth--
      continue
    }
    if (depth === 0 && (ch === ',' || (!isEnum && ch === ';'))) {
      const part = content.slice(start, i).trim()
      if (part) parts.push(part)
      start = i + 1
    }
  }
  const tail = content.slice(start).trim()
  if (tail) parts.push(tail)
  return parts
}

/**
 * Find the outermost `{ ... }` span on a line, ignoring braces inside strings.
 */
function findOutermostBraceSpan(line: string): { open: number, close: number } | null {
  let open = -1
  let depth = 0
  for (let i = 0; i < line.length; i++) {
    const ch = line[i]
    if (ch === '\'' || ch === '"' || ch === '`') {
      i++
      while (i < line.length) {
        if (line[i] === '\\') { i += 2; continue }
        if (line[i] === ch) break
        i++
      }
      continue
    }
    if (ch === '{') {
      if (open === -1) open = i
      depth++
    }
    else if (ch === '}') {
      if (depth === 0) return null
      depth--
      if (depth === 0 && open !== -1) {
        return { open, close: i }
      }
    }
  }
  return null
}

/**
 * Wrap object literal / interface / enum on multiple lines
 */
function wrapObjectLiteral(
  line: string,
  _maxWidth: number,
  currentIndent: string,
  nextIndent: string,
): string[] {
  const span = findOutermostBraceSpan(line)
  if (!span)
    return [line]

  const prefix = line.slice(0, span.open).trimStart()
  const content = line.slice(span.open + 1, span.close)
  const suffix = line.slice(span.close)

  const isEnum = /\benum\s+/.test(prefix)
  const parts = splitBalancedMembers(content, isEnum)

  if (parts.length <= 1)
    return [line]

  const memberSuffix = isEnum ? ',' : ';'
  const result = [
    `${currentIndent}${prefix}{`,
    ...parts.map(p => `${nextIndent}${p}${memberSuffix}`),
    `${currentIndent}${suffix.trim()}`,
  ]

  return result
}

/**
 * Wrap union types on multiple lines
 */
function wrapUnionType(
  line: string,
  _maxWidth: number,
  currentIndent: string,
  nextIndent: string,
): string[] {
  const match = line.match(/^(\s*)(.*?=\s*)(.+)$/)
  if (!match)
    return [line]

  const [, , prefix, typeContent] = match

  // Split by union operator
  const parts = typeContent.split(/\s*\|\s*/).filter(p => p.trim())

  if (parts.length <= 2)
    return [line]

  const result = [
    `${currentIndent}${prefix}`,
    ...parts.map((p, i) => `${nextIndent}${i > 0 ? '| ' : '  '}${p.trim()}`),
  ]

  return result
}

/**
 * Format declaration file content
 */
export async function formatDts(
  content: string,
  config: FormatterConfig = {},
  filePath?: string,
): Promise<FormatResult> {
  const warnings: string[] = []

  // Check if Prettier should be used
  if (config.usePrettier !== false) {
    const hasPrettier = await checkPrettierAvailable()

    if (hasPrettier) {
      try {
        // Load Prettier config
        const prettierConfig = await loadPrettierConfig(
          config.prettierConfigPath,
          filePath,
        )

        const options: PrettierOptions = {
          ...prettierConfig,
          ...config.prettierOptions,
          parser: 'typescript',
        }

        const formatted = await formatWithPrettier(content, options)

        return {
          content: formatted,
          usedPrettier: true,
        }
      }
      catch (error) {
        warnings.push(`Prettier formatting failed: ${error}. Using built-in formatter.`)
      }
    }
    else if (config.usePrettier === true) {
      warnings.push('Prettier requested but not available. Using built-in formatter.')
    }
  }

  // Use built-in formatter
  const formatted = formatBuiltIn(content, config.builtIn)

  return {
    content: formatted,
    usedPrettier: false,
    warnings: warnings.length > 0 ? warnings : undefined,
  }
}

/**
 * Format multiple files
 */
export async function formatFiles(
  files: Map<string, string>,
  config: FormatterConfig = {},
): Promise<Map<string, FormatResult>> {
  const results = new Map<string, FormatResult>()

  for (const [filePath, content] of files) {
    const result = await formatDts(content, config, filePath)
    results.set(filePath, result)
  }

  return results
}

/**
 * Create a formatter with preset configuration
 */
export function createFormatter(config: FormatterConfig = {}): {
  format: (content: string, filePath?: string) => Promise<FormatResult>
  formatMany: (files: Map<string, string>) => Promise<Map<string, FormatResult>>
} {
  return {
    format: (content: string, filePath?: string) => formatDts(content, config, filePath),
    formatMany: (files: Map<string, string>) => formatFiles(files, config),
  }
}

/**
 * Quick format with sensible defaults
 */
export async function quickFormat(content: string): Promise<string> {
  const result = await formatDts(content, {
    usePrettier: true,
    builtIn: {
      indentSize: 2,
      normalizeWhitespace: true,
      sortImports: true,
      trailingNewline: true,
    },
  })
  return result.content
}

import { scanIsolatedDeclarations } from './extractor/scanner'
import { sourceSyntaxTokens } from './module-references'
import { parseImportDetailed } from './processor/imports'

export interface MonomorphicExportedFunction {
  name: string
  isDefault: boolean
}

/** Verify callable identities from resolved authored sources, never from names alone. */
export function monomorphicImportFunctions(source: string, imports: ReadonlyMap<string, string>): Set<string> {
  const known = new Set<string>()
  for (const declaration of scanIsolatedDeclarations(source, 'imports.ts', false)) {
    if (declaration.kind !== 'import') continue
    const imported = parseImportDetailed(declaration.text)
    const target = imported && imports.get(imported.source)
    if (!imported || imported.isTypeOnly || !target) continue
    const functions = monomorphicExportedFunctions(target)
    for (const binding of imported.namedItems) {
      if (!binding.isTypeOnly && functions.some(item => item.name === binding.originalName)) known.add(binding.name)
    }
    if (imported.defaultName && functions.some(item => item.isDefault)) known.add(imported.defaultName)
  }
  return known
}

/** The identities whose call results can safely be represented by ReturnType. */
export function monomorphicExportedFunctions(source: string): MonomorphicExportedFunction[] {
  if (!source.includes('function') || !source.includes('export')) return []
  const tokens = sourceSyntaxTokens(source)
  const tokenCounts = new Map<string, number>()
  const candidates: Array<{ name: string, isDefault: boolean }> = []
  let depth = 0
  for (let index = 0; index < tokens.length; index++) {
    const token = tokens[index]
    const start = token.start
    const len = token.end - start
    if (len === 1 && token.kind === 'punctuation') {
      const c = source.charCodeAt(start)
      if (c === 123 /* { */ || c === 40 /* ( */ || c === 91 /* [ */) depth++
      else if (c === 125 /* } */ || c === 41 /* ) */ || c === 93 /* ] */) depth--
      continue
    }
    if (depth !== 0 || len !== 8 || token.kind !== 'word' || source.slice(start, token.end) !== 'function') continue
    const next = tokens[index + 1]
    if (next?.kind !== 'word') continue
    const name = source.slice(next.start, next.end)
    tokenCounts.set(name, (tokenCounts.get(name) ?? 0) + 1)

    // Skip generic functions (`function foo<T>(...)`).
    const afterName = tokens[index + 2]
    if (afterName && afterName.kind === 'punctuation' && afterName.end - afterName.start === 1 && source.charCodeAt(afterName.start) === 60 /* < */) {
      continue
    }

    // Walk backward over declaration modifiers (`export`, `default`, `declare`, `async`)
    // to confirm this is a top-level exported function declaration.
    let isExported = false
    let isDefault = false
    let cursor = index - 1
    while (cursor >= 0) {
      const prev = tokens[cursor]
      if (prev.kind !== 'word') break
      const prevLen = prev.end - prev.start
      if (prevLen === 5 && source.slice(prev.start, prev.end) === 'async') {
        cursor--
        continue
      }
      if (prevLen === 7 && source.slice(prev.start, prev.end) === 'declare') {
        cursor--
        continue
      }
      if (prevLen === 7 && source.slice(prev.start, prev.end) === 'default') {
        isDefault = true
        cursor--
        continue
      }
      if (prevLen === 6 && source.slice(prev.start, prev.end) === 'export') {
        const beforeExport = cursor > 0 ? tokens[cursor - 1] : undefined
        const beforeCode = (beforeExport && beforeExport.kind === 'punctuation' && beforeExport.end - beforeExport.start === 1)
          ? source.charCodeAt(beforeExport.start)
          : 0
        if (beforeCode !== 46 /* . */ && beforeCode !== 58 /* : */) {
          isExported = true
        }
        break
      }
      break
    }
    if (isExported) {
      candidates.push({ name, isDefault })
    }
  }
  if (candidates.length === 0) return []
  const result: MonomorphicExportedFunction[] = []
  for (const candidate of candidates) {
    if (tokenCounts.get(candidate.name) === 1) {
      result.push(candidate)
    }
  }
  return result.sort((left, right) => left.name.localeCompare(right.name))
}

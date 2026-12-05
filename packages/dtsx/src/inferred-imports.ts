import { functionCounts } from './call-signatures'
import { scanIsolatedDeclarations } from './extractor/scanner'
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
  if (!source.includes('function')) return []
  const functions = scanIsolatedDeclarations(source, 'dependency.ts', false).filter(item => item.kind === 'function')
  if (functions.length === 0) return []
  const declCounts = new Map<string, number>()
  let hasExportedNonGeneric = false
  for (const fn of functions) {
    declCounts.set(fn.name, (declCounts.get(fn.name) ?? 0) + 1)
    if (fn.isExported && !fn.generics) hasExportedNonGeneric = true
  }
  if (!hasExportedNonGeneric) return []
  const tokenCounts = functionCounts(source)
  const result: MonomorphicExportedFunction[] = []
  for (const item of functions) {
    if (item.isExported && !item.generics && declCounts.get(item.name) === 1 && tokenCounts.get(item.name) === 1) {
      result.push({ name: item.name, isDefault: Boolean(item.isDefault) })
    }
  }
  return result.sort((left, right) => left.name.localeCompare(right.name))
}

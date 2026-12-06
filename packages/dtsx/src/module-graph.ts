/**
 * Module graph utilities for following relative re-exports.
 *
 * Used to:
 *  1. Auto-expand entrypoints so a barrel `export * from './x'` pulls in `./x.ts`.
 *  2. Detect re-exports that point at siblings dtsx isn't going to emit
 *     (the silent breakage in stacksjs/dtsx#3090).
 *  3. Drive `bundle: true` so it can inline reachable declarations.
 *
 * Graph discovery and rewriting share grammatical module literals, including
 * template substitutions and decoded quoted values, without running an emitter.
 */
import type { EffectiveTsconfig } from './tsconfig'
import { existsSync, readdirSync, readFileSync, realpathSync, statSync } from 'node:fs'
import { builtinModules } from 'node:module'
import { basename, dirname, extname, isAbsolute, join, relative, resolve } from 'node:path'
import { readTextFile } from './compat'
import { logger } from './logger'
import { quoteModuleSpecifier, scanModuleReferences } from './module-references'
import { readEffectiveTsconfig } from './tsconfig'

/**
 * A single relative re-export or import reference parsed out of source.
 */
export interface ReExportRef {
  /** Decoded module value, e.g. './router' or '../utils'. */
  specifier: string
  /** Statement shape */
  kind: 'export-star' | 'export-star-as' | 'export-named' | 'import'
  /** True for `export type … from` / `import type … from` */
  isTypeOnly: boolean
}

/**
 * Result of resolving a specifier to disk.
 */
export interface ResolveResult {
  /** Absolute path on disk, or null if external/unresolvable */
  resolved: string | null
  /** True if the specifier was relative (./ or ../) or absolute */
  isRelative: boolean
  /** A configured private alias, subject to emitted-package ownership. */
  isAlias?: boolean
  /** Fragment/query from the resolved mapping target, not the alias name. */
  suffix?: string
}

/**
 * Extensions tried, in order, when resolving an extensionless specifier.
 * `.d.ts` last so source files win over generated declarations.
 */
const TS_EXTENSIONS = ['.ts', '.tsx', '.mts', '.cts', '.vue', '.stx', '.js', '.jsx', '.mjs', '.cjs', '.d.ts', '.d.mts', '.d.cts'] as const

const RUNTIME_SOURCE_EXTENSIONS: Readonly<Record<string, readonly string[]>> = {
  '.js': ['.ts', '.tsx', '.d.ts'],
  '.jsx': ['.tsx', '.ts', '.d.ts'],
  '.mjs': ['.mts', '.d.mts'],
  '.cjs': ['.cts', '.d.cts'],
}

function isFile(path: string): boolean {
  try {
    return statSync(path).isFile()
  }
  catch {
    return false
  }
}

// 1 = regular file, 2 = symlink (needs statSync to resolve target), 0 = directory/other
type DirEntryKind = 0 | 1 | 2
type DirEntriesCache = Map<string, Map<string, DirEntryKind> | null>

function getDirEntries(dir: string, cache: DirEntriesCache): Map<string, DirEntryKind> | null {
  let entries = cache.get(dir)
  if (entries !== undefined) return entries
  try {
    const raw = readdirSync(dir, { withFileTypes: true })
    entries = new Map<string, DirEntryKind>()
    for (let i = 0; i < raw.length; i++) {
      const dirent = raw[i]
      const kind: DirEntryKind = dirent.isFile() ? 1 : dirent.isSymbolicLink() ? 2 : 0
      entries.set(dirent.name, kind)
    }
  }
  catch {
    entries = null
  }
  cache.set(dir, entries)
  return entries
}

function isFileCached(path: string, dirCache?: DirEntriesCache): boolean {
  if (dirCache) {
    const entries = getDirEntries(dirname(path), dirCache)
    if (!entries) return false
    const kind = entries.get(basename(path))
    if (kind === undefined || kind === 0) return false
    if (kind === 1) return true
  }
  return isFile(path)
}

/**
 * Resolve a relative re-export specifier to an absolute path on disk.
 *
 * Resolves local specifiers to normalized absolute native paths. Bare
 * specifiers (e.g. `react`, `@scope/foo`) return `{ resolved: null }`.
 */
export function resolveRelativeSpecifier(specifier: string, fromFile: string, dirCache?: DirEntriesCache): ResolveResult {
  const pathSpecifier = (specifier.includes('?') || specifier.includes('#')) ? specifier.replace(/[?#].*$/, '') : specifier
  const isRel = pathSpecifier.startsWith('./') || pathSpecifier.startsWith('../') || pathSpecifier === '.' || pathSpecifier === '..'
  if (!isRel && !isAbsolute(pathSpecifier)) {
    return { resolved: null, isRelative: false }
  }

  const baseDir = dirname(fromFile)
  const candidate = resolve(baseDir, pathSpecifier)

  // 1. Specifier already includes its extension
  if (isFileCached(candidate, dirCache)) {
    return { resolved: candidate, isRelative: true }
  }

  // NodeNext source commonly imports the runtime extension (`./x.js`) even
  // though the file on disk is TypeScript (`x.ts`). Resolve those pairs before
  // treating the written extension as part of the basename.
  const runtimeExtension = extname(candidate)
  const sourceExtensions = RUNTIME_SOURCE_EXTENSIONS[runtimeExtension]
  if (sourceExtensions) {
    const baseCandidate = candidate.slice(0, -runtimeExtension.length)
    for (const sourceExtension of sourceExtensions) {
      const sourceCandidate = baseCandidate + sourceExtension
      if (isFileCached(sourceCandidate, dirCache)) return { resolved: sourceCandidate, isRelative: true }
    }
  }

  // 2. Try each known TS extension
  for (const ext of TS_EXTENSIONS) {
    const withExt = candidate + ext
    if (isFileCached(withExt, dirCache)) {
      return { resolved: withExt, isRelative: true }
    }
  }

  // 3. Try as a directory with an index file
  const hasDir = dirCache ? getDirEntries(candidate, dirCache) !== null : existsSync(candidate)
  if (hasDir) {
    for (const ext of TS_EXTENSIONS) {
      const indexPath = join(candidate, `index${ext}`)
      if (isFileCached(indexPath, dirCache)) {
        return { resolved: indexPath, isRelative: true }
      }
    }
  }

  return { resolved: null, isRelative: true }
}

export interface ModuleResolutionOptions {
  cwd: string
  root: string
  tsconfigPath?: string
  outputStructure?: 'mirror' | 'flat'
  /** Optional pre-loaded effective tsconfig to avoid reading tsconfig.json twice. */
  effectiveTsconfig?: EffectiveTsconfig | null
}

export interface ModuleResolver {
  (specifier: string, fromFile: string): ResolveResult
  isPackageLocal?: (fromFile: string, target: string) => boolean
  cacheKey?: (files: readonly string[], knownSources?: ReadonlyMap<string, string>, knownRefs?: ReadonlyMap<string, readonly ReExportRef[]>) => string
}

interface PackageBoundary {
  directory: string
  name?: string
  private?: boolean
  dependencies?: Record<string, string>
  devDependencies?: Record<string, string>
  peerDependencies?: Record<string, string>
  optionalDependencies?: Record<string, string>
  exports?: unknown
  imports?: Record<string, unknown>
}

function matchesSpecifier(pattern: string, specifier: string): boolean {
  const star = pattern.indexOf('*')
  return star === -1 ? specifier === pattern : specifier.startsWith(pattern.slice(0, star)) && specifier.endsWith(pattern.slice(star + 1)) && specifier.length >= pattern.length - 1
}

function hasPublicMapping(mapping: Record<string, unknown>, specifier: string): boolean {
  if (Object.hasOwn(mapping, specifier)) return mapping[specifier] !== null
  const pattern = Object.keys(mapping).filter(key => key.includes('*') && matchesSpecifier(key, specifier))
    .sort((a, b) => b.indexOf('*') - a.indexOf('*') || b.length - a.length)[0]
  return pattern !== undefined && mapping[pattern] !== null
}

function isPublicSelfSpecifier(owner: PackageBoundary, specifier: string): boolean {
  if (!owner.name || (specifier !== owner.name && !specifier.startsWith(`${owner.name}/`))) return false
  if (owner.exports === undefined) return true
  const subpath = specifier === owner.name ? '.' : `.${specifier.slice(owner.name.length)}`
  if (typeof owner.exports === 'string' || Array.isArray(owner.exports)) return subpath === '.'
  if (!owner.exports || typeof owner.exports !== 'object') return false
  const exports = owner.exports as Record<string, unknown>
  const keys = Object.keys(exports)
  if (!keys.some(key => key.startsWith('.'))) return subpath === '.'
  return hasPublicMapping(exports, subpath)
}

function containsPath(directory: string, file: string): boolean {
  const path = relative(directory, file)
  return path !== '..' && !path.startsWith(`..${process.platform === 'win32' ? '\\' : '/'}`) && !isAbsolute(path)
}

/** Share local alias ownership between graph traversal and declaration output. */
export async function createModuleResolver(options: ModuleResolutionOptions): Promise<ModuleResolver> {
  const config = options.effectiveTsconfig !== undefined
    ? (options.effectiveTsconfig ?? undefined)
    : await readEffectiveTsconfig(resolve(options.cwd, options.tsconfigPath || 'tsconfig.json'))
  const mappings = Object.entries(config?.paths ?? {})
  const resolutionCache = new Map<string, ResolveResult>()
  const dirCache: DirEntriesCache = new Map()
  if (mappings.length === 0) {
    const resolveModule: ModuleResolver = (specifier, fromFile) => {
      const key = `${fromFile}\0${specifier}`
      const cached = resolutionCache.get(key)
      if (cached !== undefined) return cached
      const result = resolveRelativeSpecifier(specifier, fromFile, dirCache)
      resolutionCache.set(key, result)
      return result
    }
    // Final declaration output depends on resolved targets even without aliases.
    // In particular, an unchanged importer may resolve to a different file kind.
    resolveModule.cacheKey = (files, knownSources, knownRefs) => JSON.stringify(files.map(file => ({
      file,
      references: (knownRefs?.get(file) ?? scanReExportSpecifiers(knownSources?.get(file) ?? readFileSync(file, 'utf8'), { includeImports: true }))
        .map(reference => ({ specifier: reference.specifier, resolution: resolveModule(reference.specifier, file) })),
    })))
    return resolveModule
  }
  const base = config?.baseUrl ?? config?.pathsBasePath ?? options.cwd
  const configuredRoot = resolve(options.cwd, options.root)
  const packages = new Map<string, PackageBoundary | undefined>()
  const builtins = new Set([...builtinModules, 'bun'])

  const packageAt = (file: string): PackageBoundary | undefined => {
    let directory = dirname(file)
    const visited: string[] = []
    while (true) {
      if (packages.has(directory)) {
        const found = packages.get(directory)
        for (const path of visited) packages.set(path, found)
        return found
      }
      visited.push(directory)
      const manifest = join(directory, 'package.json')
      if (existsSync(manifest)) {
        const data = JSON.parse(readFileSync(manifest, 'utf8')) as Omit<PackageBoundary, 'directory'>
        const found = { ...data, directory: realpathSync(directory) }
        for (const path of visited) packages.set(path, found)
        return found
      }
      const parent = dirname(directory)
      if (parent === directory) return undefined
      directory = parent
    }
  }

  const resolveUncached = (specifier: string, fromFile: string): ResolveResult => {
    if (specifier.startsWith('.') || isAbsolute(specifier)) return resolveRelativeSpecifier(specifier, fromFile, dirCache)
    if (specifier.startsWith('node:') || specifier.startsWith('bun:') || builtins.has(specifier))
      return { resolved: null, isRelative: false }

    const owner = packageAt(fromFile)
    const name = specifier.startsWith('@') ? /^@[^/]+\/[^/]+/.exec(specifier)?.[0] : specifier.split('/')[0]
    if (owner && (isPublicSelfSpecifier(owner, specifier)
      || hasPublicMapping(owner.imports ?? {}, specifier)
      || (name && [owner.dependencies, owner.devDependencies, owner.peerDependencies, owner.optionalDependencies].some(dependencies => Object.hasOwn(dependencies ?? {}, name)))))
    return { resolved: null, isRelative: false }

    // Exact mapping wins, otherwise TypeScript chooses the longest matching
    // prefix. Array targets are attempted in their declared order.
    const matched = mappings.filter(([pattern]) => matchesSpecifier(pattern, specifier)).sort(([a], [b]) => {
      if (!a.includes('*')) return -1
      if (!b.includes('*')) return 1
      return b.indexOf('*') - a.indexOf('*')
    })[0]
    if (!matched) return { resolved: null, isRelative: false }
    const [pattern, targets] = matched
    const star = pattern.indexOf('*')
    const wildcard = star === -1 ? '' : specifier.slice(star, specifier.length - (pattern.length - star - 1))
    for (const target of targets) {
      const candidate = resolve(base, target.replace('*', wildcard))
      const targetOwner = packageAt(candidate)
      // Public workspace package imports retain their published identity even
      // when a monorepo tsconfig points them at a sibling's source checkout.
      if (targetOwner && isPublicSelfSpecifier(targetOwner, specifier) && !targetOwner.private && targetOwner.directory !== owner?.directory)
        return { resolved: null, isRelative: false }
      const found = resolveRelativeSpecifier(candidate, fromFile, dirCache)
      if (!found.resolved) continue
      const actual = realpathSync(found.resolved)
      const withinOutputRoot = options.outputStructure === 'flat' || (existsSync(configuredRoot) && containsPath(realpathSync(configuredRoot), actual))
      if (!owner || !containsPath(owner.directory, actual) || !withinOutputRoot
        || packageAt(actual)?.directory !== owner.directory || /\.d\.(?:ts|mts|cts)$/.test(actual))
      throw new Error(`Local alias ${JSON.stringify(specifier)} from ${fromFile} resolves outside its emitted package source: ${actual}`)
      logger.debug(`Resolved local declaration alias ${specifier} from ${fromFile} to ${actual}`)
      // Keep the caller's lexical root identity for output mapping (macOS
      // /var and /private/var can name the same package). Real paths above
      // establish ownership without moving emitted files outside that root.
      const outputSource = options.outputStructure === 'flat'
        ? found.resolved
        : resolve(configuredRoot, relative(realpathSync(configuredRoot), actual))
      return { resolved: outputSource, isRelative: true, isAlias: true, suffix: candidate.match(/[?#].*$/)?.[0] ?? '' }
    }
    throw new Error(`Cannot resolve local alias ${JSON.stringify(specifier)} from ${fromFile} using ${options.tsconfigPath || 'tsconfig.json'} (${JSON.stringify(pattern)})`)
  }
  const resolveModule: ModuleResolver = (specifier, fromFile) => {
    const key = `${fromFile}\0${specifier}`
    const cached = resolutionCache.get(key)
    if (cached !== undefined) return cached
    const result = resolveUncached(specifier, fromFile)
    resolutionCache.set(key, result)
    return result
  }
  resolveModule.isPackageLocal = (fromFile, target) => {
    const owner = packageAt(fromFile)
    return !!owner && packageAt(target)?.directory === owner.directory && containsPath(owner.directory, realpathSync(target))
  }
  resolveModule.cacheKey = (files, knownSources, knownRefs) => {
    const edges = files.map(file => ({
      file,
      references: (knownRefs?.get(file) ?? scanReExportSpecifiers(knownSources?.get(file) ?? readFileSync(file, 'utf8'), { includeImports: true }))
        .map(reference => ({ specifier: reference.specifier, resolution: resolveModule(reference.specifier, file) })),
    }))
    const boundaries = [...new Set(packages.values())].filter((owner): owner is PackageBoundary => owner !== undefined)
      .sort((a, b) => a.directory.localeCompare(b.directory))
    return JSON.stringify({ root: configuredRoot, compilerOptions: config, packages: boundaries, edges })
  }
  return resolveModule
}

/**
 * Scan grammatical module references. Re-exports are returned first, followed
 * by static imports and import types, preserving each group's source order.
 */
export function scanReExportSpecifiers(
  source: string,
  options: { includeImports?: boolean } = {},
): ReExportRef[] {
  const references = scanModuleReferences(source)
  if (references.length === 0) return []
  if (!options.includeImports) {
    const exportsOnly: ReExportRef[] = []
    for (let i = 0; i < references.length; i++) {
      const ref = references[i]
      if (ref.category === 'export') exportsOnly.push({ specifier: ref.specifier, kind: ref.kind, isTypeOnly: ref.isTypeOnly })
    }
    return exportsOnly
  }
  const exportsList: ReExportRef[] = []
  let staticImports: ReExportRef[] | undefined
  let importTypes: ReExportRef[] | undefined
  let augmentations: ReExportRef[] | undefined
  for (let i = 0; i < references.length; i++) {
    const ref = references[i]
    const item: ReExportRef = { specifier: ref.specifier, kind: ref.kind, isTypeOnly: ref.isTypeOnly }
    if (ref.category === 'export') exportsList.push(item)
    else if (ref.category === 'static-import') (staticImports ??= []).push(item)
    else if (ref.category === 'import-type') (importTypes ??= []).push(item)
    else if (ref.category === 'augmentation') (augmentations ??= []).push(item)
  }
  if (!staticImports && !importTypes && !augmentations) return exportsList
  const out = exportsList
  if (staticImports) for (let i = 0; i < staticImports.length; i++) out.push(staticImports[i])
  if (importTypes) for (let i = 0; i < importTypes.length; i++) out.push(importTypes[i])
  if (augmentations) for (let i = 0; i < augmentations.length; i++) out.push(augmentations[i])
  return out
}

/** Rewrite only module literals, preserving raw spelling when their value is unchanged. */
export function rewriteModuleSpecifiers(source: string, rewrite: (specifier: string) => string): string {
  const changes: Array<{ start: number, end: number, value: string }> = []
  for (const reference of scanModuleReferences(source)) {
    const value = rewrite(reference.specifier)
    if (value !== reference.specifier) changes.push({
      start: reference.start,
      end: reference.end,
      value: quoteModuleSpecifier(value, source[reference.start]),
    })
  }
  let result = source
  for (const change of changes.reverse()) result = result.slice(0, change.start) + change.value + result.slice(change.end)
  return result
}

/**
 * An unresolved relative re-export discovered during traversal.
 */
export interface UnresolvedReExport {
  /** Absolute path of the file containing the re-export */
  from: string
  /** Specifier as written, e.g. './router' */
  specifier: string
  /** True for `export type … from` */
  isTypeOnly: boolean
}

/**
 * Result of walking the re-export graph from a set of entrypoints.
 */
export interface ReachabilityResult {
  /** Entry files plus every file reached through relative re-exports */
  reachable: Set<string>
  /** Per-file list of every relative re-export found in that file */
  reExports: Map<string, ReExportRef[]>
  /** Re-exports whose specifier could not be resolved on disk */
  unresolved: UnresolvedReExport[]
  /** Source snapshots already read while discovering this graph. */
  sources: ReadonlyMap<string, string>
}

/**
 * BFS the re-export graph starting from `entrypoints`.
 *
 * Each entrypoint and every file reached via `export … from './x'`
 * (recursively, with normalized path identities and cycle protection) ends up in `reachable`. Files
 * whose source can't be read are skipped silently — the caller is the
 * one with the right context to decide whether that's an error.
 */
export async function collectReachableViaReExports(
  entrypoints: string[],
  options: { includeImports?: boolean, resolveSpecifier?: ModuleResolver, knownSources?: ReadonlyMap<string, string> } = {},
): Promise<ReachabilityResult> {
  const reachable = new Set<string>()
  const reExports = new Map<string, ReExportRef[]>()
  const unresolved: UnresolvedReExport[] = []
  const sources = new Map<string, string>()
  const known = options.knownSources
  const resolver = options.resolveSpecifier ?? resolveRelativeSpecifier

  let wave: string[] = []
  for (const entrypoint of entrypoints) {
    const ep = resolve(entrypoint)
    if (!reachable.has(ep)) {
      reachable.add(ep)
      wave.push(ep)
    }
  }

  while (wave.length > 0) {
    const readWave = await Promise.all(wave.map(async (file) => {
      const cached = known?.get(file)
      if (cached !== undefined) return { file, source: cached }
      try {
        return { file, source: await readTextFile(file) }
      }
      catch {
        return { file, source: null }
      }
    }))

    const nextWave: string[] = []
    for (const { file, source } of readWave) {
      if (source === null) continue
      sources.set(file, source)
      const refs = scanReExportSpecifiers(source, options)
      reExports.set(file, refs)

      for (const ref of refs) {
        const r = resolver(ref.specifier, file)
        if (!r.isRelative) continue
        if (r.resolved) {
          if (!reachable.has(r.resolved)) {
            reachable.add(r.resolved)
            nextWave.push(r.resolved)
          }
        }
        else {
          unresolved.push({ from: file, specifier: ref.specifier, isTypeOnly: ref.isTypeOnly })
        }
      }
    }
    wave = nextWave
  }

  return { reachable, reExports, unresolved, sources }
}

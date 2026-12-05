/**
 * The native declaration engine, loaded in-process through Bun FFI.
 *
 * `@dtsx/dtsx` ships the native library for each platform under
 * `native/<platform>/`. When it loads, declaration emission runs natively;
 * otherwise (unsupported platform, non-Bun runtime) callers use the
 * TypeScript engine. Any native failure also returns `null`, so the
 * TypeScript engine decides how unusual input is reported.
 *
 * The TypeScript engine stays selectable on purpose, as the reference the
 * native engine is compared with: the `engine` option, the CLI's `--engine`
 * flag, or `DTSX_ENGINE=typescript`.
 */
import process from 'node:process'
import { existsSync } from 'node:fs'
import { arch, platform } from 'node:os'
import { fileURLToPath } from 'node:url'

interface NativeLibrary {
  checked: (source: Uint8Array, length: number, keepComments: boolean, isolated: boolean, outLength: BigUint64Array, outStatus: Uint32Array) => unknown
  checkedV2: ((source: Uint8Array, length: number, keepComments: boolean, isolated: boolean, jsxSyntax: number, outLength: BigUint64Array, outStatus: Uint32Array) => unknown) | null
  intoV2: ((sourcePtr: number, length: number, keepComments: boolean, isolated: boolean, jsxSyntax: number, outBufPtr: number, outBufCap: number, outLenPtr: number, outStatusPtr: number) => unknown) | null
  ptrOf: (buf: Uint8Array | BigUint64Array | Uint32Array) => number
  contextual: (source: Uint8Array, length: number, keepComments: boolean, isolated: boolean, context: Uint8Array, contextLength: number, outLength: BigUint64Array, outStatus: Uint32Array) => unknown
  read: (result: unknown, length: number) => string
  decode: (buf: Uint8Array) => string
}

/** Options for one native emission. */
export interface NativeEmitOptions {
  keepComments: boolean
  isolatedDeclarations: boolean
  /** Source path selects TypeScript/TSX syntax and identifies contextual emission. */
  sourceFile?: string
  /** Authored dependency snapshots for monomorphic call inference, by import specifier. */
  inferenceSources?: ReadonlyMap<string, string>
  /** Original imports the project's augmentation graph requires. */
  augmentationImports?: ReadonlySet<string>
  /** Engine requested for this emission; `typescript` makes it return `null`. */
  engine?: DeclarationEngine
}

/**
 * The engine that emits declarations. `native` is the default and falls back
 * to the TypeScript engine when the native library cannot load; `typescript`
 * always runs the original pure-TypeScript engine.
 */
export type DeclarationEngine = 'native' | 'typescript'

/** Read an engine name from a flag, config value or environment variable. */
export function parseDeclarationEngine(value: unknown, source: string = 'engine'): DeclarationEngine | undefined {
  if (value === undefined || value === null || value === '') return undefined
  if (value === 'native' || value === 'typescript') return value
  throw new Error(`Invalid ${source} ${JSON.stringify(value)}: expected "native" or "typescript"`)
}

let processEngine: DeclarationEngine | undefined

/**
 * Set the engine for every later emission in this process that does not name
 * one itself (the CLI's `--engine` flag). `undefined` restores the default.
 */
export function setDeclarationEngine(engine: DeclarationEngine | undefined): void {
  processEngine = parseDeclarationEngine(engine)
}

/**
 * The engine an emission will ask for: the one requested for that call, else
 * the process-wide one, else `DTSX_ENGINE`, else `native`.
 */
export function resolveDeclarationEngine(requested?: DeclarationEngine): DeclarationEngine {
  return parseDeclarationEngine(requested) ?? processEngine ?? parseDeclarationEngine(process.env.DTSX_ENGINE, 'DTSX_ENGINE') ?? 'native'
}

let loaded: NativeLibrary | null | undefined

function platformSlug(): string {
  const os = platform() === 'win32' ? 'windows' : platform()
  return `${os}-${arch()}`
}

function candidatePaths(fileName: string): string[] {
  const paths: string[] = []
  const explicit = process.env.DTSX_NATIVE_LIBRARY
  if (explicit) paths.push(explicit)
  for (const relative of [
    // Published package: <package>/native/<platform>/ beside dist/, reached
    // from a dist/ chunk or from dist/bin/.
    `../native/${platformSlug()}/${fileName}`,
    `../../native/${platformSlug()}/${fileName}`,
    // Monorepo development: the sibling native package's build output.
    `../../zig-dtsx/zig-out/lib/${fileName}`,
    `../../zig-dtsx/zig-out/bin/${fileName}`,
  ]) {
    try {
      paths.push(fileURLToPath(new URL(relative, import.meta.url)))
    }
    catch { /* not a file URL */ }
  }
  return paths
}

function load(): NativeLibrary | null {
  if (typeof globalThis.Bun === 'undefined') return null
  let ffi: typeof import('bun:ffi')
  try {
    ffi = import.meta.require('bun:ffi')
  }
  catch {
    return null
  }
  const { dlopen, FFIType, ptr, suffix, toArrayBuffer } = ffi
  const fileName = suffix === 'dll' ? `zig-dtsx.${suffix}` : `libzig-dtsx.${suffix}`
  for (const path of candidatePaths(fileName)) {
    if (!existsSync(path)) continue
    try {
      const library = dlopen(path, {
        process_source_checked_v1: { args: [FFIType.ptr, FFIType.u64, FFIType.bool, FFIType.bool, FFIType.ptr, FFIType.ptr], returns: FFIType.ptr },
        process_source_with_context_v1: { args: [FFIType.ptr, FFIType.u64, FFIType.bool, FFIType.bool, FFIType.ptr, FFIType.u64, FFIType.ptr, FFIType.ptr], returns: FFIType.ptr },
        free_result: { args: [FFIType.ptr, FFIType.u64], returns: FFIType.void },
      })
      const { symbols } = library
      let checkedV2: NativeLibrary['checkedV2'] = null
      try {
        const v2 = dlopen(path, {
          process_source_checked_v2: { args: [FFIType.ptr, FFIType.u64, FFIType.bool, FFIType.bool, FFIType.i8, FFIType.ptr, FFIType.ptr], returns: FFIType.ptr },
        })
        const v2Fn = v2.symbols.process_source_checked_v2
        checkedV2 = (source, length, keepComments, isolated, jsxSyntax, outLength, outStatus) =>
          v2Fn(ptr(source), length, keepComments, isolated, jsxSyntax, ptr(outLength), ptr(outStatus))
      }
      catch {
        // Older native library without v2; fall back to v1/contextual ABI.
      }
      let intoV2: NativeLibrary['intoV2'] = null
      try {
        const into = dlopen(path, {
          process_source_into_v2: { args: [FFIType.ptr, FFIType.u64, FFIType.bool, FFIType.bool, FFIType.i8, FFIType.ptr, FFIType.u64, FFIType.ptr, FFIType.ptr], returns: FFIType.ptr },
        })
        intoV2 = into.symbols.process_source_into_v2 as unknown as NativeLibrary['intoV2']
      }
      catch {
        // Older native library without intoV2; fall back to checkedV2/v1 ABI.
      }
      const decoder = new TextDecoder()
      return {
        checked: (source, length, keepComments, isolated, outLength, outStatus) =>
          symbols.process_source_checked_v1(ptr(source), length, keepComments, isolated, ptr(outLength), ptr(outStatus)),
        checkedV2,
        intoV2,
        ptrOf: buf => ptr(buf) as unknown as number,
        contextual: (source, length, keepComments, isolated, context, contextLength, outLength, outStatus) =>
          symbols.process_source_with_context_v1(ptr(source), length, keepComments, isolated, ptr(context), contextLength, ptr(outLength), ptr(outStatus)),
        read: (result, length) => {
          if (!result) return ''
          const text = length ? decoder.decode(toArrayBuffer(result as any, 0, length)) : ''
          symbols.free_result(result as any, length)
          return text
        },
        decode: buf => decoder.decode(buf),
      }
    }
    catch {
      continue
    }
  }
  return null
}

function library(): NativeLibrary | null {
  if (loaded === undefined) loaded = load()
  return loaded
}

/**
 * Whether an emission asking for `engine` (default: the resolved engine) runs
 * natively: the native engine is selected and its library loads here.
 */
export function nativeEngineAvailable(engine?: DeclarationEngine): boolean {
  return resolveDeclarationEngine(engine) === 'native' && library() !== null
}

const encoder = new TextEncoder()
let input = new Uint8Array(64 * 1024)
let outputBuf = new Uint8Array(256 * 1024)
const outLength = new BigUint64Array(1)
const outStatus = new Uint32Array(1)
let inputPtr = 0
let outputPtr = 0
let outLengthPtr = 0
let outStatusPtr = 0

/**
 * Emit declarations natively. Returns `null` when the engine is unavailable or
 * the native emitter rejects the input, so the caller can use the TypeScript
 * engine instead.
 */
export function emitWithNativeEngine(source: string, options: NativeEmitOptions): string | null {
  if (options.engine === 'typescript' || (options.engine !== 'native' && resolveDeclarationEngine(options.engine) === 'typescript')) return null
  const native = library()
  if (!native) return null
  if (source.length * 3 > input.length) {
    input = new Uint8Array(source.length * 3)
    inputPtr = 0
  }
  const { written } = encoder.encodeInto(source, input)
  const hasRichContext = (options.inferenceSources?.size ?? 0) > 0 || (options.augmentationImports?.size ?? 0) > 0
  if (!hasRichContext && native.intoV2) {
    if (inputPtr === 0) inputPtr = native.ptrOf(input)
    if (outputPtr === 0) outputPtr = native.ptrOf(outputBuf)
    if (outLengthPtr === 0) outLengthPtr = native.ptrOf(outLength)
    if (outStatusPtr === 0) outStatusPtr = native.ptrOf(outStatus)
    const jsxSyntax = options.sourceFile === undefined
      ? -1
      : (options.sourceFile.endsWith('.tsx') || options.sourceFile.endsWith('.jsx') ? 1 : 0)
    const overflow = native.intoV2(
      inputPtr, written, options.keepComments, options.isolatedDeclarations, jsxSyntax,
      outputPtr, outputBuf.length, outLengthPtr, outStatusPtr,
    )
    const length = Number(outLength[0])
    if (outStatus[0] !== 0) {
      if (overflow) native.read(overflow, length)
      return null
    }
    if (overflow) {
      const text = native.read(overflow, length)
      if (length > outputBuf.length) {
        outputBuf = new Uint8Array(length * 2)
        outputPtr = 0
      }
      return text
    }
    return length ? native.decode(outputBuf.subarray(0, length)) : ''
  }
  let result: unknown
  if (hasRichContext || (options.sourceFile !== undefined && !native.checkedV2)) {
    const sourceFile = options.sourceFile ?? 'source.ts'
    const context = encoder.encode(JSON.stringify({
      version: 1,
      moduleSpecifierMode: 'preserve',
      sourceFile,
      outputFile: sourceFile.replace(/\.(?:[cm]?[jt]sx?|vue|stx)$/, '.d.ts'),
      sourceHash: new Bun.CryptoHasher('sha256').update(input.subarray(0, written)).digest('hex'),
      rewrites: [],
      augmentationImports: [...(options.augmentationImports ?? [])],
      inferenceSources: [...(options.inferenceSources ?? [])].map(([specifier, text]) => ({ specifier, source: text })),
    }))
    result = native.contextual(input, written, options.keepComments, options.isolatedDeclarations, context, context.length, outLength, outStatus)
  }
  else if (native.checkedV2) {
    const jsxSyntax = options.sourceFile === undefined
      ? -1
      : (options.sourceFile.endsWith('.tsx') || options.sourceFile.endsWith('.jsx') ? 1 : 0)
    result = native.checkedV2(input, written, options.keepComments, options.isolatedDeclarations, jsxSyntax, outLength, outStatus)
  }
  else {
    result = native.checked(input, written, options.keepComments, options.isolatedDeclarations, outLength, outStatus)
  }
  const length = Number(outLength[0])
  if (outStatus[0] !== 0) {
    native.read(result, length)
    return null
  }
  return native.read(result, length)
}

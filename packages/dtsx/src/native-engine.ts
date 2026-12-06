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
  batchV2: ((inputPtrs: number, inputLens: number, count: number, keepComments: boolean, isolated: boolean, jsxModes: number, outPtrs: number, outLens: number, threadCount: number, outStatuses: number) => void) | null
  freeBatch: ((outPtrs: number, outLens: number, count: number) => void) | null
  ptrOf: (buf: Uint8Array | Int8Array | BigUint64Array | Uint32Array) => number
  contextual: (source: Uint8Array, length: number, keepComments: boolean, isolated: boolean, context: Uint8Array, contextLength: number, outLength: BigUint64Array, outStatus: Uint32Array) => unknown
  read: (result: unknown, length: number) => string
  decode: (buf: Uint8Array) => string
  decodePointer: (pointer: number, length: number) => string
}

/** One item in a parallel native emission batch. */
export interface NativeBatchItem {
  source: string
  sourceFile?: string
}

/** Shared options for a parallel native emission batch. */
export interface NativeBatchOptions {
  keepComments: boolean
  isolatedDeclarations: boolean
  engine?: DeclarationEngine
  threadCount?: number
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
let envEngineLoaded = false
let envEngine: DeclarationEngine | undefined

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
  if (requested === 'native' || requested === 'typescript') return requested
  if (requested !== undefined) return parseDeclarationEngine(requested) ?? 'native'
  if (processEngine !== undefined) return processEngine
  if (!envEngineLoaded) {
    envEngine = parseDeclarationEngine(process.env.DTSX_ENGINE, 'DTSX_ENGINE')
    envEngineLoaded = true
  }
  return envEngine ?? 'native'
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
      let batchV2: NativeLibrary['batchV2'] = null
      let freeBatch: NativeLibrary['freeBatch'] = null
      try {
        const batch = dlopen(path, {
          process_batch_checked_v2: {
            args: [FFIType.ptr, FFIType.ptr, FFIType.u32, FFIType.bool, FFIType.bool, FFIType.ptr, FFIType.ptr, FFIType.ptr, FFIType.u32, FFIType.ptr],
            returns: FFIType.void,
          },
          free_batch_results: {
            args: [FFIType.ptr, FFIType.ptr, FFIType.u32],
            returns: FFIType.void,
          },
        })
        batchV2 = batch.symbols.process_batch_checked_v2 as unknown as NativeLibrary['batchV2']
        freeBatch = batch.symbols.free_batch_results as unknown as NativeLibrary['freeBatch']
      }
      catch {
        // Older native library without batchV2; callers fall back to per-file emission.
      }
      const decoder = new TextDecoder()
      return {
        checked: (source, length, keepComments, isolated, outLength, outStatus) =>
          symbols.process_source_checked_v1(ptr(source), length, keepComments, isolated, ptr(outLength), ptr(outStatus)),
        checkedV2,
        intoV2,
        batchV2,
        freeBatch,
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
        decodePointer: (pointer, length) => (length ? decoder.decode(toArrayBuffer(pointer as any, 0, length)) : ''),
      }
    }
    catch {
      continue
    }
  }
  return null
}

function library(): NativeLibrary | null {
  if (loaded === undefined) {
    loaded = load()
    if (loaded) {
      inputPtr = loaded.ptrOf(input)
      outputPtr = loaded.ptrOf(outputBuf)
      outLengthPtr = loaded.ptrOf(outLength)
      outStatusPtr = loaded.ptrOf(outStatus)
    }
  }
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
let input = Buffer.allocUnsafe(1024 * 1024)
let outputBuf = Buffer.allocUnsafe(256 * 1024)
const outLength = new BigUint64Array(1)
const outStatus = new Uint32Array(1)
let inputPtr = 0
let outputPtr = 0
let outLengthPtr = 0
let outStatusPtr = 0
const hasUtf8Slice = typeof (outputBuf as any).utf8Slice === 'function'
const hasUtf8Write = typeof (input as any).utf8Write === 'function'

function decodeOutputBuf(buf: Buffer, length: number): string {
  return hasUtf8Slice ? (buf as any).utf8Slice(0, length) : buf.toString('utf8', 0, length)
}

/**
 * Positional fast path for source-only native emission (no inference/augmentation
 * context and no options-object allocation per call).
 */
export function emitNativeSourceFast(
  source: string,
  keepComments: boolean,
  isolatedDeclarations: boolean,
  sourceFile?: string,
  engine?: DeclarationEngine,
): string | null {
  if (engine === 'typescript' || (engine !== 'native' && resolveDeclarationEngine(engine) === 'typescript')) return null
  const native = library()
  if (!native) return null
  if (source.length === 0) return ''
  const maxBytes = source.length * 3
  if (maxBytes > input.length) {
    input = Buffer.allocUnsafe(maxBytes)
    inputPtr = native.ptrOf(input)
  }
  const written = hasUtf8Write ? (input as any).utf8Write(source, 0) : encoder.encodeInto(source, input).written
  if (native.intoV2) {
    const jsxSyntax = sourceFile === undefined
      ? -1
      : (sourceFile.endsWith('.tsx') || sourceFile.endsWith('.jsx') ? 1 : 0)
    const overflow = native.intoV2(
      inputPtr, written, keepComments, isolatedDeclarations, jsxSyntax,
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
        outputBuf = Buffer.allocUnsafe(length * 2)
        outputPtr = native.ptrOf(outputBuf)
      }
      return text
    }
    return length ? decodeOutputBuf(outputBuf, length) : ''
  }
  return emitWithNativeEngine(source, { keepComments, isolatedDeclarations, sourceFile, engine })
}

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
    input = Buffer.allocUnsafe(source.length * 3)
    inputPtr = native.ptrOf(input)
  }
  const written = hasUtf8Write ? (input as any).utf8Write(source, 0) : encoder.encodeInto(source, input).written
  const hasRichContext = (options.inferenceSources?.size ?? 0) > 0 || (options.augmentationImports?.size ?? 0) > 0
  if (!hasRichContext && native.intoV2) {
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
        outputBuf = Buffer.allocUnsafe(length * 2)
        outputPtr = native.ptrOf(outputBuf)
      }
      return text
    }
    return length ? decodeOutputBuf(outputBuf, length) : ''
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

/**
 * Emit a batch of independent source files across native Zig worker threads in
 * a single FFI call. Returns `null` if native batching is unavailable; within a
 * returned array, individual entries are `null` when that file failed natively
 * and should fall back to the TypeScript engine.
 */
export function emitBatchWithNativeEngine(
  items: readonly NativeBatchItem[],
  options: NativeBatchOptions,
): Array<string | null> | null {
  if (items.length === 0) return []
  if (options.engine === 'typescript' || (options.engine !== 'native' && resolveDeclarationEngine(options.engine) === 'typescript')) return null
  const native = library()
  if (!native || !native.batchV2 || !native.freeBatch) return null

  const count = items.length
  let totalMaxBytes = 1
  for (let i = 0; i < count; i++) {
    const src = items[i].source
    if (src.length > 0) totalMaxBytes += src.length * 3
  }
  if (totalMaxBytes > input.length) {
    input = Buffer.allocUnsafe(totalMaxBytes)
    inputPtr = native.ptrOf(input)
  }

  const basePtr = BigInt(inputPtr)
  const inputPtrs = new BigUint64Array(count)
  const inputLens = new BigUint64Array(count)
  const jsxModes = new Int8Array(count)
  let offset = 0
  for (let i = 0; i < count; i++) {
    const item = items[i]
    inputPtrs[i] = basePtr + BigInt(offset)
    jsxModes[i] = item.sourceFile === undefined
      ? -1
      : (item.sourceFile.endsWith('.tsx') || item.sourceFile.endsWith('.jsx') ? 1 : 0)
    if (item.source.length === 0) {
      inputLens[i] = 0n
    }
    else {
      const written = hasUtf8Write ? (input as any).utf8Write(item.source, offset) : encoder.encodeInto(item.source, input.subarray(offset)).written
      inputLens[i] = BigInt(written)
      offset += written
    }
  }

  const outPtrs = new BigUint64Array(count)
  const outLens = new BigUint64Array(count)
  const outStatuses = new Uint32Array(count)
  const outPtrsPtr = native.ptrOf(outPtrs)
  const outLensPtr = native.ptrOf(outLens)

  native.batchV2(
    native.ptrOf(inputPtrs),
    native.ptrOf(inputLens),
    count,
    options.keepComments,
    options.isolatedDeclarations,
    native.ptrOf(jsxModes),
    outPtrsPtr,
    outLensPtr,
    options.threadCount ?? 0,
    native.ptrOf(outStatuses),
  )

  try {
    const results: Array<string | null> = new Array(count)
    for (let i = 0; i < count; i++) {
      if (outStatuses[i] !== 0) {
        results[i] = null
        continue
      }
      const resultLen = Number(outLens[i])
      results[i] = resultLen === 0 ? '' : native.decodePointer(Number(outPtrs[i]), resultLen)
    }
    return results
  }
  finally {
    native.freeBatch(outPtrsPtr, outLensPtr, count)
  }
}

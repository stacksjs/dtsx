import type { DtsGenerationOption } from '../src/types'
import { describe, expect, test } from 'bun:test'
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { generate } from '../src/generator'
import { emitBatchWithNativeEngine, emitWithNativeEngine, nativeEngineAvailable } from '../src/native-engine'
import { processSource, processSourceDirect, processSourceWithTypeScriptEngine } from '../src/process-source'

const awaited = 'export const value = await Promise.resolve(1)'
const expectedOutput = 'export declare const value: number;'

describe.skipIf(!nativeEngineAvailable())('SDK native engine', () => {
  test('emits in-process through the native library with TypeScript engine parity', () => {
    expect(emitWithNativeEngine(awaited, { keepComments: true, isolatedDeclarations: false })).toBe(expectedOutput)
    expect(processSourceWithTypeScriptEngine(awaited)).toBe(expectedOutput)
  })

  test('processSource and processSourceDirect use the native engine', () => {
    expect(processSource(awaited, 'native-routing.ts')).toBe(expectedOutput)
    expect(processSourceDirect(awaited, 'native-direct.ts')).toBe(expectedOutput)
  })

  test('an import order the native engine does not implement uses the TypeScript engine', () => {
    const orderedSource = `import type { A } from 'bun'\nimport type { B } from 'node:fs'\nexport type Pair = [A, B]`
    const ordered = processSource(orderedSource, 'import-order.ts', true, ['node:', 'bun'])
    expect(ordered.indexOf(`'node:fs'`)).toBeGreaterThanOrEqual(0)
    expect(ordered.indexOf(`'bun'`)).toBeGreaterThan(ordered.indexOf(`'node:fs'`))
  })

  test('input the native engine rejects falls back to the TypeScript engine', () => {
    const unterminated = 'export const a = `unterminated'
    expect(emitWithNativeEngine(unterminated, { keepComments: true, isolatedDeclarations: false })).toBeNull()
    expect(processSource(unterminated, 'rejected.ts')).toBe(processSourceWithTypeScriptEngine(unterminated, 'rejected.ts'))
  })

  test('FFI status out-parameters stay valid across heavy GC cycles', () => {
    for (let i = 0; i < 2000; i++) {
      expect(emitWithNativeEngine(`export const v${i} = ${i}`, { keepComments: true, isolatedDeclarations: false, sourceFile: `gc${i}.ts` })).toBe(`export declare const v${i}: ${i};`)
      if (i % 400 === 0) Bun.gc(true)
    }
    expect(emitWithNativeEngine('export const a = `unterminated', { keepComments: true, isolatedDeclarations: false })).toBeNull()
  })

  test('passes inference sources through the context ABI', () => {
    const source = `import { make } from './make'\nexport const made = make(1)`
    const output = emitWithNativeEngine(source, {
      keepComments: true,
      isolatedDeclarations: false,
      sourceFile: 'consumer.ts',
      inferenceSources: new Map([['./make', 'export function make(value: number) { return { value } }']]),
    })
    expect(output).not.toBeNull()
    expect(output).toContain('made')
  })

  test('DTSX_ENGINE=typescript disables the native engine', () => {
    const script = `import { nativeEngineAvailable } from ${JSON.stringify(join(import.meta.dir, '../src/native-engine'))}\nconsole.log(nativeEngineAvailable())`
    const run = Bun.spawnSync([process.execPath, '-e', script], { env: { ...process.env, DTSX_ENGINE: 'typescript' } })
    expect(run.stdout.toString().trim()).toBe('false')
  })

  test('generate uses native unless a plugin needs declaration objects', async () => {
    const dir = await mkdtemp(join(tmpdir(), 'dtsx-native-engine-'))
    try {
      const entry = join(dir, 'awaited.ts')
      await writeFile(entry, `${awaited}\n`)
      const base: DtsGenerationOption = { entrypoints: [entry], outdir: join(dir, 'out'), clean: false, outputStructure: 'flat', logLevel: 'silent' }

      // onAfterFile works on emitted text, so native still applies.
      let afterFileRan = false
      await generate({ ...base, plugins: [{ name: 'after', onAfterFile: (ctx) => { afterFileRan = true; return ctx.content } }] })
      expect(afterFileRan).toBe(true)
      expect(await readFile(join(dir, 'out', 'awaited.d.ts'), 'utf8')).toContain(expectedOutput)

      // onDeclarations needs extracted declaration objects: TypeScript engine.
      let declarationsSeen = 0
      await generate({ ...base, plugins: [{ name: 'declarations', onDeclarations: (ctx) => { declarationsSeen = ctx.declarations.length } }] })
      expect(declarationsSeen).toBeGreaterThan(0)
      expect(await readFile(join(dir, 'out', 'awaited.d.ts'), 'utf8')).toContain(expectedOutput)
    }
    finally {
      await rm(dir, { recursive: true, force: true })
    }
  })

  test('emitBatchWithNativeEngine handles mixed TS/TSX files and per-item fallback', async () => {
    const unsupported = 'let value: number | undefined = 7; if (Math.random() > 0.5) { value = undefined; } export const alias = value;'
    const results = emitBatchWithNativeEngine([
      { source: 'export const cast = <number>1;', sourceFile: 'cast.ts' },
      { source: 'export const View = () => <div />;', sourceFile: 'view.tsx' },
      { source: unsupported, sourceFile: 'unsupported.ts' },
      { source: 'export const ok = 42;', sourceFile: 'ok.ts' },
    ], {
      keepComments: true,
      isolatedDeclarations: false,
      threadCount: 2,
    })
    expect(results).not.toBeNull()
    expect(results![0]).toBe('export declare const cast: number;')
    expect(results![1]).toContain('JSX.Element')
    expect(results![2]).toBeNull()
    expect(results![3]).toBe('export declare const ok: 42;')

    // Parallel generate() with >= 10 files exercises native batch pre-emission end-to-end.
    const dir = await mkdtemp(join(tmpdir(), 'dtsx-native-batch-'))
    try {
      const entries: string[] = []
      for (let i = 0; i < 10; i++) {
        const isTsx = i % 2 === 1
        const file = join(dir, `mod${i}.${isTsx ? 'tsx' : 'ts'}`)
        await writeFile(file, isTsx ? `export const View${i} = () => <span />;` : `export const n${i} = <number>${i};`)
        entries.push(file)
      }
      await generate({ entrypoints: entries, outdir: join(dir, 'out'), clean: false, outputStructure: 'flat', logLevel: 'silent', parallel: true })
      expect(await readFile(join(dir, 'out', 'mod0.d.ts'), 'utf8')).toContain('export declare const n0: number;')
      expect(await readFile(join(dir, 'out', 'mod1.d.ts'), 'utf8')).toContain('JSX.Element')
    }
    finally {
      await rm(dir, { recursive: true, force: true })
    }
  })
})

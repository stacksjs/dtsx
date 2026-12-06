import { describe, expect, it } from 'bun:test'
import { linkBundle, renameIdentifiers, splitTopLevelStatements } from '../src/bundle-linker'

describe('splitTopLevelStatements', () => {
  it('keeps multi-line declarations whole and attaches leading comments', () => {
    const statements = splitTopLevelStatements([
      '/** Creates a client. */',
      'export declare const createClient: (config?: {',
      '  baseUrl?: string',
      '}, retries?: number) => void;',
      'export declare interface A {',
      '  b: string',
      '}',
      'export type T = `prefix-${string}` | \'}\';',
    ].join('\n'))

    expect(statements.map(statement => statement.text)).toEqual([
      'export declare const createClient: (config?: {\n  baseUrl?: string\n}, retries?: number) => void;',
      'export declare interface A {\n  b: string\n}',
      'export type T = `prefix-${string}` | \'}\';',
    ])
    expect(statements[0].comments).toEqual(['/** Creates a client. */'])
  })
})

describe('renameIdentifiers', () => {
  it('renames references but not property names, members or strings', () => {
    const renames = new Map([['Options', 'Options_1']])
    const text = 'declare function f(options: Options, o: { Options: string, x?: Options }): Ns.Options | \'Options\';'
    expect(renameIdentifiers(text, renames)).toBe(
      'declare function f(options: Options_1, o: { Options: string, x?: Options_1 }): Ns.Options | \'Options\';',
    )
  })

  it('preserves generic bindings and scopes while renaming outer type and value references', () => {
    const renames = new Map([['T', 'T_1'], ['Box', 'Box_1']])
    expect(renameIdentifiers('declare class Box<T> extends T { value: T; source: typeof T; }', renames)).toBe('declare class Box_1<T> extends T_1 { value: T; source: typeof T_1; }')
    expect(renameIdentifiers('interface Box<T> { value: T; }', renames)).toBe('interface Box_1<T> { value: T; }')
    expect(renameIdentifiers('type Methods = { pick: <T>(value: T) => T; outer: T; };', renames)).toBe('type Methods = { pick: <T>(value: T) => T; outer: T_1; };')
    expect(renameIdentifiers('declare namespace Box { interface T { value: number } function make(value: T): T; }', renames)).toBe('declare namespace Box_1 { interface T { value: number } function make(value: T): T; }')
    expect(renameIdentifiers('type Label = `T-${T}`;', renames)).toBe('type Label = `T-${T_1}`;')
  })

  it('preserves modified property names and method names while renaming multiline conditional branches', () => {
    const renames = new Map([['Item', 'Item_1'], ['run', 'run_1'], ['Foo', 'Foo_1']])
    expect(renameIdentifiers('declare interface Box {\n  readonly Item: string;\n  run(): Item;\n  run<T>(x: T): Item;\n}', renames))
      .toBe('declare interface Box {\n  readonly Item: string;\n  run(): Item_1;\n  run<T>(x: T): Item_1;\n}')
    expect(renameIdentifiers('type Pick<T> = T extends string ?\n  Foo : number;', renames))
      .toBe('type Pick<T> = T extends string ?\n  Foo_1 : number;')
  })

  it('preserves type predicate and assertion parameter names', () => {
    const renames = new Map([['x', 'x_1'], ['Foo', 'Foo_1']])
    expect(renameIdentifiers('declare function isFoo(x: unknown): x is Foo;', renames))
      .toBe('declare function isFoo(x: unknown): x is Foo_1;')
    expect(renameIdentifiers('declare function assertFoo(x: unknown): asserts x is Foo;', renames))
      .toBe('declare function assertFoo(x: unknown): asserts x is Foo_1;')
    expect(renameIdentifiers('declare function assertVal(x: unknown): asserts x;', renames))
      .toBe('declare function assertVal(x: unknown): asserts x;')
    expect(renameIdentifiers('declare const check: (x: unknown) => x is Foo;', renames))
      .toBe('declare const check: (x: unknown) => x is Foo_1;')
  })
})

describe('linkBundle', () => {
  it('preserves type-only external imports and re-exports', () => {
    const entry = '/proj/src/index.ts'
    const dts = new Map([
      [entry, [
        'import type { ExtType } from \'ext-pkg\';',
        'export type * from \'ext-star\';',
        'export type * as ExtNs from \'ext-ns\';',
        'export type { Foo } from \'ext-named\';',
        'export declare function use(x: ExtType): void;',
      ].join('\n')],
    ])
    const result = linkBundle(entry, [entry], dts, { cwd: '/proj' })
    expect(result.content).toContain('import type { ExtType } from \'ext-pkg\';')
    expect(result.content).toContain('export type { Foo } from \'ext-named\';')
    expect(result.content).toContain('export type * as ExtNs from \'ext-ns\';')
    expect(result.content).toContain('export type * from \'ext-star\';')
  })

  it('preserves namespace default exports, quoted re-exports, and import-equals aliases', () => {
    const entry = '/proj/src/index.ts'
    const dep = '/proj/src/dep.ts'
    const dts = new Map([
      [dep, [
        'declare namespace Ns { export interface B { v: number } }',
        'import A = Ns.B;',
        'declare const _default: number;',
        'export { A, _default as default };',
      ].join('\n')],
      [entry, [
        'export * as "my-ns" from \'./dep\';',
        'export { A as "my-a" } from \'./dep\';',
      ].join('\n')],
    ])
    const result = linkBundle(entry, [entry, dep], dts, { cwd: '/proj' })
    expect(result.warnings).toEqual([])
    expect(result.content).toContain('_default as default')
    expect(result.content).toContain('as "my-ns"')
    expect(result.content).toContain('as "my-a"')
  })

  it('preserves enum member names, optional generic methods, quoted external names, multiline type continuations, and local export type', () => {
    const stmts = splitTopLevelStatements([
      'export type Union = string |',
      'number;',
      'export type Cond<T> = T extends string ?',
      'number :',
      'boolean;',
    ].join('\n'))
    expect(stmts.map(s => s.text)).toEqual([
      'export type Union = string |\nnumber;',
      'export type Cond<T> = T extends string ?\nnumber :\nboolean;',
    ])

    const a = '/proj/src/a.ts'
    const b = '/proj/src/b.ts'
    const c = '/proj/src/c.ts'
    const entry = '/proj/src/index.ts'
    const dts = new Map([
      [a, 'export declare interface Foo { a: number }'],
      [b, [
        'export declare interface Foo { b: string }',
        'export declare enum Status { Foo = "foo", Bar = "bar" }',
        'export declare interface Api { Foo?<T>(x: T): Foo }',
      ].join('\n')],
      [c, [
        'import { "foo-bar" as fooBar, type "baz-qux" as BazQux } from \'ext-pkg\';',
        'export declare const x: typeof fooBar;',
        'export type Y = BazQux;',
        'export { fooBar };',
      ].join('\n')],
      [entry, [
        'import { OnlyType } from \'ext-type\';',
        'export type { OnlyType };',
        'export { Foo } from \'./a\';',
        'export { Status, Api } from \'./b\';',
        'export { x, Y, fooBar } from \'./c\';',
      ].join('\n')],
    ])
    const result = linkBundle(entry, [entry, a, b, c], dts, { cwd: '/proj' })
    expect(result.content).toContain('Foo = "foo"')
    expect(result.content).toContain('Foo?<T>(x: T): Foo_1')
    expect(result.content).toContain('"foo-bar" as')
    expect(result.content).toContain('"baz-qux" as')
    expect(result.content).toContain('export type { OnlyType } from \'ext-type\';')
    expect(result.content).not.toContain('import { OnlyType } from \'ext-type\';')
    expect(() => new Bun.Transpiler({ loader: 'ts' }).transformSync(result.content)).not.toThrow()
  })
})

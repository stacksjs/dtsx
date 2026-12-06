import { describe, expect, test } from 'bun:test'
import { processSourceWithTypeScriptEngine } from '../../dtsx/src/process-source'
import { processSource, ZIG_AVAILABLE } from '../src/index'

const describeIf = ZIG_AVAILABLE ? describe : describe.skip

// `as` is a contextual keyword: as a variable it can follow an operator and
// begin an operand. Reading it there as a type assertion cut the initializer
// at `as` and printed the rest as the type: `statusTag: === 'ol' ? 'li' : 'div'`.
const cases: Array<[string, string, string]> = [
  [
    'a conditional on `as` comparisons infers the union of its branches',
    `export const as = ($props as any).as || 'ul'
export const statusTag = as === 'ul' || as === 'ol' ? 'li' : 'div'
export const b = as === 'ol' ? 'li' : 'div'
export const c = x > 1 ? 'a' : 'b'`,
    `export declare const as: unknown;
export declare const statusTag: 'li' | 'div';
export declare const b: 'li' | 'div';
export declare const c: 'a' | 'b';`,
  ],
  [
    '`as` after an operator is an operand, not a type assertion',
    `export const afterOr = x || as === 'ol' ? 'li' : 'div'
export const afterAnd = x && as === 'ol' ? 1 : 2
export const afterNot = !as ? 'none' : 'some'
export const parenthesized = (as) === 'ol' ? 'li' : 'div'
export const comparison = x === 1 && as === 'ol'
export const orComparison = x || as === 'ol'
export const inObject = { tag: as === 'ol' ? 'li' : 'div' }`,
    `export declare const afterOr: 'li' | 'div';
export declare const afterAnd: 1 | 2;
export declare const afterNot: 'none' | 'some';
export declare const parenthesized: 'li' | 'div';
export declare const comparison: boolean;
export declare const orComparison: unknown;
export declare const inObject: {
  tag: 'li' | 'div'
};`,
  ],
]

describeIf('an identifier named `as` (native engine)', () => {
  test.each(cases)('%s', (_name, source, expected) => {
    const native = processSource(source, true, false).trim()
    expect(native).toBe(expected)
    expect(native).not.toContain(': ===')
    expect(() => new Bun.Transpiler({ loader: 'ts' }).transformSync(native)).not.toThrow()
    // The TypeScript engine prints the same declarations.
    expect(processSourceWithTypeScriptEngine(source, 'as-identifier.ts', true, ['bun'], false).trim()).toBe(expected)
  })
})

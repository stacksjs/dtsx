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
  [
    'a line ending in an identifier named `as` ends the statement',
    `export const e = x && as
export const f = 1
export const afterOr = x || as
export const alone = as
export const member = $props.as
export const nonNull = x && as!
export const commented = x && as // the \`as\` prop
export const afterSatisfies = x || satisfies
export const afterOf = x ?? of
export const asserted = value as
  Record<string, number>
export const satisfied = value satisfies
  Config
export const last = 2`,
    `export declare const e: unknown;
export declare const f: 1;
export declare const afterOr: unknown;
export declare const alone: unknown;
export declare const member: unknown;
export declare const nonNull: unknown;
export declare const commented: unknown;
export declare const afterSatisfies: unknown;
export declare const afterOf: unknown;
export declare const asserted: Record<string, number>;
export declare const satisfied: Config;
export declare const last: 2;`,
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

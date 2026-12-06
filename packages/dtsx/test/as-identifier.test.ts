import { describe, expect, test } from 'bun:test'
import { processSource } from '../src/process-source'

// `as` is a contextual keyword: as a variable it can follow an operator and
// begin an operand. Reading it there as a type assertion cut the initializer
// at `as` and printed the rest as the type: `statusTag: === 'ol' ? 'li' : 'div'`.
const component = `export const as = ($props as any).as || 'ul'
export const statusTag = as === 'ul' || as === 'ol' ? 'li' : 'div'
export const b = as === 'ol' ? 'li' : 'div'
export const c = x > 1 ? 'a' : 'b'`

const afterOperators = `export const afterOr = x || as === 'ol' ? 'li' : 'div'
export const afterAnd = x && as === 'ol' ? 1 : 2
export const afterNot = !as ? 'none' : 'some'
export const parenthesized = (as) === 'ol' ? 'li' : 'div'
export const comparison = x === 1 && as === 'ol'
export const orComparison = x || as === 'ol'
export const inObject = { tag: as === 'ol' ? 'li' : 'div' }`

// A line ending in an `as` that is a variable is a finished expression. Read
// as a type assertion awaiting its type, it swallowed the next statement.
const atLineEnd = `export const e = x && as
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
export const last = 2`

function emit(source: string): string {
  return processSource(source, 'as-identifier.ts', true, ['bun'], false, 'typescript')
}

function expectParses(declarations: string): void {
  expect(() => new Bun.Transpiler({ loader: 'ts' }).transformSync(declarations)).not.toThrow()
}

describe('an identifier named `as` (TypeScript engine)', () => {
  test('a conditional on `as` comparisons infers the union of its branches', () => {
    const output = emit(component)
    expect(output).toBe([
      'export declare const as: unknown;',
      'export declare const statusTag: \'li\' | \'div\';',
      'export declare const b: \'li\' | \'div\';',
      'export declare const c: \'a\' | \'b\';',
    ].join('\n'))
    expectParses(output)
  })

  test('`as` after an operator is an operand, not a type assertion', () => {
    const output = emit(afterOperators)
    expect(output).toBe([
      'export declare const afterOr: \'li\' | \'div\';',
      'export declare const afterAnd: 1 | 2;',
      'export declare const afterNot: \'none\' | \'some\';',
      'export declare const parenthesized: \'li\' | \'div\';',
      'export declare const comparison: boolean;',
      'export declare const orComparison: unknown;',
      'export declare const inObject: {',
      '  tag: \'li\' | \'div\'',
      '};',
    ].join('\n'))
    expect(output).not.toContain(': ===')
    expectParses(output)
  })

  test('a line ending in an identifier named `as` ends the statement', () => {
    const output = emit(atLineEnd)
    expect(output).toBe([
      'export declare const e: unknown;',
      'export declare const f: 1;',
      'export declare const afterOr: unknown;',
      'export declare const alone: unknown;',
      'export declare const member: unknown;',
      'export declare const nonNull: unknown;',
      'export declare const commented: unknown;',
      'export declare const afterSatisfies: unknown;',
      'export declare const afterOf: unknown;',
      'export declare const asserted: Record<string, number>;',
      'export declare const satisfied: Config;',
      'export declare const last: 2;',
    ].join('\n'))
    expectParses(output)
  })
})

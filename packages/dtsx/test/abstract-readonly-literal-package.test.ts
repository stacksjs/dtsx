import { test } from 'bun:test'
import { checkDeclarationPackage } from './helpers/declaration-package'

// A module-private abstract base keeps `abstract` (its abstract members are an
// error in a concrete class), and a readonly field holding a primitive literal
// keeps the literal type tsc gives it, so an interface demanding that literal
// is still satisfied by the published declarations.
for (const producer of ['core', 'bun-plugin', 'native', 'typescript'] as const) {
  for (const isolatedDeclarations of [false, true]) {
    test(`${producer} keeps private abstract bases and readonly literal fields (isolated=${isolatedDeclarations})`, async () => {
      await checkDeclarationPackage(producer, {
        isolatedDeclarations,
        source: `export interface Validator { readonly name: 'password' | 'unique'; readonly level: 1 | 2; readonly strict: true; readonly note: \`n\` }
abstract class BaseRule implements Validator {
  readonly name = 'unique'
  readonly level = 1
  readonly strict = true
  readonly note = \`n\`
  abstract build(value: unknown): string
}
export class UniqueRule extends BaseRule { build(value: unknown): string { return String(value) } }
export class Password implements Validator {
  readonly name = 'password'
  readonly level = 2
  readonly strict = true
  readonly note = \`n\`
  label = 'mutable'
}`,
        positive: `const rule: api.Validator = new api.UniqueRule();
const password: api.Validator = new api.Password();
const name: 'password' = new api.Password().name;
const level: 2 = new api.Password().level;
const built: string = new api.UniqueRule().build(1);
const p = new api.Password(); p.label = 'changed';`,
        negatives: [
          { code: 2322, content: "const wrong: 'unique' = new api.Password().name" },
          { code: 2322, content: 'const wrong: 1 = new api.Password().level' },
        ],
      })
    })
  }
}

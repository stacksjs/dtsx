/** Function using import.meta.url */
export declare function getModuleUrl(): string;
/** Function using import.meta.resolve */
export declare function resolveModule(specifier: string): Promise<string>;
/** Function returning computed property object */
export declare function createWithComputed<K extends string>(key: K, value: string): { [P in K]: string };
/** Create a disposable resource */
export declare function createResource(): Disposable;
/** Create an async disposable resource */
export declare function createAsyncResource(): AsyncDisposable;
/** Example function using 'using' declaration */
export declare function processWithResource(): void;
/** Example async function using 'await using' */
export declare function processWithAsyncResource(): Promise<void>;
/** Simple as const */
export declare const SIMPLE_CONST: 'hello';
/** Nested object with as const */
export declare const CONFIG: {
  readonly api: {
    readonly baseUrl: 'https://api.example.com';
    readonly timeout: 5000;
    readonly retries: 3
  };
  readonly features: {
    readonly darkMode: true;
    readonly notifications: false
  };
  readonly routes: readonly ['/', '/about', '/contact']
};
/** Array as const */
export declare const STATUSES: readonly ['pending', 'active', 'completed', 'archived'];
/** Deeply nested as const */
export declare const DEEP_CONFIG: {
  readonly level1: {
    readonly level2: {
      readonly level3: {
        readonly value: 42;
        readonly items: readonly [1, 2, 3]
      }
    }
  }
};
/** Computed property key */
declare const COMPUTED_KEY: 'dynamicProperty';
/**
 * Object with computed properties
 * @defaultValue `{ [COMPUTED_KEY]: 'value', [`prefix_${COMPUTED_KEY}`]: 'prefixed' }`
 */
export declare const computedObject: {
  /** @defaultValue 'value' */
  [COMPUTED_KEY]: string;
  /** @defaultValue 'prefixed' */
  'prefix_dynamicProperty': string
};
/** Custom symbol */
export declare const customSymbol: unique symbol;
/**
 * Object with symbol keys
 * @defaultValue `{ [Symbol.toStringTag]: 'MyObject' }`
 */
export declare const symbolObject: { [Symbol.toStringTag]: string };
/** Type for import.meta properties */
export declare interface ImportMeta {
  url: string
  main: boolean
  env: Record<string, string>
  resolve(specifier: string): string
}
/** Interface with computed property */
export declare interface ComputedProps {
  [COMPUTED_KEY]: string
  normalProp: number
}
/** Well-known symbol usage */
export declare interface SymbolKeyed {
  [Symbol.iterator](): Iterator<number>
  [Symbol.toStringTag]: string
  [Symbol.asyncIterator]?(): AsyncIterator<number>
}
/** Disposable interface for using declarations */
export declare interface Disposable {
  [Symbol.dispose](): void
}
/** Async disposable interface */
export declare interface AsyncDisposable {
  [Symbol.asyncDispose](): Promise<void>
}
/** Type derived from as const */
export type Status = typeof STATUSES[number];
/** Class with symbol properties */
export declare class SymbolClass {
  /** @defaultValue 'SymbolClass' */
  [Symbol.toStringTag]: string;
  [Symbol.iterator](): Generator<number>;
  get [customSymbol](): string;
}
/** Class with private fields */
export declare class PrivateFieldsClass {
  name: string;
  #private;
  static #private_static;
  constructor(name: string, data: number);
  get data(): number;
  processData(): number;
  static get count(): number;
}
/** Class extending private fields class */
export declare class ExtendedPrivateClass extends PrivateFieldsClass {
  #private;
  constructor(name: string, data: number, flag: boolean);
  get flag(): boolean;
}
/** Class with static initialization block */
export declare class StaticBlockClass {
  static readonly config: { initialized: boolean, timestamp: number };
  static instances: Map<string, StaticBlockClass>;
  static #private_static;
  id: string;
  constructor();
}
/** Class with multiple static blocks and complex initialization */
export declare class ComplexStaticBlocks {
  static readonly PRIMARY_CONFIG: Record<string, unknown>;
  static readonly SECONDARY_CONFIG: Record<string, unknown>;
  static #private_static;
  constructor();
}
/** Class implementing Disposable */
export declare class DisposableConnection implements Disposable {
  #private;
  connect(): void;
  [Symbol.dispose](): void;
}
/** DisposableStack for managing multiple resources */
export declare class ResourceManager {
  #private;
  add(resource: Disposable): void;
  [Symbol.dispose](): void;
}
export {};

# Changelog

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.12.1...v0.12.2)

## 🐛 Bug Fixes

- **stx**: import once what two script blocks import, and keep an exposed client local ([bc402ea](https://github.com/stacksjs/dtsx/commit/bc402ea)) _(by Chris Breuer)_

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.12.0...v0.12.1)

## 🐛 Bug Fixes

- **stx**: keep client-block locals out of a component's exports ([d70d0b2](https://github.com/stacksjs/dtsx/commit/d70d0b2)) _(by Chris Breuer)_
- end a statement at a line ending in an identifier named `as` ([76d3685](https://github.com/stacksjs/dtsx/commit/76d3685)) _(by Chris Breuer)_

## ✅ Tests

- read the probe's own output, not Bun's pass lines, which it hides from AI agents ([674fff8](https://github.com/stacksjs/dtsx/commit/674fff8)) _(by Chris Breuer)_

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.57...v0.12.0)

## ✨ Features

- handle regex literals in returns/fields, strip nullish LHS in ??, and infer built-ins ([71a46a5](https://github.com/stacksjs/dtsx/commit/71a46a5)) _(by Chris Breuer)_
- preserve import/export attributes, namespace multi-declarators/generators, and using bindings ([0ef374f](https://github.com/stacksjs/dtsx/commit/0ef374f)) _(by Chris Breuer)_
- infer generator yield/return types, Object.assign intersections, and Array.from/of element types ([325262c](https://github.com/stacksjs/dtsx/commit/325262c)) _(by Chris Breuer)_
- infer tuple/array destructured params, strip nested defaults, and infer setters from getters ([9adab6b](https://github.com/stacksjs/dtsx/commit/9adab6b)) _(by Chris Breuer)_
- infer Readonly types for Object.freeze object, array, and identifier arguments ([856233a](https://github.com/stacksjs/dtsx/commit/856233a)) _(by Chris Breuer)_
- infer destructured object parameter types in function body returns ([8ff48ac](https://github.com/stacksjs/dtsx/commit/8ff48ac)) _(by Chris Breuer)_
- infer non-null assertions (expr!) as NonNullable and fix trailing-! ASI boundary ([1eca91b](https://github.com/stacksjs/dtsx/commit/1eca91b)) _(by Chris Breuer)_
- infer tagged template literals (tag`...`) as ReturnType<typeof tag> ([bfd46e8](https://github.com/stacksjs/dtsx/commit/bfd46e8)) _(by Chris Breuer)_
- infer Set<T> and Map<K, V> literal types on class fields unless shadowed ([0ddf36f](https://github.com/stacksjs/dtsx/commit/0ddf36f)) _(by Chris Breuer)_
- infer instantiation expressions (fn<T>) as typeof fn<T> and retain targets ([a5c84c0](https://github.com/stacksjs/dtsx/commit/a5c84c0)) _(by Chris Breuer)_
- infer Set<T> and Map<K, V> types from array literal constructor arguments ([24dcce2](https://github.com/stacksjs/dtsx/commit/24dcce2)) _(by Chris Breuer)_

## 🐛 Bug Fixes

- pin FFI out-parameters against GC relocation and pass TypedArrays directly ([2a506a6](https://github.com/stacksjs/dtsx/commit/2a506a6)) _(by Chris Breuer)_
- **zig-dtsx**: infer JSX.Element for parenthesized one-line JSX arrow bodies ([059a4ad](https://github.com/stacksjs/dtsx/commit/059a4ad)) _(by Chris Breuer)_
- **zig-dtsx**: keep generated @defaultValue when source comments are dropped ([fb652c5](https://github.com/stacksjs/dtsx/commit/fb652c5)) _(by Chris Breuer)_
- fix splitTypeMembers variable reference and narrow Buffer/canonicalOutdir types ([a7e6955](https://github.com/stacksjs/dtsx/commit/a7e6955)) _(by Chris Breuer)_
- harden output-normalizer, formatter wrapping, Vue SFC parsing, and type-mappings ([5f0f303](https://github.com/stacksjs/dtsx/commit/5f0f303)) _(by Chris Breuer)_
- infer unique symbol, lower extends class expressions, handle computed keys/setters, and harden expandos ([310b28e](https://github.com/stacksjs/dtsx/commit/310b28e)) _(by Chris Breuer)_
- harden IIFE skipping, conditional type scope/refs, braced ambient modules, generators, and module graph ([4ba3282](https://github.com/stacksjs/dtsx/commit/4ba3282)) _(by Chris Breuer)_
- **bundler**: guard enum members and optional generic methods, quote external names, keep multiline types, and preserve local export type ([1697ac6](https://github.com/stacksjs/dtsx/commit/1697ac6)) _(by Chris Breuer)_
- lower computed/namespace enums, infer default local calls in Zig, fix async field ASI, and avoid AnonymousClass collisions ([9bf9870](https://github.com/stacksjs/dtsx/commit/9bf9870)) _(by Chris Breuer)_
- harden decorators, inline block comments, multiline generics, param colons, shorthand ambient modules, and type-from check ([a20030a](https://github.com/stacksjs/dtsx/commit/a20030a)) _(by Chris Breuer)_
- handle regexes in object/array inference, spaced as const, async Promise unions, and named generic fn exprs ([1d833da](https://github.com/stacksjs/dtsx/commit/1d833da)) _(by Chris Breuer)_
- **publication**: restore sequential stop-on-first-error renames in backup and install phases ([7aca021](https://github.com/stacksjs/dtsx/commit/7aca021)) _(by Chris Breuer)_
- **bundler**: preserve type-only imports/exports, guard type predicates, handle quoted/default/import-equals, and fast-path parseModule ([15fa315](https://github.com/stacksjs/dtsx/commit/15fa315)) _(by Chris Breuer)_
- handle non-single-space import whitespace, guard narrow prefix checks, and harden inferTypeFromDefault ([1ef8ccd](https://github.com/stacksjs/dtsx/commit/1ef8ccd)) _(by Chris Breuer)_
- fix param splitter comparison angle brackets and harden body return scanning ([3942455](https://github.com/stacksjs/dtsx/commit/3942455)) _(by Chris Breuer)_
- guard extractSatisfiesType and extractAssertion against arrows, ternaries, binary ops, and regexes ([c896174](https://github.com/stacksjs/dtsx/commit/c896174)) _(by Chris Breuer)_
- fix overloaded expando order, post-export decorators, getter this parsing, and numeric accessors ([1f80d9c](https://github.com/stacksjs/dtsx/commit/1f80d9c)) _(by Chris Breuer)_
- fix as const satisfies returns, string export * as, and default async ASI ([2bdbe3f](https://github.com/stacksjs/dtsx/commit/2bdbe3f)) _(by Chris Breuer)_
- fix arrow return inference, body call parity, and TS import.meta handling ([13f6ce6](https://github.com/stacksjs/dtsx/commit/13f6ce6)) _(by Chris Breuer)_
- prevent for-loop/catch local bindings and generator helper scopes from leaking ([21d48a7](https://github.com/stacksjs/dtsx/commit/21d48a7)) _(by Chris Breuer)_
- fix Promise static parity, withResolvers, and bundle-linker renameIdentifiers ([e5aff9f](https://github.com/stacksjs/dtsx/commit/e5aff9f)) _(by Chris Breuer)_
- preserve accessor modifier, chained top-level decorators, and declare module statements ([e28f35d](https://github.com/stacksjs/dtsx/commit/e28f35d)) _(by Chris Breuer)_
- preserve class heritage clauses, fix namespace parity bugs, and order expando members ([7953ca1](https://github.com/stacksjs/dtsx/commit/7953ca1)) _(by Chris Breuer)_
- strip stray @defaultValue comments from arrow expression return types ([0127cfc](https://github.com/stacksjs/dtsx/commit/0127cfc)) _(by Chris Breuer)_
- prune unused imports in comments/strings and prefilter import usage scan ([8834724](https://github.com/stacksjs/dtsx/commit/8834724)) _(by Chris Breuer)_
- support nested as/satisfies assertions and balanced container matching in inferNarrowType ([4b2e66d](https://github.com/stacksjs/dtsx/commit/4b2e66d)) _(by Chris Breuer)_
- recognize generic JSX components (<Comp<T> />) as JSX.Element ([5821421](https://github.com/stacksjs/dtsx/commit/5821421)) _(by Chris Breuer)_
- align top-level await, Promise.resolve nesting, and logical folding across engines ([bd0fbd8](https://github.com/stacksjs/dtsx/commit/bd0fbd8)) _(by Chris Breuer)_
- align await, BigInt/Symbol, #private fields, and guarded unary ops in body return inference ([727d460](https://github.com/stacksjs/dtsx/commit/727d460)) _(by Chris Breuer)_
- narrow as-const object and array class fields to readonly types ([08c29fd](https://github.com/stacksjs/dtsx/commit/08c29fd)) _(by Chris Breuer)_
- avoid duplicating triple-slash reference directives in leading comments ([02de673](https://github.com/stacksjs/dtsx/commit/02de673)) _(by Chris Breuer)_
- align nested ternary, instanceof/in, bitwise, and BigInt arithmetic across engines ([86108b4](https://github.com/stacksjs/dtsx/commit/86108b4)) _(by Chris Breuer)_
- support local import alias declarations (import X = NS.Y) without eating following statements ([f5303f4](https://github.com/stacksjs/dtsx/commit/f5303f4)) _(by Chris Breuer)_
- **dtsx**: prevent cache-key aliasing for non-default importOrder values ([aa6b39d](https://github.com/stacksjs/dtsx/commit/aa6b39d)) _(by Chris Breuer)_
- support satisfies on class fields, namespace variables, and default exports ([aa37d92](https://github.com/stacksjs/dtsx/commit/aa37d92)) _(by Chris Breuer)_
- handle class member/parameter decorators and constructor readonly type params ([9a78bc6](https://github.com/stacksjs/dtsx/commit/9a78bc6)) _(by Chris Breuer)_
- align import defer, regex, NaN/Infinity, and guarded unary inference across engines ([55ef8e0](https://github.com/stacksjs/dtsx/commit/55ef8e0)) _(by Chris Breuer)_
- infer arrow and function expression types on class fields and guard function prefixes ([96a5db3](https://github.com/stacksjs/dtsx/commit/96a5db3)) _(by Chris Breuer)_
- strip overload implementation signatures for class constructors and methods ([6bf14c6](https://github.com/stacksjs/dtsx/commit/6bf14c6)) _(by Chris Breuer)_
- retain referenced private declarations for export = assignments ([c0f67c8](https://github.com/stacksjs/dtsx/commit/c0f67c8)) _(by Chris Breuer)_
- **zig-dtsx**: move pre-export ambient variables into private closure for modules ([603dfd2](https://github.com/stacksjs/dtsx/commit/603dfd2)) _(by Chris Breuer)_
- support export default interface and export as namespace in both engines ([ab922ca](https://github.com/stacksjs/dtsx/commit/ab922ca)) _(by Chris Breuer)_
- handle escaped quotes in collapseWhitespace and nested templates/commas in type inference ([e828495](https://github.com/stacksjs/dtsx/commit/e828495)) _(by Chris Breuer)_
- **zig-dtsx**: include quotes in template interpolation SIMD mask ([4d03442](https://github.com/stacksjs/dtsx/commit/4d03442)) _(by Chris Breuer)_

## ⚡ Performance Improvements

- **dtsx**: pass externalModule fact, pre-filter resolveReferencedTypes, O(1) trivia comment bail-out, and typed var fast path ([4d3935c](https://github.com/stacksjs/dtsx/commit/4d3935c)) _(by Chris Breuer)_
- **zig-dtsx**: worker-local direct-read bump buffers, batched atomics, flat path slab, and 4 MiB worker stacks ([cfd94f1](https://github.com/stacksjs/dtsx/commit/cfd94f1)) _(by Chris Breuer)_
- **dtsx**: collapse publication syscall waves, sync pre-emitted loop, optimize bundle-linker, and use utf8Slice/utf8Write FFI ([94707d5](https://github.com/stacksjs/dtsx/commit/94707d5)) _(by Chris Breuer)_
- **zig-dtsx**: pre-filter resolveReferencedTypes, 2-byte SIMD indexOf, direct-into-out_buf emit, and zero-copy type/interface ([87399d8](https://github.com/stacksjs/dtsx/commit/87399d8)) _(by Chris Breuer)_
- **dtsx**: port zero-tokenization ASI and computed-keys fast paths, zero-copy cleanBraceBlock, and gate type ASI on newlines ([7b0a702](https://github.com/stacksjs/dtsx/commit/7b0a702)) _(by Chris Breuer)_
- **dtsx**: reduce publication syscalls, reuse output paths, and zero-subarray Buffer.toString FFI decode ([fc5b52f](https://github.com/stacksjs/dtsx/commit/fc5b52f)) _(by Chris Breuer)_
- **dtsx**: zero-tokenization scanModuleReferences, single-pass scanReExportSpecifiers, and faster bundle-linker ([99ffde0](https://github.com/stacksjs/dtsx/commit/99ffde0)) _(by Chris Breuer)_
- **zig-dtsx**: merge project read/emit into single thread pool, run chunk 0 on caller, and O_EXCL fresh-outdir fast path ([62bf8bc](https://github.com/stacksjs/dtsx/commit/62bf8bc)) _(by Chris Breuer)_
- **zig-dtsx**: gate batch threading by total bytes, SIMD type skippers, and multiline buildDtsParams fast path ([c29d7d6](https://github.com/stacksjs/dtsx/commit/c29d7d6)) _(by Chris Breuer)_
- **zig-dtsx**: zero-copy arena emitter output, lazy RegexCursor, O(1) trivia comment bail-out, and direct type/var emit ([9cfae12](https://github.com/stacksjs/dtsx/commit/9cfae12)) _(by Chris Breuer)_
- **dtsx**: skip non-entry bundle writes, fast-path literal entrypoints, dirent cache, and lexical bail-outs ([661d56e](https://github.com/stacksjs/dtsx/commit/661d56e)) _(by Chris Breuer)_
- **dtsx**: eliminate inproc wrapper overhead with lazy hashing, cached env, and positional native fast path ([08b9a8e](https://github.com/stacksjs/dtsx/commit/08b9a8e)) _(by Chris Breuer)_
- skip param order tokenization when valid, speed up CandidateWords/comments, and optimize CLI project I/O ([da2b660](https://github.com/stacksjs/dtsx/commit/da2b660)) _(by Chris Breuer)_
- **zig-dtsx**: shrink Declaration struct, exact-size emitter buffer, multiline simple_import, and lazy value_inference ([a932907](https://github.com/stacksjs/dtsx/commit/a932907)) _(by Chris Breuer)_
- **zig-dtsx**: gate ARM64 NEON bitcasts with @reduce, SIMD lineCommentEnd, and cache __dtsx_ prefix scan ([c8f8321](https://github.com/stacksjs/dtsx/commit/c8f8321)) _(by Chris Breuer)_
- **dtsx**: avoid whole-file lex in module detection, expando scan, const alias check, and monomorphic exports ([e7e1a52](https://github.com/stacksjs/dtsx/commit/e7e1a52)) _(by Chris Breuer)_
- add checked v2 native batch FFI and wire parallel multi-file native emission ([eab4703](https://github.com/stacksjs/dtsx/commit/eab4703)) _(by Chris Breuer)_
- **dtsx**: optimize bundle-linker, batch publication renames, cache readdir, and prefilter import-usage ([32eb3e7](https://github.com/stacksjs/dtsx/commit/32eb3e7)) _(by Chris Breuer)_
- **dtsx**: reuse project re-export scans and add zero-tokenization parseImportDetailed fast path ([e3d402c](https://github.com/stacksjs/dtsx/commit/e3d402c)) _(by Chris Breuer)_
- skip whole-file lex on simple callable variable headers and run single BFS per node in augmentation graph ([d1ce6b8](https://github.com/stacksjs/dtsx/commit/d1ce6b8)) _(by Chris Breuer)_
- **zig-dtsx**: add ASCII bitmask hints in inferNarrowType, single-lex bodyParameters, and direct comment writes in emitter ([95fbf87](https://github.com/stacksjs/dtsx/commit/95fbf87)) _(by Chris Breuer)_
- **zig-dtsx**: fast-path extractImport, directCall, inferTypeFromDefault, and class member scanning ([8bca72b](https://github.com/stacksjs/dtsx/commit/8bca72b)) _(by Chris Breuer)_
- **zig-dtsx**: parallelize CLI --batch, eliminate double SHA-256, and buffer stdout ([53dbee3](https://github.com/stacksjs/dtsx/commit/53dbee3)) _(by Chris Breuer)_
- **dtsx**: fast-path TS inferNarrowType literals and optimize bundle-linker renameIdentifiers ([586a8f5](https://github.com/stacksjs/dtsx/commit/586a8f5)) _(by Chris Breuer)_
- **zig-dtsx**: use flat tables and first-byte operator dispatch in value_inference and pack FFI buffers ([b501a0a](https://github.com/stacksjs/dtsx/commit/b501a0a)) _(by Chris Breuer)_
- **dtsx**: cache monomorphic exports and skip unnecessary rich-context FFI in project builds ([9aaef78](https://github.com/stacksjs/dtsx/commit/9aaef78)) _(by Chris Breuer)_
- eliminate O(N^2) lexical regex context rescans in Zig and TS ([16da2f6](https://github.com/stacksjs/dtsx/commit/16da2f6)) _(by Chris Breuer)_
- **zig-dtsx**: optimize emitter maps/buffers, computed_keys snapshots, and resolver merge ([da19bc2](https://github.com/stacksjs/dtsx/commit/da19bc2)) _(by Chris Breuer)_
- **dtsx**: deduplicate backup parent checks and parallelize publication inspect passes ([bb961f3](https://github.com/stacksjs/dtsx/commit/bb961f3)) _(by Chris Breuer)_
- **dtsx**: memoize module resolver lookups, reuse single-entry reachability, and fast-exit specifier rewriting ([0233bf0](https://github.com/stacksjs/dtsx/commit/0233bf0)) _(by Chris Breuer)_
- **zig-dtsx**: fast-path computed_keys.attach to skip tokenizing literals, aliases, and non-constant initializers ([366e351](https://github.com/stacksjs/dtsx/commit/366e351)) _(by Chris Breuer)_
- **dtsx**: fast-path bundle-linker ambient checks, path resolution, and identifier renaming ([8ac49c2](https://github.com/stacksjs/dtsx/commit/8ac49c2)) _(by Chris Breuer)_
- **dtsx**: deduplicate parent directory checks and mkdir during publication commit ([64d7ed0](https://github.com/stacksjs/dtsx/commit/64d7ed0)) _(by Chris Breuer)_
- **dtsx**: reuse pre-read sources, skip re-exports in inferenceSources, and parallelize BFS/staging I/O ([c102110](https://github.com/stacksjs/dtsx/commit/c102110)) _(by Chris Breuer)_
- add zero-alloc-return process_source_into_v2 FFI path with cached pointers ([0836f8e](https://github.com/stacksjs/dtsx/commit/0836f8e)) _(by Chris Breuer)_
- **zig-dtsx**: optimize skipWhitespaceAndComments, table-drive parseObjectProperties, and SIMD findMatchingBracket ([a5b60a9](https://github.com/stacksjs/dtsx/commit/a5b60a9)) _(by Chris Breuer)_
- **zig-dtsx**: SIMD first-byte prefilter and early-exit in CandidateWords.collect ([c3acd3d](https://github.com/stacksjs/dtsx/commit/c3acd3d)) _(by Chris Breuer)_
- **zig-dtsx**: lookup-table fast paths in buildDtsParams, extractReturnType, extractTypeAlias, and SIMD cleanBraceBlock ([9fceced](https://github.com/stacksjs/dtsx/commit/9fceced)) _(by Chris Breuer)_
- **zig-dtsx**: jump directly to SIMD lane with @ctz in bracket, statement, and initializer scanners ([81d2042](https://github.com/stacksjs/dtsx/commit/81d2042)) _(by Chris Breuer)_
- **zig-dtsx**: single-pass buildDtsParams passthrough, stack buffer, and fast extractReturnType ([5bda5a2](https://github.com/stacksjs/dtsx/commit/5bda5a2)) _(by Chris Breuer)_
- **zig-dtsx**: avoid whole-file tokenization in semantic_context and fast-exit JsxReader ([8cb0c8f](https://github.com/stacksjs/dtsx/commit/8cb0c8f)) _(by Chris Breuer)_
- **zig-dtsx**: fast-path enum lowering for simple string literals and headers ([c442173](https://github.com/stacksjs/dtsx/commit/c442173)) _(by Chris Breuer)_
- **zig-dtsx**: pre-screen module augmentations in parallel during project reads ([093122e](https://github.com/stacksjs/dtsx/commit/093122e)) _(by Chris Breuer)_
- **dtsx**: add non-contextual FFI v2 path and zero-alloc SDK cache key ([3fc5b79](https://github.com/stacksjs/dtsx/commit/3fc5b79)) _(by Chris Breuer)_
- **zig-dtsx**: skip redundant tokenization in computed keys, value inference, and imports ([6ac17aa](https://github.com/stacksjs/dtsx/commit/6ac17aa)) _(by Chris Breuer)_
- **zig-dtsx**: optimize resolveReferencedTypes with 3-way filter and lazy maps ([f1973b0](https://github.com/stacksjs/dtsx/commit/f1973b0)) _(by Chris Breuer)_
- **zig-dtsx**: defer class member comment extraction and stack-buffer leading comments ([cfcb0ea](https://github.com/stacksjs/dtsx/commit/cfcb0ea)) _(by Chris Breuer)_
- **zig-dtsx**: fast-path primitive literals and object parsing in type inference ([216eb7d](https://github.com/stacksjs/dtsx/commit/216eb7d)) _(by Chris Breuer)_
- **zig-dtsx**: avoid eager whole-file tokenization during scanning ([8eaa749](https://github.com/stacksjs/dtsx/commit/8eaa749)) _(by Chris Breuer)_

## ✅ Tests

- pin declarations for an identifier named `as` after an operator ([f28f94d](https://github.com/stacksjs/dtsx/commit/f28f94d)) _(by Chris Breuer)_
- **engine-option**: tell the engines apart by module specifier quotes ([2036229](https://github.com/stacksjs/dtsx/commit/2036229)) _(by Chris Breuer)_
- assert inferred number yield types in retained generator fixtures ([461b079](https://github.com/stacksjs/dtsx/commit/461b079)) _(by Chris Breuer)_
- update edge-cases fixture for inferred Set<number> ([754746a](https://github.com/stacksjs/dtsx/commit/754746a)) _(by Chris Breuer)_

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.56...v0.11.57)

## 🐛 Bug Fixes

- keep private abstract classes abstract and readonly literal fields literal ([ae3a745](https://github.com/stacksjs/dtsx/commit/ae3a745)) _(by Chris Breuer)_

## 💚 Continuous Integration

- name the Pantry publish token PANTRY_TOKEN ([3687205](https://github.com/stacksjs/dtsx/commit/3687205)) _(by Chris)_

## Contributors

- _Chris_
- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.55...v0.11.56)

## 🐛 Bug Fixes

- **zig-dtsx**: keep a shorthand property written under a comment ([99503fd](https://github.com/stacksjs/dtsx/commit/99503fd)) _(by Chris Breuer)_

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.54...HEAD)

Version 0.11.55 preserves conditional, `keyof`, and `readonly` object operands in return types and improves process diagnostics. The original stall in [#3139](https://github.com/stacksjs/dtsx/issues/3139) and the waits tracked in #3189/#3195 remain under investigation; this release does not establish their causes.

## 🐛 Bug Fixes

- **diagnostics**: retain failed phase records in observer (#3197) ([3bb7e8f](https://github.com/stacksjs/dtsx/commit/3bb7e8f)) _(by Chris Breuer)_ ([#3197](https://github.com/stacksjs/dtsx/issues/3197))
- **diagnostics**: retain probe termination and phase intervals (#3197) ([66592d2](https://github.com/stacksjs/dtsx/commit/66592d2)) _(by Chris Breuer)_ ([#3197](https://github.com/stacksjs/dtsx/issues/3197))
- retain unary object operands across return boundaries ([efa4964](https://github.com/stacksjs/dtsx/commit/efa4964)) _(by Chris Breuer)_ ([#3196](https://github.com/stacksjs/dtsx/issues/3196), [#3146](https://github.com/stacksjs/dtsx/issues/3146), [#3147](https://github.com/stacksjs/dtsx/issues/3147), [#3194](https://github.com/stacksjs/dtsx/issues/3194))
- preserve conditional object branches in callable return types ([f4affea](https://github.com/stacksjs/dtsx/commit/f4affea)) _(by Chris Breuer)_ ([#3194](https://github.com/stacksjs/dtsx/issues/3194), [#3146](https://github.com/stacksjs/dtsx/issues/3146), [#3139](https://github.com/stacksjs/dtsx/issues/3139))

## ✅ Tests

- observe macOS contract waits independently ([37ddd12](https://github.com/stacksjs/dtsx/commit/37ddd12)) _(by Chris Breuer)_ ([#3195](https://github.com/stacksjs/dtsx/issues/3195), [#3139](https://github.com/stacksjs/dtsx/issues/3139), [#3189](https://github.com/stacksjs/dtsx/issues/3189), [#3194](https://github.com/stacksjs/dtsx/issues/3194))
- preserve operation outcomes when phase observation fails ([fb094da](https://github.com/stacksjs/dtsx/commit/fb094da)) _(by Chris Breuer)_

## 🔧 Chores

- **ci**: use qualified Pantry 0.11.204 ([b2b8b13](https://github.com/stacksjs/dtsx/commit/b2b8b13)) _(by Chris Breuer)_
- observe the full unit command on macOS ([4fdaf3f](https://github.com/stacksjs/dtsx/commit/4fdaf3f)) _(by Chris Breuer)_
- observe Windows contract process waits independently ([a732986](https://github.com/stacksjs/dtsx/commit/a732986)) _(by Chris Breuer)_

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.53...v0.11.54)

## 🐛 Bug Fixes

- **native**: keep lexical overflow on the native C heap ([8c07de1](https://github.com/stacksjs/dtsx/commit/8c07de1)) _(by Chris Breuer)_ ([#3192](https://github.com/stacksjs/dtsx/issues/3192))
- retain isolated call dependencies before private pruning ([99336b9](https://github.com/stacksjs/dtsx/commit/99336b9)) _(by Chris Breuer)_ ([#3191](https://github.com/stacksjs/dtsx/issues/3191), [#3174](https://github.com/stacksjs/dtsx/issues/3174))

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.52...v0.11.53)

## 🐛 Bug Fixes

- stage the Windows FFI SDK under its canonical platform name ([8438e33](https://github.com/stacksjs/dtsx/commit/8438e33)) _(by Chris Breuer)_
- **native**: release scratch arenas when batch workers finish ([52a1e9b](https://github.com/stacksjs/dtsx/commit/52a1e9b)) _(by Chris Breuer)_
- **benchmarks**: report the measured native build compiler ([ba9df16](https://github.com/stacksjs/dtsx/commit/ba9df16)) _(by Chris Breuer)_ ([#3188](https://github.com/stacksjs/dtsx/issues/3188))

## 📝 Documentation

- document the qualified native Pantry installation ([c1d0e99](https://github.com/stacksjs/dtsx/commit/c1d0e99)) _(by Chris Breuer)_
- document the qualified Homebrew native CLI ([e6cd056](https://github.com/stacksjs/dtsx/commit/e6cd056)) _(by Chris Breuer)_
- **benchmarks**: distinguish full-run and bundled sample aggregation ([5ac4a84](https://github.com/stacksjs/dtsx/commit/5ac4a84)) _(by Chris Breuer)_ ([#3188](https://github.com/stacksjs/dtsx/issues/3188), [#3171](https://github.com/stacksjs/dtsx/issues/3171))
- **benchmarks**: refresh qualified native and tsdown comparisons ([23d74f3](https://github.com/stacksjs/dtsx/commit/23d74f3)) _(by Chris Breuer)_ ([#58](https://github.com/stacksjs/dtsx/issues/58), [#3171](https://github.com/stacksjs/dtsx/issues/3171), [#3188](https://github.com/stacksjs/dtsx/issues/3188))

## ✅ Tests

- qualify and retain the normally packed native FFI SDK ([12ab88e](https://github.com/stacksjs/dtsx/commit/12ab88e)) _(by Chris Breuer)_
- pin release qualification to the verified Pantry publisher ([8391766](https://github.com/stacksjs/dtsx/commit/8391766)) _(by Chris Breuer)_
- retain process resource counters at diagnostic boundaries ([4c05ba4](https://github.com/stacksjs/dtsx/commit/4c05ba4)) _(by Chris Breuer)_
- retain Windows diagnostic consumer operation phases ([18a0eab](https://github.com/stacksjs/dtsx/commit/18a0eab)) _(by Chris Breuer)_

## 💚 Continuous Integration

- adopt qualified Pantry 0.11.198 publisher ([b43fdb9](https://github.com/stacksjs/dtsx/commit/b43fdb9)) _(by Chris Breuer)_ ([pantry-pm/pantry#320](https://github.com/pantry-pm/pantry/issues/320), [#3187](https://github.com/stacksjs/dtsx/issues/3187))

## 🔧 Chores

- **deps**: adopt qualified Pickier and Pantry source fixes ([93d4682](https://github.com/stacksjs/dtsx/commit/93d4682)) _(by Chris Breuer)_
- **deps**: refresh declaration tooling and workspace providers ([e780473](https://github.com/stacksjs/dtsx/commit/e780473)) _(by Chris Breuer)_ ([#58](https://github.com/stacksjs/dtsx/issues/58))

## Contributors

- _Chris Breuer_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.51...v0.11.52)

## 🐛 Bug Fixes

- **packages**: include the canonical Vite plugin license ([3bbbac7](https://github.com/stacksjs/dtsx/commit/3bbbac7)) _(by Chris <chris@stacksjs.com>)_ ([#3187](https://github.com/stacksjs/dtsx/issues/3187))

## 🔧 Chores

- release v0.11.52 ([6576828](https://github.com/stacksjs/dtsx/commit/6576828)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.50...v0.11.51)

## 🐛 Bug Fixes

- qualify assembled release payloads before immutable publication ([0e4dbf9](https://github.com/stacksjs/dtsx/commit/0e4dbf9)) _(by Chris <chris@stacksjs.com>)_ ([#3187](https://github.com/stacksjs/dtsx/issues/3187))
- preserve exports across regex and division trivia ([0f8b153](https://github.com/stacksjs/dtsx/commit/0f8b153)) _(by Chris <chris@stacksjs.com>)_ ([#3186](https://github.com/stacksjs/dtsx/issues/3186))

## 🔧 Chores

- release v0.11.51 ([6e62afa](https://github.com/stacksjs/dtsx/commit/6e62afa)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.49...v0.11.50)

## 🐛 Bug Fixes

- collapse a body call's type arguments with its query ([a0e5403](https://github.com/stacksjs/dtsx/commit/a0e5403)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.50 ([8e42699](https://github.com/stacksjs/dtsx/commit/8e42699)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.48...v0.11.49)

## 🐛 Bug Fixes

- preserve typed class constants and private binding spaces ([b7de74a](https://github.com/stacksjs/dtsx/commit/b7de74a)) _(by Chris <chris@stacksjs.com>)_ ([#3184](https://github.com/stacksjs/dtsx/issues/3184), [#3185](https://github.com/stacksjs/dtsx/issues/3185))

## 🔧 Chores

- release v0.11.49 ([803d768](https://github.com/stacksjs/dtsx/commit/803d768)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.47...v0.11.48)

## 🐛 Bug Fixes

- preserve parameter rest bindings in declaration output ([98864d1](https://github.com/stacksjs/dtsx/commit/98864d1)) _(by Chris <chris@stacksjs.com>)_

## ✅ Tests

- verify released SDK graphs through public npm ([2f87e3d](https://github.com/stacksjs/dtsx/commit/2f87e3d)) _(by Chris <chris@stacksjs.com>)_ ([#3181](https://github.com/stacksjs/dtsx/issues/3181))

## 🔧 Chores

- release v0.11.48 ([cb87118](https://github.com/stacksjs/dtsx/commit/cb87118)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.46...v0.11.47)

## ✅ Tests

- verify declaration contracts with published producers ([974e04e](https://github.com/stacksjs/dtsx/commit/974e04e)) _(by Chris <chris@stacksjs.com>)_
- batch strict augmentation controls by fixture phase ([5e0c105](https://github.com/stacksjs/dtsx/commit/5e0c105)) _(by Chris <chris@stacksjs.com>)_ ([#3182](https://github.com/stacksjs/dtsx/issues/3182), [#3181](https://github.com/stacksjs/dtsx/issues/3181))

## 🔧 Chores

- release v0.11.47 ([a4ab888](https://github.com/stacksjs/dtsx/commit/a4ab888)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.45...v0.11.46)

## 🐛 Bug Fixes

- preserve contextual constructor types in class fields ([77b9681](https://github.com/stacksjs/dtsx/commit/77b9681)) _(by Chris <chris@stacksjs.com>)_ ([#3181](https://github.com/stacksjs/dtsx/issues/3181))

## ✅ Tests

- qualify extracted published SDK payloads with installed consumers ([8d4db1d](https://github.com/stacksjs/dtsx/commit/8d4db1d)) _(by Chris <chris@stacksjs.com>)_ ([#3179](https://github.com/stacksjs/dtsx/issues/3179))

## 🔧 Chores

- release v0.11.46 ([e7847dc](https://github.com/stacksjs/dtsx/commit/e7847dc)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.44...v0.11.45)

## 🐛 Bug Fixes

- parse initializer type spans and JSX boundaries structurally ([0ed7fa6](https://github.com/stacksjs/dtsx/commit/0ed7fa6)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3179](https://github.com/stacksjs/dtsx/issues/3179))
- **native**: report Darwin faults without the standard I/O table ([f5adb57](https://github.com/stacksjs/dtsx/commit/f5adb57)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3180](https://github.com/stacksjs/dtsx/issues/3180))
- preserve initializer boundaries and inferred query dependencies ([c93cd75](https://github.com/stacksjs/dtsx/commit/c93cd75)) _(by Chris Breuer <chris@stacksjs.com>)_

## ✅ Tests

- select the reference declaration engine explicitly ([72223ba](https://github.com/stacksjs/dtsx/commit/72223ba)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.45 ([defaec3](https://github.com/stacksjs/dtsx/commit/defaec3)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.43...v0.11.44)

## ✨ Features

- choose the declaration engine with an engine option ([792ecc6](https://github.com/stacksjs/dtsx/commit/792ecc6)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🐛 Bug Fixes

- leave unchanged declarations untouched on Windows too ([9e15fbe](https://github.com/stacksjs/dtsx/commit/9e15fbe)) _(by Chris Breuer <chris@stacksjs.com>)_

## ⚡ Performance Improvements

- decide a bracketed literal once instead of probing it at every level ([7ec0dcf](https://github.com/stacksjs/dtsx/commit/7ec0dcf)) _(by Chris Breuer <chris@stacksjs.com>)_
- start the native CLI without the standard I/O layer on macOS ([ede58dc](https://github.com/stacksjs/dtsx/commit/ede58dc)) _(by Chris Breuer <chris@stacksjs.com>)_
- leave declarations that did not change untouched ([267a6b2](https://github.com/stacksjs/dtsx/commit/267a6b2)) _(by Chris Breuer <chris@stacksjs.com>)_

## ✅ Tests

- give the generic call contract test room for its tsc runs ([178a87a](https://github.com/stacksjs/dtsx/commit/178a87a)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.44 ([8fcaa1e](https://github.com/stacksjs/dtsx/commit/8fcaa1e)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.42...v0.11.43)

## 🐛 Bug Fixes

- retain scoped value references in factory return declarations ([1f1a178](https://github.com/stacksjs/dtsx/commit/1f1a178)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3175](https://github.com/stacksjs/dtsx/issues/3175))
- print decided types for logical operators on plain primitives ([7178d3f](https://github.com/stacksjs/dtsx/commit/7178d3f)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.43 ([121c6f9](https://github.com/stacksjs/dtsx/commit/121c6f9)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.41...v0.11.42)

## 🐛 Bug Fixes

- **native**: locate call arguments after generic type expressions ([398a9bf](https://github.com/stacksjs/dtsx/commit/398a9bf)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3174](https://github.com/stacksjs/dtsx/issues/3174))
- print the decided type when a logical operator's left side is unknown ([68b323e](https://github.com/stacksjs/dtsx/commit/68b323e)) _(by Chris Breuer <chris@stacksjs.com>)_

## ⚡ Performance Improvements

- overwrite declaration files in place instead of truncating them ([debe0dc](https://github.com/stacksjs/dtsx/commit/debe0dc)) _(by Chris Breuer <chris@stacksjs.com>)_

## ✅ Tests

- verify generic call inference through the public SDK ([84a2db0](https://github.com/stacksjs/dtsx/commit/84a2db0)) _(by Chris Breuer <chris@stacksjs.com>)_
- qualify logical return inference fixtures ([d7c3b44](https://github.com/stacksjs/dtsx/commit/d7c3b44)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3173](https://github.com/stacksjs/dtsx/issues/3173))

## 🔧 Chores

- release v0.11.42 ([c19cf49](https://github.com/stacksjs/dtsx/commit/c19cf49)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.40...v0.11.41)

## 🐛 Bug Fixes

- respect assertion boundaries in inferred returns ([610e326](https://github.com/stacksjs/dtsx/commit/610e326)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3173](https://github.com/stacksjs/dtsx/issues/3173), [stacksjs/stacks#3247](https://github.com/stacksjs/stacks/issues/3247))

## ⚡ Performance Improvements

- read project sources in parallel and recycle worker memory ([be3a435](https://github.com/stacksjs/dtsx/commit/be3a435)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.41 ([5413ffd](https://github.com/stacksjs/dtsx/commit/5413ffd)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.39...v0.11.40)

## 🐛 Bug Fixes

- **native**: preserve conditional object spread declarations ([7025aa6](https://github.com/stacksjs/dtsx/commit/7025aa6)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3172](https://github.com/stacksjs/dtsx/issues/3172), [stacksjs/stacks#3247](https://github.com/stacksjs/stacks/issues/3247))

## ⚡ Performance Improvements

- probe initializers for operators only when the token occurs ([3cbac28](https://github.com/stacksjs/dtsx/commit/3cbac28)) _(by Chris Breuer <chris@stacksjs.com>)_
- infer each variable once and find parameter modifiers in one pass ([63174b5](https://github.com/stacksjs/dtsx/commit/63174b5)) _(by Chris Breuer <chris@stacksjs.com>)_

## 💚 Continuous Integration

- build the SDK before the unit tests ([5f68100](https://github.com/stacksjs/dtsx/commit/5f68100)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.40 ([915d1ee](https://github.com/stacksjs/dtsx/commit/915d1ee)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.38...v0.11.39)

## ✨ Features

- document class field initializers with @defaultValue ([998206f](https://github.com/stacksjs/dtsx/commit/998206f)) _(by Chris Breuer <chris@stacksjs.com>)_
- omit an object @defaultValue made only of functions ([503d1e4](https://github.com/stacksjs/dtsx/commit/503d1e4)) _(by Chris Breuer <chris@stacksjs.com>)_
- declare defaulted object binding parameters like tsc ([5162924](https://github.com/stacksjs/dtsx/commit/5162924)) _(by Chris Breuer <chris@stacksjs.com>)_
- resolve method calls on primitive parameters ([c1283b3](https://github.com/stacksjs/dtsx/commit/c1283b3)) _(by Chris Breuer <chris@stacksjs.com>)_
- publish the bundler plugins as @dtsx/<tool> ([6fc7824](https://github.com/stacksjs/dtsx/commit/6fc7824)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🐛 Bug Fixes

- indent nested object type literals by level ([8edb887](https://github.com/stacksjs/dtsx/commit/8edb887)) _(by Chris Breuer <chris@stacksjs.com>)_
- drop numeric separators from literal types ([8a84fcc](https://github.com/stacksjs/dtsx/commit/8a84fcc)) _(by Chris Breuer <chris@stacksjs.com>)_

## 📝 Documentation

- compare class field and parameter output with tsc and oxc ([e057669](https://github.com/stacksjs/dtsx/commit/e057669)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.39 ([888490e](https://github.com/stacksjs/dtsx/commit/888490e)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.37...v0.11.38)

## 🐛 Bug Fixes

- **cli**: use the native engine for a plain dtsx generate ([e60c775](https://github.com/stacksjs/dtsx/commit/e60c775)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.38 ([d34bdc4](https://github.com/stacksjs/dtsx/commit/d34bdc4)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.36...v0.11.37)

## ✨ Features

- publish the SDK as @dtsx/dtsx ([44af1e2](https://github.com/stacksjs/dtsx/commit/44af1e2)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.37 ([7aae931](https://github.com/stacksjs/dtsx/commit/7aae931)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.35...v0.11.36)

## 🐛 Bug Fixes

- **vite-plugin**: keep declarations through Vite's outDir emptying ([b585797](https://github.com/stacksjs/dtsx/commit/b585797)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.36 ([b2ffbe7](https://github.com/stacksjs/dtsx/commit/b2ffbe7)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.34...v0.11.35)

## 🐛 Bug Fixes

- **vite-plugin**: publish as @dtsx/vite-plugin ([57984a5](https://github.com/stacksjs/dtsx/commit/57984a5)) _(by Chris Breuer <chris@stacksjs.com>)_

## 📝 Documentation

- publish v0.11.34 benchmark results with the native-backed SDK ([fed2ddd](https://github.com/stacksjs/dtsx/commit/fed2ddd)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.35 ([4372153](https://github.com/stacksjs/dtsx/commit/4372153)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.33...v0.11.34)

## ✨ Features

- **dtsx**: run the SDK on the in-process native engine ([1037c64](https://github.com/stacksjs/dtsx/commit/1037c64)) _(by Chris Breuer <chris@stacksjs.com>)_
- **benchmark**: median of repeated runs, recorded load, no self-wrapped SDK ([0eccc51](https://github.com/stacksjs/dtsx/commit/0eccc51)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🐛 Bug Fixes

- **dtsx**: keep the packed native directory present outside releases ([43552df](https://github.com/stacksjs/dtsx/commit/43552df)) _(by Chris Breuer <chris@stacksjs.com>)_
- hold the native and TypeScript engines to the same declarations ([6946b25](https://github.com/stacksjs/dtsx/commit/6946b25)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: regexes after control headers, commented modifier names, CR line endings ([a1a438c](https://github.com/stacksjs/dtsx/commit/a1a438c)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: only build indexed access types from type-valid indexes ([57bc133](https://github.com/stacksjs/dtsx/commit/57bc133)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: follow the TS emitter's body expression inference order ([e75827d](https://github.com/stacksjs/dtsx/commit/e75827d)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: type properties that name another binding as typeof that binding ([4d5117d](https://github.com/stacksjs/dtsx/commit/4d5117d)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: ignore comments when scanning for top-level tokens and commas ([c931479](https://github.com/stacksjs/dtsx/commit/c931479)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: top-level satisfies and assertions, modifier-named params, spread unions ([a6e3026](https://github.com/stacksjs/dtsx/commit/a6e3026)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: infer literal and call types for namespace members and fields like the TS emitter ([50f7ff1](https://github.com/stacksjs/dtsx/commit/50f7ff1)) _(by Chris Breuer <chris@stacksjs.com>)_
- treat comments as trivia in array elements and object property keys ([398131e](https://github.com/stacksjs/dtsx/commit/398131e)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: treat arrows in object arguments as inline functions for call types ([13bc33e](https://github.com/stacksjs/dtsx/commit/13bc33e)) _(by Chris Breuer <chris@stacksjs.com>)_
- **dtsx**: keep the worker module inert outside a worker thread ([f4342bd](https://github.com/stacksjs/dtsx/commit/f4342bd)) _(by Chris Breuer <chris@stacksjs.com>)_
- **dtsx**: embed the worker module in compiled CLIs ([7a59f53](https://github.com/stacksjs/dtsx/commit/7a59f53)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: match the TypeScript emitter on inference, regexes and modules ([2416bf6](https://github.com/stacksjs/dtsx/commit/2416bf6)) _(by Chris Breuer <chris@stacksjs.com>)_

## ⚡ Performance Improvements

- **zig-dtsx**: 32-bit token offsets and a tokenizer-free identifier check ([de95ad0](https://github.com/stacksjs/dtsx/commit/de95ad0)) _(by Chris Breuer <chris@stacksjs.com>)_

## 📝 Documentation

- publish benchmark results with the measured commit and load ([e60c2b9](https://github.com/stacksjs/dtsx/commit/e60c2b9)) _(by Chris Breuer <chris@stacksjs.com>)_
- **benchmark**: present one dtsx and compare its JS SDK in-process ([bb23814](https://github.com/stacksjs/dtsx/commit/bb23814)) _(by Chris Breuer <chris@stacksjs.com>)_
- publish v0.11.33 benchmark results ([a757b9c](https://github.com/stacksjs/dtsx/commit/a757b9c)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.34 ([e5a7313](https://github.com/stacksjs/dtsx/commit/e5a7313)) _(by Chris Breuer <chris@stacksjs.com>)_
- **benchmark**: time the SDK on its native engine and say so ([128fdd3](https://github.com/stacksjs/dtsx/commit/128fdd3)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.32...v0.11.33)

## 🐛 Bug Fixes

- **benchmark**: lint-clean generated markdown and matching compile flags ([fb393ec](https://github.com/stacksjs/dtsx/commit/fb393ec)) _(by Chris Breuer <chris@stacksjs.com>)_
- **benchmark**: measure every tool fairly and publish results with the machine ([d7c518f](https://github.com/stacksjs/dtsx/commit/d7c518f)) _(by Chris Breuer <chris@stacksjs.com>)_
- publish qualified native assets before registry delivery ([3f52271](https://github.com/stacksjs/dtsx/commit/3f52271)) _(by Chris Breuer <chris@stacksjs.com>)_
- resume immutable registry publication and retain native artifacts ([78cac5e](https://github.com/stacksjs/dtsx/commit/78cac5e)) _(by Chris Breuer <chris@stacksjs.com>)_
- expose existing npm fallback credentials to releases ([2322918](https://github.com/stacksjs/dtsx/commit/2322918)) _(by Chris Breuer <chris@stacksjs.com>)_

## ⚡ Performance Improvements

- **dtsx**: sequential project emission below 32 MB and leaner CLI startup ([5930569](https://github.com/stacksjs/dtsx/commit/5930569)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: table-driven candidate scan and reusable FFI out-parameters ([30f96f5](https://github.com/stacksjs/dtsx/commit/30f96f5)) _(by Chris Breuer <chris@stacksjs.com>)_
- **dtsx**: share whole-source tokens and skip unqueried reference work ([e853450](https://github.com/stacksjs/dtsx/commit/e853450)) _(by Chris Breuer <chris@stacksjs.com>)_
- **zig-dtsx**: stop re-lexing whole sources and hashing every identifier ([cbb6526](https://github.com/stacksjs/dtsx/commit/cbb6526)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.33 ([71b3f71](https://github.com/stacksjs/dtsx/commit/71b3f71)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.30...v0.11.31)

## ✅ Tests

- require the current immutable Pantry release contract ([ece8b6e](https://github.com/stacksjs/dtsx/commit/ece8b6e)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.31 ([fbeb999](https://github.com/stacksjs/dtsx/commit/fbeb999)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.29...v0.11.30)

## 🐛 Bug Fixes

- **release**: build complete licensed workspace payloads ([b23a5c3](https://github.com/stacksjs/dtsx/commit/b23a5c3)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.30 ([9dc4503](https://github.com/stacksjs/dtsx/commit/9dc4503)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.28...v0.11.29)

## 🐛 Bug Fixes

- preserve callable return types for callback factories ([edc9cb5](https://github.com/stacksjs/dtsx/commit/edc9cb5)) _(by Chris Breuer <chris@stacksjs.com>)_

## 🔧 Chores

- release v0.11.29 ([e46f374](https://github.com/stacksjs/dtsx/commit/e46f374)) _(by Chris Breuer <chris@stacksjs.com>)_

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.27...v0.11.28)

## 🐛 Bug Fixes

- preserve retained declaration imports and overload signatures ([bf2430d](https://github.com/stacksjs/dtsx/commit/bf2430d)) _(by Chris <chris@stacksjs.com>)_ ([#3137](https://github.com/stacksjs/dtsx/issues/3137))

## 🔧 Chores

- release v0.11.28 ([5e63dbe](https://github.com/stacksjs/dtsx/commit/5e63dbe)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.26...v0.11.27)

## 🐛 Bug Fixes

- retain imports used by emitted local interfaces ([ffed122](https://github.com/stacksjs/dtsx/commit/ffed122)) _(by Chris <chris@stacksjs.com>)_ ([#3137](https://github.com/stacksjs/dtsx/issues/3137))

## 🔧 Chores

- release v0.11.27 ([491f7cf](https://github.com/stacksjs/dtsx/commit/491f7cf)) _(by Chris <chris@stacksjs.com>)_

## Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.25...v0.11.26)

## 🐛 Bug Fixes

- keep native benchmarks out of consumer dependencies ([b913675](https://github.com/stacksjs/dtsx/commit/b913675)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3136](https://github.com/stacksjs/dtsx/issues/3136))
- align native package types with shipped source ([4b8713f](https://github.com/stacksjs/dtsx/commit/4b8713f)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3136](https://github.com/stacksjs/dtsx/issues/3136))

## 🔧 Chores

- release v0.11.26 ([f51096f](https://github.com/stacksjs/dtsx/commit/f51096f)) _(by Chris Breuer <chris@stacksjs.com>)_
- require qualified release recovery tooling ([e4bb7f4](https://github.com/stacksjs/dtsx/commit/e4bb7f4)) _(by Chris Breuer <chris@stacksjs.com>)_ ([#3136](https://github.com/stacksjs/dtsx/issues/3136), [stacksjs/bumpx#2018](https://github.com/stacksjs/bumpx/issues/2018))

## Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.24...v0.11.25)

### 🐛 Bug Fixes

- preserve class members after private methods ([b163cc4](https://github.com/stacksjs/dtsx/commit/b163cc4)) _(by Chris Breuer <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.25 ([47ae3d4](https://github.com/stacksjs/dtsx/commit/47ae3d4)) _(by Chris Breuer <chris@stacksjs.com>)_

### Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.23...v0.11.24)

### 🐛 Bug Fixes

- **declarations**: emit package-local aliases portably ([f9c34c2](https://github.com/stacksjs/dtsx/commit/f9c34c2)) _(by Chris Breuer <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.24 ([8de58a0](https://github.com/stacksjs/dtsx/commit/8de58a0)) _(by Chris Breuer <chris@stacksjs.com>)_

### Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.22...v0.11.23)

### 🐛 Bug Fixes

- **declarations**: handle const assertions before satisfies constraints ([35daea7](https://github.com/stacksjs/dtsx/commit/35daea7)) _(by Chris Breuer <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.23 ([1425524](https://github.com/stacksjs/dtsx/commit/1425524)) _(by Chris Breuer <chris@stacksjs.com>)_

### Contributors

- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.21...v0.11.22)

### 🐛 Bug Fixes

- **declarations**: preserve embedded source text safely ([316304e](https://github.com/stacksjs/dtsx/commit/316304e)) _(by Chris Breuer <chris@stacksjs.com>)_
- **workspace**: parse project references as JSONC ([4620570](https://github.com/stacksjs/dtsx/commit/4620570)) _(by Chris <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.22 ([b2ea9bf](https://github.com/stacksjs/dtsx/commit/b2ea9bf)) _(by Chris Breuer <chris@stacksjs.com>)_

### Contributors

- _Chris <chris@stacksjs.com>_
- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.20...v0.11.21)

### 🐛 Bug Fixes

- **dtsx**: canonicalize directory re-export identities ([55cac45](https://github.com/stacksjs/dtsx/commit/55cac45)) _(by Chris <chris@stacksjs.com>)_
- preserve exports after trailing comments ([5c6fc6d](https://github.com/stacksjs/dtsx/commit/5c6fc6d)) _(by Chris Breuer <chris@stacksjs.com>)_
- **build**: build private Vite integration as a library ([8b1d2f6](https://github.com/stacksjs/dtsx/commit/8b1d2f6)) _(by Chris <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.21 ([bce6630](https://github.com/stacksjs/dtsx/commit/bce6630)) _(by Chris <chris@stacksjs.com>)_

### 📄 Miscellaneous

- Merge remote-tracking branch 'origin/main' into codex/settlers-windows-path-identity ([4713f76](https://github.com/stacksjs/dtsx/commit/4713f76)) _(by Chris <chris@stacksjs.com>)_

### Contributors

- _Chris <chris@stacksjs.com>_
- _Chris Breuer <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.19...v0.11.20)

### 🐛 Bug Fixes

- **dtsx**: normalize source paths before output collision checks ([8015ac1](https://github.com/stacksjs/dtsx/commit/8015ac1)) _(by Chris <chris@stacksjs.com>)_

### 🧹 Chores

- release v0.11.20 ([f419e23](https://github.com/stacksjs/dtsx/commit/f419e23)) _(by Chris <chris@stacksjs.com>)_

### Contributors

- _Chris <chris@stacksjs.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.18...v0.11.19)

### 🐛 Bug Fixes

- method signatures that do not parse, and unannotated methods typed void ([dbd0a00](https://github.com/stacksjs/dtsx/commit/dbd0a00)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.19 ([e77d4fe](https://github.com/stacksjs/dtsx/commit/e77d4fe)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.17...v0.11.18)

### 🐛 Bug Fixes

- stop declaring documented objects as {} and unannotated functions as void ([a4429fd](https://github.com/stacksjs/dtsx/commit/a4429fd)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.18 ([b5fc879](https://github.com/stacksjs/dtsx/commit/b5fc879)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.16...v0.11.17)

### 🐛 Bug Fixes

- **extractor**: stop namespace members at the closing brace ([3a33b69](https://github.com/stacksjs/dtsx/commit/3a33b69)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.17 ([c16740a](https://github.com/stacksjs/dtsx/commit/c16740a)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.15...v0.11.16)

### 🐛 Bug Fixes

- **bundle**: link re-exports instead of dropping them ([a3f5ef8](https://github.com/stacksjs/dtsx/commit/a3f5ef8)) _(by Chris <chrisbreuer93@gmail.com>)_
- **extractor**: remove the compiler-API modules TypeScript 7 cannot load ([dccb82b](https://github.com/stacksjs/dtsx/commit/dccb82b)) _(by Chris <chrisbreuer93@gmail.com>)_
- **emit**: drop parameter initializers and keep object-type members separated ([ba82f26](https://github.com/stacksjs/dtsx/commit/ba82f26)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: keep the space before extends in declare-module interfaces ([cbc3b6a](https://github.com/stacksjs/dtsx/commit/cbc3b6a)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.16 ([b902dff](https://github.com/stacksjs/dtsx/commit/b902dff)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.14...v0.11.15)

### 🐛 Bug Fixes

- **zig**: parameter properties with comments, defaults and arrow types ([484fe17](https://github.com/stacksjs/dtsx/commit/484fe17)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.15 ([98340cf](https://github.com/stacksjs/dtsx/commit/98340cf)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.13...v0.11.14)

### 🐛 Bug Fixes

- **extractor**: emit commented and defaulted parameter properties correctly ([c5cc8a6](https://github.com/stacksjs/dtsx/commit/c5cc8a6)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.14 ([f77b12c](https://github.com/stacksjs/dtsx/commit/f77b12c)) _(by Chris <chrisbreuer93@gmail.com>)_
- run @stacksjs/logsmith, not the unrelated npm 'logsmith' ([0786971](https://github.com/stacksjs/dtsx/commit/0786971)) _(by Chris <chrisbreuer93@gmail.com>)_
- release through @stacksjs/bumpx, not the unrelated npm 'bumpx' ([f531b01](https://github.com/stacksjs/dtsx/commit/f531b01)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.12...v0.11.13)

### 🐛 Bug Fixes

- **extractor**: stop an unbalanced `<` swallowing the rest of the file ([1ad3bfa](https://github.com/stacksjs/dtsx/commit/1ad3bfa)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.13 ([3829883](https://github.com/stacksjs/dtsx/commit/3829883)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.11...v0.11.12)

### 🐛 Bug Fixes

- **emit**: an import-attributes clause fell back to the object wrapper ([5be9618](https://github.com/stacksjs/dtsx/commit/5be9618)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.12 ([c55e52c](https://github.com/stacksjs/dtsx/commit/c55e52c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **generator**: drop a call-site comment the function already carries ([6e7e324](https://github.com/stacksjs/dtsx/commit/6e7e324)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.10...v0.11.11)

### 🐛 Bug Fixes

- **cli**: several entrypoints could not be passed, and a miss exited 0 ([f23e59f](https://github.com/stacksjs/dtsx/commit/f23e59f)) _(by Chris <chrisbreuer93@gmail.com>)_
- **emit**: a wrapped export clause separated specifiers with semicolons ([0c19a9e](https://github.com/stacksjs/dtsx/commit/0c19a9e)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.11 ([649f19c](https://github.com/stacksjs/dtsx/commit/649f19c)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.9...v0.11.10)

### 🐛 Bug Fixes

- **scanner**: end a type alias at the newline that ends it ([ca5612f](https://github.com/stacksjs/dtsx/commit/ca5612f)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.10 ([04343d0](https://github.com/stacksjs/dtsx/commit/04343d0)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.8...v0.11.9)

### 🐛 Bug Fixes

- **scanner**: end an initializer at the newline that ends it ([6ff9d6e](https://github.com/stacksjs/dtsx/commit/6ff9d6e)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.9 ([686a400](https://github.com/stacksjs/dtsx/commit/686a400)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.7...v0.11.8)

### 🐛 Bug Fixes

- **scanner**: end a type annotation at the newline that ends it ([8a09456](https://github.com/stacksjs/dtsx/commit/8a09456)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.8 ([355dd7d](https://github.com/stacksjs/dtsx/commit/355dd7d)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.6...v0.11.7)

### 🐛 Bug Fixes

- **extractor**: stop emitting the generator asterisk in declarations ([88366c5](https://github.com/stacksjs/dtsx/commit/88366c5)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.7 ([519fe96](https://github.com/stacksjs/dtsx/commit/519fe96)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.5...v0.11.6)

### 🐛 Bug Fixes

- **scanner**: read a regex as a regex when a comment precedes it ([fc699f8](https://github.com/stacksjs/dtsx/commit/fc699f8)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.6 ([c0d6455](https://github.com/stacksjs/dtsx/commit/c0d6455)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.4...v0.11.5)

### 🧪 Tests

- **inference**: a generic call must not collapse to boolean ([2689d48](https://github.com/stacksjs/dtsx/commit/2689d48)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.5 ([ff7f44a](https://github.com/stacksjs/dtsx/commit/ff7f44a)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.3...v0.11.4)

### 🐛 Bug Fixes

- **test**: type-check the output without needing Node installed ([12231d3](https://github.com/stacksjs/dtsx/commit/12231d3)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.4 ([12afc58](https://github.com/stacksjs/dtsx/commit/12afc58)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.2...v0.11.3)

### 🚀 Features

- catch declarations that reference types they never define ([9adde7f](https://github.com/stacksjs/dtsx/commit/9adde7f)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- **inference**: don't read a paren inside type arguments as an arrow function ([86c8858](https://github.com/stacksjs/dtsx/commit/86c8858)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.11.3 ([a110357](https://github.com/stacksjs/dtsx/commit/a110357)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.1...v0.11.2)

### 🚀 Features

- **generator**: discover stx component sources ([18ade38](https://github.com/stacksjs/dtsx/commit/18ade38)) _(by Chris <chrisbreuer93@gmail.com>)_
- **stx**: generate component declarations ([8d19443](https://github.com/stacksjs/dtsx/commit/8d19443)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- **generator**: emit valid default declarations ([070dc24](https://github.com/stacksjs/dtsx/commit/070dc24)) _(by Chris <chrisbreuer93@gmail.com>)_
- **isolated**: retain complex JSX scan boundaries ([ec11d48](https://github.com/stacksjs/dtsx/commit/ec11d48)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: balance jsx initializer syntax ([3c5e4a5](https://github.com/stacksjs/dtsx/commit/3c5e4a5)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: harden jsx expression boundaries ([5fa7599](https://github.com/stacksjs/dtsx/commit/5fa7599)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: narrow wrapper dependency inference ([5d8fc55](https://github.com/stacksjs/dtsx/commit/5d8fc55)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: support component wrapper patterns ([38150d7](https://github.com/stacksjs/dtsx/commit/38150d7)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: scan jsx component initializers ([6901cac](https://github.com/stacksjs/dtsx/commit/6901cac)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: preserve wrapped component types ([2856c9c](https://github.com/stacksjs/dtsx/commit/2856c9c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **react**: infer jsx component returns ([d47aaa6](https://github.com/stacksjs/dtsx/commit/d47aaa6)) _(by Chris <chrisbreuer93@gmail.com>)_

### ⚡ Performance Improvements

- **isolated**: skip annotated single-line literals ([ab657d5](https://github.com/stacksjs/dtsx/commit/ab657d5)) _(by Chris <chrisbreuer93@gmail.com>)_

### 📚 Documentation

- link the community as stacksjs.com/discord ([d2bf3c1](https://github.com/stacksjs/dtsx/commit/d2bf3c1)) _(by Chris <chrisbreuer93@gmail.com>)_
- **stx**: document component declarations ([51594bd](https://github.com/stacksjs/dtsx/commit/51594bd)) _(by Chris <chrisbreuer93@gmail.com>)_
- **cli**: label command output fences ([aee2894](https://github.com/stacksjs/dtsx/commit/aee2894)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧪 Tests

- **generator**: cover annotated default export records ([bcca75a](https://github.com/stacksjs/dtsx/commit/bcca75a)) _(by Chris <chrisbreuer93@gmail.com>)_
- **stx**: cover component declaration syntax ([3e0729c](https://github.com/stacksjs/dtsx/commit/3e0729c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **vue**: follow renamed burn fixture ([ef79503](https://github.com/stacksjs/dtsx/commit/ef79503)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🤖 Continuous Integration

- **benchmark**: report isolated mode speedup ([edeb9ac](https://github.com/stacksjs/dtsx/commit/edeb9ac)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.2 ([bd88ad7](https://github.com/stacksjs/dtsx/commit/bd88ad7)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a76b183](https://github.com/stacksjs/dtsx/commit/a76b183)) _(by Chris <chrisbreuer93@gmail.com>)_

### 📄 Miscellaneous

- Merge pull request #3106 from stacksjs/codex/isolated-mode-benchmarks ([be1c8c2](https://github.com/stacksjs/dtsx/commit/be1c8c2)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#3106](https://github.com/stacksjs/dtsx/issues/3106), [#3106](https://github.com/stacksjs/dtsx/issues/3106))
- Merge pull request #3105 from stacksjs/codex/stx-component-declarations ([30310cf](https://github.com/stacksjs/dtsx/commit/30310cf)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#3105](https://github.com/stacksjs/dtsx/issues/3105), [#3105](https://github.com/stacksjs/dtsx/issues/3105))
- Merge pull request #3104 from stacksjs/agent/react-component-declarations ([787d732](https://github.com/stacksjs/dtsx/commit/787d732)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#3104](https://github.com/stacksjs/dtsx/issues/3104), [#3104](https://github.com/stacksjs/dtsx/issues/3104))

### bench

- **isolated**: stabilize mode comparison workloads ([c1b2e49](https://github.com/stacksjs/dtsx/commit/c1b2e49)) _(by Chris <chrisbreuer93@gmail.com>)_
- **isolated**: compare generation paths ([1582d5e](https://github.com/stacksjs/dtsx/commit/1582d5e)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.11.0...v0.11.1)

### 🐛 Bug Fixes

- **vue**: keep collapsed props types valid when they contain comments ([60a11e5](https://github.com/stacksjs/dtsx/commit/60a11e5)) _(by Chris <chrisbreuer93@gmail.com>)_
- emit valid types for string-literal concatenations and numeric arithmetic ([1f1cc7e](https://github.com/stacksjs/dtsx/commit/1f1cc7e)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.1 ([446a4a3](https://github.com/stacksjs/dtsx/commit/446a4a3)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.9...v0.11.0)

### 🚀 Features

- generate declarations for Vue SFCs ([6c3a63c](https://github.com/stacksjs/dtsx/commit/6c3a63c)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- **bun-plugin**: clean each outdir only once per process ([c3f4e2d](https://github.com/stacksjs/dtsx/commit/c3f4e2d)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.11.0 ([3e5d383](https://github.com/stacksjs/dtsx/commit/3e5d383)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.8...v0.10.9)

### 🐛 Bug Fixes

- emit valid declarations for generic methods and heritage clauses ([0a0015f](https://github.com/stacksjs/dtsx/commit/0a0015f)) _(by Chris <chrisbreuer93@gmail.com>)_
- **sourcemap**: avoid false source map detection ([96bf4ca](https://github.com/stacksjs/dtsx/commit/96bf4ca)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.9 ([c7985f6](https://github.com/stacksjs/dtsx/commit/c7985f6)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: declare bun ^1.3.14 in deps.yaml ([c825db7](https://github.com/stacksjs/dtsx/commit/c825db7)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.7...v0.10.8)

### 🧹 Chores

- release v0.10.8 ([c535414](https://github.com/stacksjs/dtsx/commit/c535414)) _(by Chris <chrisbreuer93@gmail.com>)_
- **pkg**: add sideEffects:false to bun-plugin-dtsx (publint) ([6ee53dd](https://github.com/stacksjs/dtsx/commit/6ee53dd)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.6...v0.10.7)

### 🐛 Bug Fixes

- **zig**: infer arithmetic expression results ([7f1cd8c](https://github.com/stacksjs/dtsx/commit/7f1cd8c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: refine advanced expression inference ([fe339f6](https://github.com/stacksjs/dtsx/commit/fe339f6)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.7 ([f108995](https://github.com/stacksjs/dtsx/commit/f108995)) _(by Chris <chrisbreuer93@gmail.com>)_
- **pkg**: publint clean — sideEffects:false + executable bin shebang ([d538afb](https://github.com/stacksjs/dtsx/commit/d538afb)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([82059fe](https://github.com/stacksjs/dtsx/commit/82059fe)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.4...v0.10.5)

### 🐛 Bug Fixes

- **zig**: infer unary and access expressions ([46e0170](https://github.com/stacksjs/dtsx/commit/46e0170)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: emit every variable binding ([41e256c](https://github.com/stacksjs/dtsx/commit/41e256c)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧪 Tests

- **zig**: cover binding and expression inference ([d2d8ec7](https://github.com/stacksjs/dtsx/commit/d2d8ec7)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.5 ([1fb153f](https://github.com/stacksjs/dtsx/commit/1fb153f)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.3...v0.10.4)

### 🐛 Bug Fixes

- **zig**: remove unstable run arguments API ([298bb64](https://github.com/stacksjs/dtsx/commit/298bb64)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.4 ([77c6e1f](https://github.com/stacksjs/dtsx/commit/77c6e1f)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.2...v0.10.3)

### 🚀 Features

- **generator**: improve semantic declaration inference ([6d1600a](https://github.com/stacksjs/dtsx/commit/6d1600a)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- **scripts**: scope tests and releases ([5f3396c](https://github.com/stacksjs/dtsx/commit/5f3396c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: support current build runner ([5c44c21](https://github.com/stacksjs/dtsx/commit/5c44c21)) _(by Chris <chrisbreuer93@gmail.com>)_
- **inference**: handle runtime template expressions ([ee3fd28](https://github.com/stacksjs/dtsx/commit/ee3fd28)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: expand semantic type inference ([69e87f2](https://github.com/stacksjs/dtsx/commit/69e87f2)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: preserve class declaration semantics ([06d7b43](https://github.com/stacksjs/dtsx/commit/06d7b43)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: improve semantic declaration parity ([18ae89c](https://github.com/stacksjs/dtsx/commit/18ae89c)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: harden native memory boundaries ([7e3ba9d](https://github.com/stacksjs/dtsx/commit/7e3ba9d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: prefer local native builds ([0f57b9d](https://github.com/stacksjs/dtsx/commit/0f57b9d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **validation**: ignore non-code declaration text ([8776521](https://github.com/stacksjs/dtsx/commit/8776521)) _(by Chris <chrisbreuer93@gmail.com>)_
- **extractor**: retain inferred value dependencies ([486f656](https://github.com/stacksjs/dtsx/commit/486f656)) _(by Chris <chrisbreuer93@gmail.com>)_
- **inference**: handle semantic expression edge cases ([3b28768](https://github.com/stacksjs/dtsx/commit/3b28768)) _(by Chris <chrisbreuer93@gmail.com>)_
- **validation**: accept type-only module syntax ([60537a0](https://github.com/stacksjs/dtsx/commit/60537a0)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧪 Tests

- **zig**: cover expanded inference semantics ([8b56a2d](https://github.com/stacksjs/dtsx/commit/8b56a2d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: cover advanced inference parity ([40e1e0f](https://github.com/stacksjs/dtsx/commit/40e1e0f)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig**: cover native parity regressions ([be420a0](https://github.com/stacksjs/dtsx/commit/be420a0)) _(by Chris <chrisbreuer93@gmail.com>)_
- **inference**: cover semantic edge cases ([d82393d](https://github.com/stacksjs/dtsx/commit/d82393d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **generator**: cover declaration diagnostics ([c0e1aae](https://github.com/stacksjs/dtsx/commit/c0e1aae)) _(by Chris <chrisbreuer93@gmail.com>)_
- **generator**: validate issue 3093 with TypeScript ([42b054b](https://github.com/stacksjs/dtsx/commit/42b054b)) _(by Chris <chrisbreuer93@gmail.com>)_
- **plugin**: cover issue 3090 barrel builds ([82d8ab0](https://github.com/stacksjs/dtsx/commit/82d8ab0)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.3 ([d73c70b](https://github.com/stacksjs/dtsx/commit/d73c70b)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.10.0...v0.10.1)

### 🐛 Bug Fixes

- **zig**: preserve annotated declaration contracts ([59c1dde](https://github.com/stacksjs/dtsx/commit/59c1dde)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.1 ([e3cd9c9](https://github.com/stacksjs/dtsx/commit/e3cd9c9)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.35...v0.10.0)

### 🚀 Features

- **generator**: split isolated and semantic paths ([7541914](https://github.com/stacksjs/dtsx/commit/7541914)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- **generator**: apply output configuration ([5a1e3cc](https://github.com/stacksjs/dtsx/commit/5a1e3cc)) _(by Chris <chrisbreuer93@gmail.com>)_
- **config**: harden tsconfig resolution ([a57b747](https://github.com/stacksjs/dtsx/commit/a57b747)) _(by Chris <chrisbreuer93@gmail.com>)_
- harden declaration generation caches ([e13dcd8](https://github.com/stacksjs/dtsx/commit/e13dcd8)) _(by Chris <chrisbreuer93@gmail.com>)_
- **cache**: restore maps on cache hits ([4c0ca32](https://github.com/stacksjs/dtsx/commit/4c0ca32)) _(by Chris <chrisbreuer93@gmail.com>)_
- **cache**: track plugin output identity ([7090b96](https://github.com/stacksjs/dtsx/commit/7090b96)) _(by Chris <chrisbreuer93@gmail.com>)_
- **parallel**: forward declaration config ([7eaa5d0](https://github.com/stacksjs/dtsx/commit/7eaa5d0)) _(by Chris <chrisbreuer93@gmail.com>)_
- **config**: resolve isolated mode recursively ([2ce1269](https://github.com/stacksjs/dtsx/commit/2ce1269)) _(by Chris <chrisbreuer93@gmail.com>)_
- **inference**: preserve broad annotated contracts ([a881e33](https://github.com/stacksjs/dtsx/commit/a881e33)) _(by Chris <chrisbreuer93@gmail.com>)_
- **cache**: invalidate output-sensitive builds ([7133a98](https://github.com/stacksjs/dtsx/commit/7133a98)) _(by Chris <chrisbreuer93@gmail.com>)_

### 📚 Documentation

- **generator**: explain isolated fast path ([a84c51e](https://github.com/stacksjs/dtsx/commit/a84c51e)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.10.0 ([706dfca](https://github.com/stacksjs/dtsx/commit/706dfca)) _(by Chris <chrisbreuer93@gmail.com>)_
- **release**: add minor release command ([9b7bc39](https://github.com/stacksjs/dtsx/commit/9b7bc39)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.34...v0.9.35)

### 🐛 Bug Fixes

- **benchmark**: compare against TypeScript 7 CLI ([8304ed4](https://github.com/stacksjs/dtsx/commit/8304ed4)) _(by Chris <chrisbreuer93@gmail.com>)_
- **bun**: restore the dedicated plugin package ([37d58b2](https://github.com/stacksjs/dtsx/commit/37d58b2)) _(by Chris <chrisbreuer93@gmail.com>)_
- **zig-dtsx**: migrate sentinel allocation ([ae01902](https://github.com/stacksjs/dtsx/commit/ae01902)) _(by Chris <chrisbreuer93@gmail.com>)_
- **inference**: preserve inline object return types ([4bac8da](https://github.com/stacksjs/dtsx/commit/4bac8da)) _(by Chris <chrisbreuer93@gmail.com>)_

### ⚡ Performance Improvements

- **benchmark**: batch TypeScript project runs ([2fe9e76](https://github.com/stacksjs/dtsx/commit/2fe9e76)) _(by Chris <chrisbreuer93@gmail.com>)_

### ♻️ Code Refactoring

- **runtime**: standardize dtsx on TypeScript 7 ([e4a96ef](https://github.com/stacksjs/dtsx/commit/e4a96ef)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🤖 Continuous Integration

- **benchmark**: validate native emitter changes ([b513f75](https://github.com/stacksjs/dtsx/commit/b513f75)) _(by Chris <chrisbreuer93@gmail.com>)_
- align Zig with native emitter ([20471f6](https://github.com/stacksjs/dtsx/commit/20471f6)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.35 ([721ffbb](https://github.com/stacksjs/dtsx/commit/721ffbb)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.32...v0.9.33)

### 🤖 Continuous Integration

- **release**: use proven publish --npm --skip zig-dtsx for npm ([cba85b3](https://github.com/stacksjs/dtsx/commit/cba85b3)) _(by Chris <chrisbreuer93@gmail.com>)_
- **release**: publish JS plugins to npm via pantry npm:publish ([b624345](https://github.com/stacksjs/dtsx/commit/b624345)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.33 ([891080f](https://github.com/stacksjs/dtsx/commit/891080f)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.31...v0.9.32)

### 🐛 Bug Fixes

- **bun-plugin**: mirror Bun's common-ancestor output layout for declarations ([5ccdf6d](https://github.com/stacksjs/dtsx/commit/5ccdf6d)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.32 ([f25df94](https://github.com/stacksjs/dtsx/commit/f25df94)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.30...v0.9.31)

## 🤖 Continuous Integration

- **release**: publish to the Pantry registry instead of npm ([ee8c86e](https://github.com/stacksjs/dtsx/commit/ee8c86e)) _(by Chris <chrisbreuer93@gmail.com>)_

## 🧹 Chores

- release v0.9.31 ([6207233](https://github.com/stacksjs/dtsx/commit/6207233)) _(by Chris <chrisbreuer93@gmail.com>)_

## Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.29...v0.9.30)

## 🧹 Chores

- release v0.9.30 ([942c2a4](https://github.com/stacksjs/dtsx/commit/942c2a4)) _(by Chris <chrisbreuer93@gmail.com>)_

## Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.28...v0.9.29)

## 🚀 Features

- **zig-dtsx**: add native-Zig API root and publish as unscoped zig-dtsx ([7b545c5](https://github.com/stacksjs/dtsx/commit/7b545c5)) _(by Chris <chrisbreuer93@gmail.com>)_

## 🧹 Chores

- release v0.9.29 ([6ce96d8](https://github.com/stacksjs/dtsx/commit/6ce96d8)) _(by Chris <chrisbreuer93@gmail.com>)_

## Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.27...v0.9.28)

### 🐛 Bug Fixes

- **scanner**: narrow `as const` class properties to their literal type ([3129f88](https://github.com/stacksjs/dtsx/commit/3129f88)) _(by Chris <chrisbreuer93@gmail.com>)_
- **scripts**: stop double-generating CHANGELOG on release ([7f56a6c](https://github.com/stacksjs/dtsx/commit/7f56a6c)) _(by Glenn Michael Torregosa <gtorregosa@gmail.com>)_

### 🤖 Continuous Integration

- **buddy-bot**: add daily cleanup cron to workflow ([5f27f58](https://github.com/stacksjs/dtsx/commit/5f27f58)) _(by Glenn Michael Torregosa <gtorregosa@gmail.com>)_
- **buddy-bot**: regenerate workflow from current template ([035a09e](https://github.com/stacksjs/dtsx/commit/035a09e)) _(by Glenn Michael Torregosa <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.28 ([0d46a36](https://github.com/stacksjs/dtsx/commit/0d46a36)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _Glenn Michael Torregosa <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.26...v0.9.27)

### 🚀 Features

- **zig-dtsx**: vendor prebuilt FFI libraries into npm tarball ([222fbbe](https://github.com/stacksjs/dtsx/commit/222fbbe)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.27 ([1a97a75](https://github.com/stacksjs/dtsx/commit/1a97a75)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.26...HEAD)

### 🚀 Features

- **zig-dtsx**: vendor prebuilt FFI libraries into npm tarball ([222fbbe](https://github.com/stacksjs/dtsx/commit/222fbbe)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.25...v0.9.26)

### 🚀 Features

- **zig-dtsx**: ship cross-platform CLI + FFI library prebuilts ([97ad78c](https://github.com/stacksjs/dtsx/commit/97ad78c)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.26 ([6828752](https://github.com/stacksjs/dtsx/commit/6828752)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### ⏪ Reverts

- **zig-dtsx**: drop fetch-prebuilt postinstall ([23d1d16](https://github.com/stacksjs/dtsx/commit/23d1d16)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.25...HEAD)

### 🚀 Features

- **zig-dtsx**: ship cross-platform CLI + FFI library prebuilts ([97ad78c](https://github.com/stacksjs/dtsx/commit/97ad78c)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### ⏪ Reverts

- **zig-dtsx**: drop fetch-prebuilt postinstall ([23d1d16](https://github.com/stacksjs/dtsx/commit/23d1d16)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.24...v0.9.25)

### 🐛 Bug Fixes

- **dtsx**: skip non-source import targets ([fa4187d](https://github.com/stacksjs/dtsx/commit/fa4187d)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.25 ([eb80b58](https://github.com/stacksjs/dtsx/commit/eb80b58)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.24...HEAD)

### 🐛 Bug Fixes

- **dtsx**: skip non-source import targets ([fa4187d](https://github.com/stacksjs/dtsx/commit/fa4187d)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.23...v0.9.24)

### 🐛 Bug Fixes

- **dtsx**: preserve object property comments ([13d3704](https://github.com/stacksjs/dtsx/commit/13d3704)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.24 ([3767e0f](https://github.com/stacksjs/dtsx/commit/3767e0f)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.23...HEAD)

### 🐛 Bug Fixes

- **dtsx**: preserve object property comments ([13d3704](https://github.com/stacksjs/dtsx/commit/13d3704)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.22...v0.9.23)

### 🐛 Bug Fixes

- ignore imports inside template literals ([a6b51bf](https://github.com/stacksjs/dtsx/commit/a6b51bf)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.23 ([6fba203](https://github.com/stacksjs/dtsx/commit/6fba203)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.22...HEAD)

### 🐛 Bug Fixes

- ignore imports inside template literals ([a6b51bf](https://github.com/stacksjs/dtsx/commit/a6b51bf)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.21...v0.9.22)

### 🐛 Bug Fixes

- clean stale declaration outputs ([67d7da2](https://github.com/stacksjs/dtsx/commit/67d7da2)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.22 ([0affa9d](https://github.com/stacksjs/dtsx/commit/0affa9d)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.21...HEAD)

### 🐛 Bug Fixes

- clean stale declaration outputs ([67d7da2](https://github.com/stacksjs/dtsx/commit/67d7da2)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.20...v0.9.21)

### 🐛 Bug Fixes

- rewrite emitted declaration specifiers ([562937a](https://github.com/stacksjs/dtsx/commit/562937a)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.21 ([9048e79](https://github.com/stacksjs/dtsx/commit/9048e79)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.20...HEAD)

### 🐛 Bug Fixes

- rewrite emitted declaration specifiers ([562937a](https://github.com/stacksjs/dtsx/commit/562937a)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.19...v0.9.20)

### 🐛 Bug Fixes

- **zig-dtsx**: preserve `default` keyword on default-exported functions ([34d2556](https://github.com/stacksjs/dtsx/commit/34d2556)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **type-inference**: preserve async method shorthand and generic-typed return values ([3dcbfef](https://github.com/stacksjs/dtsx/commit/3dcbfef)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **scanner**: regex literal inside template substitution swallows code ([254ec32](https://github.com/stacksjs/dtsx/commit/254ec32)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.20 ([a438cce](https://github.com/stacksjs/dtsx/commit/a438cce)) _(by Chris <chrisbreuer93@gmail.com>)_
- **ci**: bump actions/checkout to v6, actions/cache to v5 ([f655ee2](https://github.com/stacksjs/dtsx/commit/f655ee2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eecb669](https://github.com/stacksjs/dtsx/commit/eecb669)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.19...HEAD)

### 🐛 Bug Fixes

- **zig-dtsx**: preserve `default` keyword on default-exported functions ([34d2556](https://github.com/stacksjs/dtsx/commit/34d2556)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **type-inference**: preserve async method shorthand and generic-typed return values ([3dcbfef](https://github.com/stacksjs/dtsx/commit/3dcbfef)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **scanner**: regex literal inside template substitution swallows code ([254ec32](https://github.com/stacksjs/dtsx/commit/254ec32)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- **ci**: bump actions/checkout to v6, actions/cache to v5 ([f655ee2](https://github.com/stacksjs/dtsx/commit/f655ee2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eecb669](https://github.com/stacksjs/dtsx/commit/eecb669)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.18...v0.9.19)

### 🐛 Bug Fixes

- **extractor**: preserve `default` qualifier on default exports ([618247b](https://github.com/stacksjs/dtsx/commit/618247b)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.19 ([fd7c302](https://github.com/stacksjs/dtsx/commit/fd7c302)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.18...HEAD)

### 🐛 Bug Fixes

- **extractor**: preserve `default` qualifier on default exports ([618247b](https://github.com/stacksjs/dtsx/commit/618247b)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

<<<<<<< Updated upstream
[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.17...v0.9.18)

### 🐛 Bug Fixes

- **scanner**: JSDoc apostrophe in destructured param emits malformed .d.ts ([eb331a0](https://github.com/stacksjs/dtsx/commit/eb331a0)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.18 ([37b1ffe](https://github.com/stacksjs/dtsx/commit/37b1ffe)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

=======
>>>>>>> Stashed changes
[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.17...HEAD)

### 🐛 Bug Fixes

<<<<<<< Updated upstream
- **scanner**: JSDoc apostrophe in destructured param emits malformed .d.ts ([eb331a0](https://github.com/stacksjs/dtsx/commit/eb331a0)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_
=======
- **extractor**: preserve `default` qualifier on default exports ([0dde350](https://github.com/stacksjs/dtsx/commit/0dde350)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
>>>>>>> Stashed changes

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.16...v0.9.17)

### 🐛 Bug Fixes

- **generator**: walk imports too when auto-including reachable files ([5a9a672](https://github.com/stacksjs/dtsx/commit/5a9a672)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧪 Tests

- **generator**: cover type-position import auto-include ([35a7ab7](https://github.com/stacksjs/dtsx/commit/35a7ab7)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.17 ([5d3a845](https://github.com/stacksjs/dtsx/commit/5d3a845)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.16...HEAD)

### 🐛 Bug Fixes

- **generator**: walk imports too when auto-including reachable files ([5a9a672](https://github.com/stacksjs/dtsx/commit/5a9a672)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧪 Tests

- **generator**: cover type-position import auto-include ([35a7ab7](https://github.com/stacksjs/dtsx/commit/35a7ab7)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.15...v0.9.16)

### ⚡ Performance Improvements

- **release**: drop dead compile:all + zip from prepublishOnly ([908b94a](https://github.com/stacksjs/dtsx/commit/908b94a)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.16 ([0f8a15a](https://github.com/stacksjs/dtsx/commit/0f8a15a)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.15...HEAD)

### ⚡ Performance Improvements

- **release**: drop dead compile:all + zip from prepublishOnly ([908b94a](https://github.com/stacksjs/dtsx/commit/908b94a)) _(by Chris <chrisbreuer93@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.14...v0.9.15)

### 🐛 Bug Fixes

- **scanner**: handle line comments inside inline object types ([c6f4558](https://github.com/stacksjs/dtsx/commit/c6f4558)) _(by Chris <chrisbreuer93@gmail.com>)_
- add setup-bun to publish-commit job ([45bddbc](https://github.com/stacksjs/dtsx/commit/45bddbc)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🤖 Continuous Integration

- drop redundant setup-bun (pantry installs bun via deps.yaml) ([a4420ea](https://github.com/stacksjs/dtsx/commit/a4420ea)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- release v0.9.15 ([acb83e4](https://github.com/stacksjs/dtsx/commit/acb83e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- refresh bun.lock and apply pickier --fix ([266b7b6](https://github.com/stacksjs/dtsx/commit/266b7b6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- refresh bun.lock ([0f29c70](https://github.com/stacksjs/dtsx/commit/0f29c70)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fresh install to pick up dtsx 0.9.14 and bunfig 0.15.9 ([97d2d9e](https://github.com/stacksjs/dtsx/commit/97d2d9e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.14 ([9d2f312](https://github.com/stacksjs/dtsx/commit/9d2f312)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4454a11](https://github.com/stacksjs/dtsx/commit/4454a11)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([93ca0e0](https://github.com/stacksjs/dtsx/commit/93ca0e0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1bd87c2](https://github.com/stacksjs/dtsx/commit/1bd87c2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f32bee](https://github.com/stacksjs/dtsx/commit/8f32bee)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([85e7846](https://github.com/stacksjs/dtsx/commit/85e7846)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.13...HEAD)

### 🐛 Bug Fixes

- **scanner**: handle line comments inside inline object types ([c6f4558](https://github.com/stacksjs/dtsx/commit/c6f4558)) _(by Chris <chrisbreuer93@gmail.com>)_
- add setup-bun to publish-commit job ([45bddbc](https://github.com/stacksjs/dtsx/commit/45bddbc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add missing createHash import from node:crypto ([63ee11a](https://github.com/stacksjs/dtsx/commit/63ee11a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add setup-bun step to release workflow ([04a5e5a](https://github.com/stacksjs/dtsx/commit/04a5e5a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- resolve lint errors ([922f6f3](https://github.com/stacksjs/dtsx/commit/922f6f3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- simplify zig comptime_match to fix Linux test failure ([43b3137](https://github.com/stacksjs/dtsx/commit/43b3137)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve remaining CI failures — zig cross-compile, lint, and test ([407681b](https://github.com/stacksjs/dtsx/commit/407681b)) _(by Chris <chrisbreuer93@gmail.com>)_
- pin zig version, fix lint errors in type-inference and comments ([78129a8](https://github.com/stacksjs/dtsx/commit/78129a8)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve CI failures — escape template literals in worker, restore zig/bun setup ([5b22ec8](https://github.com/stacksjs/dtsx/commit/5b22ec8)) _(by Chris <chrisbreuer93@gmail.com>)_
- avoid nested template literals in worker code string ([c91b18d](https://github.com/stacksjs/dtsx/commit/c91b18d)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### ⚡ Performance Improvements

- restore integer comparison in comptime_match for power-of-2 sizes ([70618f3](https://github.com/stacksjs/dtsx/commit/70618f3)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🤖 Continuous Integration

- drop redundant setup-bun (pantry installs bun via deps.yaml) ([a4420ea](https://github.com/stacksjs/dtsx/commit/a4420ea)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### 🧹 Chores

- refresh bun.lock and apply pickier --fix ([266b7b6](https://github.com/stacksjs/dtsx/commit/266b7b6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- refresh bun.lock ([0f29c70](https://github.com/stacksjs/dtsx/commit/0f29c70)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fresh install to pick up dtsx 0.9.14 and bunfig 0.15.9 ([97d2d9e](https://github.com/stacksjs/dtsx/commit/97d2d9e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.14 ([9d2f312](https://github.com/stacksjs/dtsx/commit/9d2f312)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4454a11](https://github.com/stacksjs/dtsx/commit/4454a11)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([93ca0e0](https://github.com/stacksjs/dtsx/commit/93ca0e0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1bd87c2](https://github.com/stacksjs/dtsx/commit/1bd87c2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f32bee](https://github.com/stacksjs/dtsx/commit/8f32bee)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([85e7846](https://github.com/stacksjs/dtsx/commit/85e7846)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7ef20b1](https://github.com/stacksjs/dtsx/commit/7ef20b1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([35c07e8](https://github.com/stacksjs/dtsx/commit/35c07e8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c4eeb1d](https://github.com/stacksjs/dtsx/commit/c4eeb1d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- migrate all CI commands from bun to pantry ([ea90445](https://github.com/stacksjs/dtsx/commit/ea90445)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([adaf137](https://github.com/stacksjs/dtsx/commit/adaf137)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5bb6274](https://github.com/stacksjs/dtsx/commit/5bb6274)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a985d21](https://github.com/stacksjs/dtsx/commit/a985d21)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([c217cb8](https://github.com/stacksjs/dtsx/commit/c217cb8)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b648ca2](https://github.com/stacksjs/dtsx/commit/b648ca2)) _(by Chris <chrisbreuer93@gmail.com>)_
- bump zig to 0.17.0-dev.56+a8226cd53 ([937b06a](https://github.com/stacksjs/dtsx/commit/937b06a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- gitignore pantry directory ([d8f537b](https://github.com/stacksjs/dtsx/commit/d8f537b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- minor updates ([b2a5d8f](https://github.com/stacksjs/dtsx/commit/b2a5d8f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint errors ([6fc1277](https://github.com/stacksjs/dtsx/commit/6fc1277)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- include md in pickier lint extensions ([4c94ce0](https://github.com/stacksjs/dtsx/commit/4c94ce0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency typescript to 6.0.2 (rebased) (#3082) ([d8e7a6c](https://github.com/stacksjs/dtsx/commit/d8e7a6c)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3082](https://github.com/stacksjs/dtsx/issues/3082), [#3082](https://github.com/stacksjs/dtsx/issues/3082))
- **deps**: update all non-major dependencies (rebased) (#3084) ([b2eb0ae](https://github.com/stacksjs/dtsx/commit/b2eb0ae)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3084](https://github.com/stacksjs/dtsx/issues/3084), [#3084](https://github.com/stacksjs/dtsx/issues/3084))
- update vscode config ([f5576c9](https://github.com/stacksjs/dtsx/commit/f5576c9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([861f367](https://github.com/stacksjs/dtsx/commit/861f367)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update vscode config ([4886956](https://github.com/stacksjs/dtsx/commit/4886956)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update zig to 0.16.0-dev.2962+08416b44f ([b181ec2](https://github.com/stacksjs/dtsx/commit/b181ec2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- repo cleanup and modernization ([0d9d105](https://github.com/stacksjs/dtsx/commit/0d9d105)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add git-hooks config ([e300500](https://github.com/stacksjs/dtsx/commit/e300500)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove redundant docs/.vitepress ([6cc7ba2](https://github.com/stacksjs/dtsx/commit/6cc7ba2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([34c3228](https://github.com/stacksjs/dtsx/commit/34c3228)) _(by Chris <chrisbreuer93@gmail.com>)_
- consolidate zig-test and zig-build into test job ([b631d2a](https://github.com/stacksjs/dtsx/commit/b631d2a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([00a51e4](https://github.com/stacksjs/dtsx/commit/00a51e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([17e1fcc](https://github.com/stacksjs/dtsx/commit/17e1fcc)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f12206e](https://github.com/stacksjs/dtsx/commit/f12206e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f747972](https://github.com/stacksjs/dtsx/commit/f747972)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([4b45292](https://github.com/stacksjs/dtsx/commit/4b45292)) _(by Chris <chrisbreuer93@gmail.com>)_
- use Pantry action for publish-commit and add job dependencies ([b4a3191](https://github.com/stacksjs/dtsx/commit/b4a3191)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (rebased) (#3075) ([a7fa3f0](https://github.com/stacksjs/dtsx/commit/a7fa3f0)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3075](https://github.com/stacksjs/dtsx/issues/3075), [#3075](https://github.com/stacksjs/dtsx/issues/3075))
- remove file ignores from pickier config ([ea355fc](https://github.com/stacksjs/dtsx/commit/ea355fc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([79a3d82](https://github.com/stacksjs/dtsx/commit/79a3d82)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([c5eac68](https://github.com/stacksjs/dtsx/commit/c5eac68)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove .pickierignore ([7c7ccb5](https://github.com/stacksjs/dtsx/commit/7c7ccb5)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- enrich CLAUDE.md with detailed project context from README ([623fee2](https://github.com/stacksjs/dtsx/commit/623fee2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update CLAUDE.md with project context and crosswind details ([d211b46](https://github.com/stacksjs/dtsx/commit/d211b46)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add proper claude code guidelines ([31611cc](https://github.com/stacksjs/dtsx/commit/31611cc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b65a005](https://github.com/stacksjs/dtsx/commit/b65a005)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- use pantry monorepo action instead of pantry-setup ([097bede](https://github.com/stacksjs/dtsx/commit/097bede)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- ignore claude config in linter ([1123fda](https://github.com/stacksjs/dtsx/commit/1123fda)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add claude code guidelines ([4606fd6](https://github.com/stacksjs/dtsx/commit/4606fd6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260311.1 (rebased) (#3074) ([10c1d21](https://github.com/stacksjs/dtsx/commit/10c1d21)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3074](https://github.com/stacksjs/dtsx/issues/3074), [#3074](https://github.com/stacksjs/dtsx/issues/3074))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260310.1 (#3073) ([e82ff05](https://github.com/stacksjs/dtsx/commit/e82ff05)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3073](https://github.com/stacksjs/dtsx/issues/3073), [#3073](https://github.com/stacksjs/dtsx/issues/3073))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260309.1 (rebased) (#3070) ([fd9b0fe](https://github.com/stacksjs/dtsx/commit/fd9b0fe)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3070](https://github.com/stacksjs/dtsx/issues/3070), [#3070](https://github.com/stacksjs/dtsx/issues/3070))
- **deps**: update all non-major dependencies (#3072) ([74d02f7](https://github.com/stacksjs/dtsx/commit/74d02f7)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3072](https://github.com/stacksjs/dtsx/issues/3072), [#3072](https://github.com/stacksjs/dtsx/issues/3072))
- **deps**: update all non-major dependencies (rebased) (#3067) ([34114db](https://github.com/stacksjs/dtsx/commit/34114db)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3067](https://github.com/stacksjs/dtsx/issues/3067), [#3067](https://github.com/stacksjs/dtsx/issues/3067))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260306.1 (rebased) (#3068) ([32d13ba](https://github.com/stacksjs/dtsx/commit/32d13ba)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3068](https://github.com/stacksjs/dtsx/issues/3068), [#3068](https://github.com/stacksjs/dtsx/issues/3068))
- **deps**: update dependency webpack to 5.105.4 (rebased) (#3069) ([481036f](https://github.com/stacksjs/dtsx/commit/481036f)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3069](https://github.com/stacksjs/dtsx/issues/3069), [#3069](https://github.com/stacksjs/dtsx/issues/3069))
- wip ([dfa9db7](https://github.com/stacksjs/dtsx/commit/dfa9db7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([688d9ab](https://github.com/stacksjs/dtsx/commit/688d9ab)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7b44069](https://github.com/stacksjs/dtsx/commit/7b44069)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbbfb9d](https://github.com/stacksjs/dtsx/commit/bbbfb9d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4e6af9c](https://github.com/stacksjs/dtsx/commit/4e6af9c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b38eedc](https://github.com/stacksjs/dtsx/commit/b38eedc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([03f6990](https://github.com/stacksjs/dtsx/commit/03f6990)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a7c5de9](https://github.com/stacksjs/dtsx/commit/a7c5de9)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.13...v0.9.14)

### 🐛 Bug Fixes

- add missing createHash import from node:crypto ([63ee11a](https://github.com/stacksjs/dtsx/commit/63ee11a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add setup-bun step to release workflow ([04a5e5a](https://github.com/stacksjs/dtsx/commit/04a5e5a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- resolve lint errors ([922f6f3](https://github.com/stacksjs/dtsx/commit/922f6f3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- simplify zig comptime_match to fix Linux test failure ([43b3137](https://github.com/stacksjs/dtsx/commit/43b3137)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve remaining CI failures — zig cross-compile, lint, and test ([407681b](https://github.com/stacksjs/dtsx/commit/407681b)) _(by Chris <chrisbreuer93@gmail.com>)_
- pin zig version, fix lint errors in type-inference and comments ([78129a8](https://github.com/stacksjs/dtsx/commit/78129a8)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve CI failures — escape template literals in worker, restore zig/bun setup ([5b22ec8](https://github.com/stacksjs/dtsx/commit/5b22ec8)) _(by Chris <chrisbreuer93@gmail.com>)_
- avoid nested template literals in worker code string ([c91b18d](https://github.com/stacksjs/dtsx/commit/c91b18d)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### ⚡ Performance Improvements

- restore integer comparison in comptime_match for power-of-2 sizes ([70618f3](https://github.com/stacksjs/dtsx/commit/70618f3)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.14 ([6fd1f1c](https://github.com/stacksjs/dtsx/commit/6fd1f1c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4454a11](https://github.com/stacksjs/dtsx/commit/4454a11)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([93ca0e0](https://github.com/stacksjs/dtsx/commit/93ca0e0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1bd87c2](https://github.com/stacksjs/dtsx/commit/1bd87c2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f32bee](https://github.com/stacksjs/dtsx/commit/8f32bee)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([85e7846](https://github.com/stacksjs/dtsx/commit/85e7846)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7ef20b1](https://github.com/stacksjs/dtsx/commit/7ef20b1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([35c07e8](https://github.com/stacksjs/dtsx/commit/35c07e8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c4eeb1d](https://github.com/stacksjs/dtsx/commit/c4eeb1d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- migrate all CI commands from bun to pantry ([ea90445](https://github.com/stacksjs/dtsx/commit/ea90445)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([adaf137](https://github.com/stacksjs/dtsx/commit/adaf137)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5bb6274](https://github.com/stacksjs/dtsx/commit/5bb6274)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a985d21](https://github.com/stacksjs/dtsx/commit/a985d21)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([c217cb8](https://github.com/stacksjs/dtsx/commit/c217cb8)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b648ca2](https://github.com/stacksjs/dtsx/commit/b648ca2)) _(by Chris <chrisbreuer93@gmail.com>)_
- bump zig to 0.17.0-dev.56+a8226cd53 ([937b06a](https://github.com/stacksjs/dtsx/commit/937b06a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- gitignore pantry directory ([d8f537b](https://github.com/stacksjs/dtsx/commit/d8f537b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- minor updates ([b2a5d8f](https://github.com/stacksjs/dtsx/commit/b2a5d8f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint errors ([6fc1277](https://github.com/stacksjs/dtsx/commit/6fc1277)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- include md in pickier lint extensions ([4c94ce0](https://github.com/stacksjs/dtsx/commit/4c94ce0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency typescript to 6.0.2 (rebased) (#3082) ([d8e7a6c](https://github.com/stacksjs/dtsx/commit/d8e7a6c)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3082](https://github.com/stacksjs/dtsx/issues/3082), [#3082](https://github.com/stacksjs/dtsx/issues/3082))
- **deps**: update all non-major dependencies (rebased) (#3084) ([b2eb0ae](https://github.com/stacksjs/dtsx/commit/b2eb0ae)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3084](https://github.com/stacksjs/dtsx/issues/3084), [#3084](https://github.com/stacksjs/dtsx/issues/3084))
- update vscode config ([f5576c9](https://github.com/stacksjs/dtsx/commit/f5576c9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([861f367](https://github.com/stacksjs/dtsx/commit/861f367)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update vscode config ([4886956](https://github.com/stacksjs/dtsx/commit/4886956)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update zig to 0.16.0-dev.2962+08416b44f ([b181ec2](https://github.com/stacksjs/dtsx/commit/b181ec2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- repo cleanup and modernization ([0d9d105](https://github.com/stacksjs/dtsx/commit/0d9d105)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add git-hooks config ([e300500](https://github.com/stacksjs/dtsx/commit/e300500)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove redundant docs/.vitepress ([6cc7ba2](https://github.com/stacksjs/dtsx/commit/6cc7ba2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([34c3228](https://github.com/stacksjs/dtsx/commit/34c3228)) _(by Chris <chrisbreuer93@gmail.com>)_
- consolidate zig-test and zig-build into test job ([b631d2a](https://github.com/stacksjs/dtsx/commit/b631d2a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([00a51e4](https://github.com/stacksjs/dtsx/commit/00a51e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([17e1fcc](https://github.com/stacksjs/dtsx/commit/17e1fcc)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f12206e](https://github.com/stacksjs/dtsx/commit/f12206e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f747972](https://github.com/stacksjs/dtsx/commit/f747972)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([4b45292](https://github.com/stacksjs/dtsx/commit/4b45292)) _(by Chris <chrisbreuer93@gmail.com>)_
- use Pantry action for publish-commit and add job dependencies ([b4a3191](https://github.com/stacksjs/dtsx/commit/b4a3191)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (rebased) (#3075) ([a7fa3f0](https://github.com/stacksjs/dtsx/commit/a7fa3f0)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3075](https://github.com/stacksjs/dtsx/issues/3075), [#3075](https://github.com/stacksjs/dtsx/issues/3075))
- remove file ignores from pickier config ([ea355fc](https://github.com/stacksjs/dtsx/commit/ea355fc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([79a3d82](https://github.com/stacksjs/dtsx/commit/79a3d82)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([c5eac68](https://github.com/stacksjs/dtsx/commit/c5eac68)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove .pickierignore ([7c7ccb5](https://github.com/stacksjs/dtsx/commit/7c7ccb5)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- enrich CLAUDE.md with detailed project context from README ([623fee2](https://github.com/stacksjs/dtsx/commit/623fee2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update CLAUDE.md with project context and crosswind details ([d211b46](https://github.com/stacksjs/dtsx/commit/d211b46)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add proper claude code guidelines ([31611cc](https://github.com/stacksjs/dtsx/commit/31611cc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b65a005](https://github.com/stacksjs/dtsx/commit/b65a005)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- use pantry monorepo action instead of pantry-setup ([097bede](https://github.com/stacksjs/dtsx/commit/097bede)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- ignore claude config in linter ([1123fda](https://github.com/stacksjs/dtsx/commit/1123fda)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add claude code guidelines ([4606fd6](https://github.com/stacksjs/dtsx/commit/4606fd6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260311.1 (rebased) (#3074) ([10c1d21](https://github.com/stacksjs/dtsx/commit/10c1d21)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3074](https://github.com/stacksjs/dtsx/issues/3074), [#3074](https://github.com/stacksjs/dtsx/issues/3074))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260310.1 (#3073) ([e82ff05](https://github.com/stacksjs/dtsx/commit/e82ff05)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3073](https://github.com/stacksjs/dtsx/issues/3073), [#3073](https://github.com/stacksjs/dtsx/issues/3073))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260309.1 (rebased) (#3070) ([fd9b0fe](https://github.com/stacksjs/dtsx/commit/fd9b0fe)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3070](https://github.com/stacksjs/dtsx/issues/3070), [#3070](https://github.com/stacksjs/dtsx/issues/3070))
- **deps**: update all non-major dependencies (#3072) ([74d02f7](https://github.com/stacksjs/dtsx/commit/74d02f7)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3072](https://github.com/stacksjs/dtsx/issues/3072), [#3072](https://github.com/stacksjs/dtsx/issues/3072))
- **deps**: update all non-major dependencies (rebased) (#3067) ([34114db](https://github.com/stacksjs/dtsx/commit/34114db)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3067](https://github.com/stacksjs/dtsx/issues/3067), [#3067](https://github.com/stacksjs/dtsx/issues/3067))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260306.1 (rebased) (#3068) ([32d13ba](https://github.com/stacksjs/dtsx/commit/32d13ba)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3068](https://github.com/stacksjs/dtsx/issues/3068), [#3068](https://github.com/stacksjs/dtsx/issues/3068))
- **deps**: update dependency webpack to 5.105.4 (rebased) (#3069) ([481036f](https://github.com/stacksjs/dtsx/commit/481036f)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3069](https://github.com/stacksjs/dtsx/issues/3069), [#3069](https://github.com/stacksjs/dtsx/issues/3069))
- wip ([dfa9db7](https://github.com/stacksjs/dtsx/commit/dfa9db7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([688d9ab](https://github.com/stacksjs/dtsx/commit/688d9ab)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7b44069](https://github.com/stacksjs/dtsx/commit/7b44069)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbbfb9d](https://github.com/stacksjs/dtsx/commit/bbbfb9d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4e6af9c](https://github.com/stacksjs/dtsx/commit/4e6af9c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b38eedc](https://github.com/stacksjs/dtsx/commit/b38eedc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([03f6990](https://github.com/stacksjs/dtsx/commit/03f6990)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a7c5de9](https://github.com/stacksjs/dtsx/commit/a7c5de9)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.13...HEAD)

### 🐛 Bug Fixes

- add missing createHash import from node:crypto ([63ee11a](https://github.com/stacksjs/dtsx/commit/63ee11a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add setup-bun step to release workflow ([04a5e5a](https://github.com/stacksjs/dtsx/commit/04a5e5a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- resolve lint errors ([922f6f3](https://github.com/stacksjs/dtsx/commit/922f6f3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- simplify zig comptime_match to fix Linux test failure ([43b3137](https://github.com/stacksjs/dtsx/commit/43b3137)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve remaining CI failures — zig cross-compile, lint, and test ([407681b](https://github.com/stacksjs/dtsx/commit/407681b)) _(by Chris <chrisbreuer93@gmail.com>)_
- pin zig version, fix lint errors in type-inference and comments ([78129a8](https://github.com/stacksjs/dtsx/commit/78129a8)) _(by Chris <chrisbreuer93@gmail.com>)_
- resolve CI failures — escape template literals in worker, restore zig/bun setup ([5b22ec8](https://github.com/stacksjs/dtsx/commit/5b22ec8)) _(by Chris <chrisbreuer93@gmail.com>)_
- avoid nested template literals in worker code string ([c91b18d](https://github.com/stacksjs/dtsx/commit/c91b18d)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### ⚡ Performance Improvements

- restore integer comparison in comptime_match for power-of-2 sizes ([70618f3](https://github.com/stacksjs/dtsx/commit/70618f3)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- wip ([4454a11](https://github.com/stacksjs/dtsx/commit/4454a11)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([93ca0e0](https://github.com/stacksjs/dtsx/commit/93ca0e0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1bd87c2](https://github.com/stacksjs/dtsx/commit/1bd87c2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f32bee](https://github.com/stacksjs/dtsx/commit/8f32bee)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([85e7846](https://github.com/stacksjs/dtsx/commit/85e7846)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7ef20b1](https://github.com/stacksjs/dtsx/commit/7ef20b1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([35c07e8](https://github.com/stacksjs/dtsx/commit/35c07e8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c4eeb1d](https://github.com/stacksjs/dtsx/commit/c4eeb1d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- migrate all CI commands from bun to pantry ([ea90445](https://github.com/stacksjs/dtsx/commit/ea90445)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([adaf137](https://github.com/stacksjs/dtsx/commit/adaf137)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5bb6274](https://github.com/stacksjs/dtsx/commit/5bb6274)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a985d21](https://github.com/stacksjs/dtsx/commit/a985d21)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([c217cb8](https://github.com/stacksjs/dtsx/commit/c217cb8)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b648ca2](https://github.com/stacksjs/dtsx/commit/b648ca2)) _(by Chris <chrisbreuer93@gmail.com>)_
- bump zig to 0.17.0-dev.56+a8226cd53 ([937b06a](https://github.com/stacksjs/dtsx/commit/937b06a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- gitignore pantry directory ([d8f537b](https://github.com/stacksjs/dtsx/commit/d8f537b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- minor updates ([b2a5d8f](https://github.com/stacksjs/dtsx/commit/b2a5d8f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint errors ([6fc1277](https://github.com/stacksjs/dtsx/commit/6fc1277)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- include md in pickier lint extensions ([4c94ce0](https://github.com/stacksjs/dtsx/commit/4c94ce0)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency typescript to 6.0.2 (rebased) (#3082) ([d8e7a6c](https://github.com/stacksjs/dtsx/commit/d8e7a6c)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3082](https://github.com/stacksjs/dtsx/issues/3082), [#3082](https://github.com/stacksjs/dtsx/issues/3082))
- **deps**: update all non-major dependencies (rebased) (#3084) ([b2eb0ae](https://github.com/stacksjs/dtsx/commit/b2eb0ae)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3084](https://github.com/stacksjs/dtsx/issues/3084), [#3084](https://github.com/stacksjs/dtsx/issues/3084))
- update vscode config ([f5576c9](https://github.com/stacksjs/dtsx/commit/f5576c9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([861f367](https://github.com/stacksjs/dtsx/commit/861f367)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update vscode config ([4886956](https://github.com/stacksjs/dtsx/commit/4886956)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update zig to 0.16.0-dev.2962+08416b44f ([b181ec2](https://github.com/stacksjs/dtsx/commit/b181ec2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- repo cleanup and modernization ([0d9d105](https://github.com/stacksjs/dtsx/commit/0d9d105)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add git-hooks config ([e300500](https://github.com/stacksjs/dtsx/commit/e300500)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove redundant docs/.vitepress ([6cc7ba2](https://github.com/stacksjs/dtsx/commit/6cc7ba2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([34c3228](https://github.com/stacksjs/dtsx/commit/34c3228)) _(by Chris <chrisbreuer93@gmail.com>)_
- consolidate zig-test and zig-build into test job ([b631d2a](https://github.com/stacksjs/dtsx/commit/b631d2a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([00a51e4](https://github.com/stacksjs/dtsx/commit/00a51e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([17e1fcc](https://github.com/stacksjs/dtsx/commit/17e1fcc)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f12206e](https://github.com/stacksjs/dtsx/commit/f12206e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([f747972](https://github.com/stacksjs/dtsx/commit/f747972)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([4b45292](https://github.com/stacksjs/dtsx/commit/4b45292)) _(by Chris <chrisbreuer93@gmail.com>)_
- use Pantry action for publish-commit and add job dependencies ([b4a3191](https://github.com/stacksjs/dtsx/commit/b4a3191)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (rebased) (#3075) ([a7fa3f0](https://github.com/stacksjs/dtsx/commit/a7fa3f0)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3075](https://github.com/stacksjs/dtsx/issues/3075), [#3075](https://github.com/stacksjs/dtsx/issues/3075))
- remove file ignores from pickier config ([ea355fc](https://github.com/stacksjs/dtsx/commit/ea355fc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([79a3d82](https://github.com/stacksjs/dtsx/commit/79a3d82)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- fix lint warnings ([c5eac68](https://github.com/stacksjs/dtsx/commit/c5eac68)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- remove .pickierignore ([7c7ccb5](https://github.com/stacksjs/dtsx/commit/7c7ccb5)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- enrich CLAUDE.md with detailed project context from README ([623fee2](https://github.com/stacksjs/dtsx/commit/623fee2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update CLAUDE.md with project context and crosswind details ([d211b46](https://github.com/stacksjs/dtsx/commit/d211b46)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add proper claude code guidelines ([31611cc](https://github.com/stacksjs/dtsx/commit/31611cc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b65a005](https://github.com/stacksjs/dtsx/commit/b65a005)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- use pantry monorepo action instead of pantry-setup ([097bede](https://github.com/stacksjs/dtsx/commit/097bede)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- ignore claude config in linter ([1123fda](https://github.com/stacksjs/dtsx/commit/1123fda)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- add claude code guidelines ([4606fd6](https://github.com/stacksjs/dtsx/commit/4606fd6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260311.1 (rebased) (#3074) ([10c1d21](https://github.com/stacksjs/dtsx/commit/10c1d21)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3074](https://github.com/stacksjs/dtsx/issues/3074), [#3074](https://github.com/stacksjs/dtsx/issues/3074))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260310.1 (#3073) ([e82ff05](https://github.com/stacksjs/dtsx/commit/e82ff05)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3073](https://github.com/stacksjs/dtsx/issues/3073), [#3073](https://github.com/stacksjs/dtsx/issues/3073))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260309.1 (rebased) (#3070) ([fd9b0fe](https://github.com/stacksjs/dtsx/commit/fd9b0fe)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3070](https://github.com/stacksjs/dtsx/issues/3070), [#3070](https://github.com/stacksjs/dtsx/issues/3070))
- **deps**: update all non-major dependencies (#3072) ([74d02f7](https://github.com/stacksjs/dtsx/commit/74d02f7)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3072](https://github.com/stacksjs/dtsx/issues/3072), [#3072](https://github.com/stacksjs/dtsx/issues/3072))
- **deps**: update all non-major dependencies (rebased) (#3067) ([34114db](https://github.com/stacksjs/dtsx/commit/34114db)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3067](https://github.com/stacksjs/dtsx/issues/3067), [#3067](https://github.com/stacksjs/dtsx/issues/3067))
- **deps**: update dependency @typescript/native-preview to 7.0.0-dev.20260306.1 (rebased) (#3068) ([32d13ba](https://github.com/stacksjs/dtsx/commit/32d13ba)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3068](https://github.com/stacksjs/dtsx/issues/3068), [#3068](https://github.com/stacksjs/dtsx/issues/3068))
- **deps**: update dependency webpack to 5.105.4 (rebased) (#3069) ([481036f](https://github.com/stacksjs/dtsx/commit/481036f)) _(by [github-actions[bot] <41898282+github-actions[bot]@users.noreply.github.com>](https://github.com/github-actions[bot]))_ ([#3069](https://github.com/stacksjs/dtsx/issues/3069), [#3069](https://github.com/stacksjs/dtsx/issues/3069))
- wip ([dfa9db7](https://github.com/stacksjs/dtsx/commit/dfa9db7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([688d9ab](https://github.com/stacksjs/dtsx/commit/688d9ab)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7b44069](https://github.com/stacksjs/dtsx/commit/7b44069)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbbfb9d](https://github.com/stacksjs/dtsx/commit/bbbfb9d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4e6af9c](https://github.com/stacksjs/dtsx/commit/4e6af9c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b38eedc](https://github.com/stacksjs/dtsx/commit/b38eedc)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([03f6990](https://github.com/stacksjs/dtsx/commit/03f6990)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a7c5de9](https://github.com/stacksjs/dtsx/commit/a7c5de9)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.12...v0.9.13)

### 🧹 Chores

- release v0.9.13 ([0925560](https://github.com/stacksjs/dtsx/commit/0925560)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4b2dbbe](https://github.com/stacksjs/dtsx/commit/4b2dbbe)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([e9a7432](https://github.com/stacksjs/dtsx/commit/e9a7432)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bda0f38](https://github.com/stacksjs/dtsx/commit/bda0f38)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([526615b](https://github.com/stacksjs/dtsx/commit/526615b)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.12...HEAD)

### 🧹 Chores

- wip ([4b2dbbe](https://github.com/stacksjs/dtsx/commit/4b2dbbe)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([e9a7432](https://github.com/stacksjs/dtsx/commit/e9a7432)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bda0f38](https://github.com/stacksjs/dtsx/commit/bda0f38)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([526615b](https://github.com/stacksjs/dtsx/commit/526615b)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.11...v0.9.12)

### 🧹 Chores

- release v0.9.12 ([2dbed94](https://github.com/stacksjs/dtsx/commit/2dbed94)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a26228f](https://github.com/stacksjs/dtsx/commit/a26228f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([13de35b](https://github.com/stacksjs/dtsx/commit/13de35b)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.11...HEAD)

### 🧹 Chores

- wip ([a26228f](https://github.com/stacksjs/dtsx/commit/a26228f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([13de35b](https://github.com/stacksjs/dtsx/commit/13de35b)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.10...v0.9.11)

### 🧹 Chores

- release v0.9.11 ([a966381](https://github.com/stacksjs/dtsx/commit/a966381)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c654c27](https://github.com/stacksjs/dtsx/commit/c654c27)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.10...HEAD)

### 🧹 Chores

- wip ([c654c27](https://github.com/stacksjs/dtsx/commit/c654c27)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.9...v0.9.10)

### 🚀 Features

- add `zig-dtsx` ([74dd741](https://github.com/stacksjs/dtsx/commit/74dd741)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- make use of `defaultValue` ([d82e9f4](https://github.com/stacksjs/dtsx/commit/d82e9f4)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.10 ([0ebbc02](https://github.com/stacksjs/dtsx/commit/0ebbc02)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([137b971](https://github.com/stacksjs/dtsx/commit/137b971)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([25960e6](https://github.com/stacksjs/dtsx/commit/25960e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([dfbd566](https://github.com/stacksjs/dtsx/commit/dfbd566)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0d0d6e1](https://github.com/stacksjs/dtsx/commit/0d0d6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([54e1824](https://github.com/stacksjs/dtsx/commit/54e1824)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.10 ([1007b0d](https://github.com/stacksjs/dtsx/commit/1007b0d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2bd423e](https://github.com/stacksjs/dtsx/commit/2bd423e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2e1b981](https://github.com/stacksjs/dtsx/commit/2e1b981)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c2e95d](https://github.com/stacksjs/dtsx/commit/0c2e95d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9a3224](https://github.com/stacksjs/dtsx/commit/c9a3224)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([8a534e9](https://github.com/stacksjs/dtsx/commit/8a534e9)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a8d7823](https://github.com/stacksjs/dtsx/commit/a8d7823)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fbb60f7](https://github.com/stacksjs/dtsx/commit/fbb60f7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1ec2503](https://github.com/stacksjs/dtsx/commit/1ec2503)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b7a3df4](https://github.com/stacksjs/dtsx/commit/b7a3df4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6a47af8](https://github.com/stacksjs/dtsx/commit/6a47af8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#3028) ([e8ddc81](https://github.com/stacksjs/dtsx/commit/e8ddc81)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3028](https://github.com/stacksjs/dtsx/issues/3028), [#3028](https://github.com/stacksjs/dtsx/issues/3028))
- **deps**: update all non-major dependencies (#3027) ([8d370be](https://github.com/stacksjs/dtsx/commit/8d370be)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3027](https://github.com/stacksjs/dtsx/issues/3027), [#3027](https://github.com/stacksjs/dtsx/issues/3027))
- **deps**: update dependency vite to 7.3.1 (#2987) ([43bb541](https://github.com/stacksjs/dtsx/commit/43bb541)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2987](https://github.com/stacksjs/dtsx/issues/2987), [#2987](https://github.com/stacksjs/dtsx/issues/2987))
- several minor perf improvements ([a6b1afe](https://github.com/stacksjs/dtsx/commit/a6b1afe)) _(by Chris <chrisbreuer93@gmail.com>)_
- update deps ([6045f6d](https://github.com/stacksjs/dtsx/commit/6045f6d)) _(by Chris <chrisbreuer93@gmail.com>)_
- adjust cover image ([ba0690b](https://github.com/stacksjs/dtsx/commit/ba0690b)) _(by Chris <chrisbreuer93@gmail.com>)_
- minor config cleanup ([65eaae5](https://github.com/stacksjs/dtsx/commit/65eaae5)) _(by Chris <chrisbreuer93@gmail.com>)_
- several minor updates ([9bdfba1](https://github.com/stacksjs/dtsx/commit/9bdfba1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency tsup to 8.5.1 (#2986) ([1e8dd6e](https://github.com/stacksjs/dtsx/commit/1e8dd6e)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2986](https://github.com/stacksjs/dtsx/issues/2986), [#2986](https://github.com/stacksjs/dtsx/issues/2986))
- **deps**: update dependency dawidd6/action-download-artifact to v14 (#2985) ([9aa0554](https://github.com/stacksjs/dtsx/commit/9aa0554)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2985](https://github.com/stacksjs/dtsx/issues/2985), [#2985](https://github.com/stacksjs/dtsx/issues/2985))
- **deps**: update dependency actions/upload-artifact to v6.0.0 (#2984) ([72ca5a5](https://github.com/stacksjs/dtsx/commit/72ca5a5)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2984](https://github.com/stacksjs/dtsx/issues/2984), [#2984](https://github.com/stacksjs/dtsx/issues/2984))
- **deps**: update all non-major dependencies (#3023) ([46d523a](https://github.com/stacksjs/dtsx/commit/46d523a)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3023](https://github.com/stacksjs/dtsx/issues/3023), [#3023](https://github.com/stacksjs/dtsx/issues/3023))
- **deps**: update dependency actions/github-script to v8 (#2983) ([927d5bd](https://github.com/stacksjs/dtsx/commit/927d5bd)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2983](https://github.com/stacksjs/dtsx/issues/2983), [#2983](https://github.com/stacksjs/dtsx/issues/2983))
- **deps**: update dependency actions/cache to v5.0.3 (#2982) ([74ce6ad](https://github.com/stacksjs/dtsx/commit/74ce6ad)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2982](https://github.com/stacksjs/dtsx/issues/2982), [#2982](https://github.com/stacksjs/dtsx/issues/2982))
- wip ([07e668b](https://github.com/stacksjs/dtsx/commit/07e668b)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1b0eb12](https://github.com/stacksjs/dtsx/commit/1b0eb12)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([fbf60e4](https://github.com/stacksjs/dtsx/commit/fbf60e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([d83519d](https://github.com/stacksjs/dtsx/commit/d83519d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#3020) ([32682c4](https://github.com/stacksjs/dtsx/commit/32682c4)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3020](https://github.com/stacksjs/dtsx/issues/3020), [#3020](https://github.com/stacksjs/dtsx/issues/3020))
- wip ([e6d093c](https://github.com/stacksjs/dtsx/commit/e6d093c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f3f1b9](https://github.com/stacksjs/dtsx/commit/8f3f1b9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2924dde](https://github.com/stacksjs/dtsx/commit/2924dde)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([68f134c](https://github.com/stacksjs/dtsx/commit/68f134c)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([6b034a0](https://github.com/stacksjs/dtsx/commit/6b034a0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b2e4832](https://github.com/stacksjs/dtsx/commit/b2e4832)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a378623](https://github.com/stacksjs/dtsx/commit/a378623)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([231cf85](https://github.com/stacksjs/dtsx/commit/231cf85)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0f622a](https://github.com/stacksjs/dtsx/commit/b0f622a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([061d148](https://github.com/stacksjs/dtsx/commit/061d148)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([eff635d](https://github.com/stacksjs/dtsx/commit/eff635d)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1787a1c](https://github.com/stacksjs/dtsx/commit/1787a1c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([61a135f](https://github.com/stacksjs/dtsx/commit/61a135f)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([e53d611](https://github.com/stacksjs/dtsx/commit/e53d611)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([3e40db0](https://github.com/stacksjs/dtsx/commit/3e40db0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([899bcd8](https://github.com/stacksjs/dtsx/commit/899bcd8)) _(by Chris <chrisbreuer93@gmail.com>)_
- several improvements ([da82012](https://github.com/stacksjs/dtsx/commit/da82012)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([22a10ef](https://github.com/stacksjs/dtsx/commit/22a10ef)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0032a9](https://github.com/stacksjs/dtsx/commit/b0032a9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4acb43e](https://github.com/stacksjs/dtsx/commit/4acb43e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a3fba2a](https://github.com/stacksjs/dtsx/commit/a3fba2a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5c5d15d](https://github.com/stacksjs/dtsx/commit/5c5d15d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bd0fb7e](https://github.com/stacksjs/dtsx/commit/bd0fb7e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([99f7ed7](https://github.com/stacksjs/dtsx/commit/99f7ed7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c93c65](https://github.com/stacksjs/dtsx/commit/0c93c65)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([19d80b4](https://github.com/stacksjs/dtsx/commit/19d80b4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([63d4ee7](https://github.com/stacksjs/dtsx/commit/63d4ee7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([71b0ad4](https://github.com/stacksjs/dtsx/commit/71b0ad4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([62024d3](https://github.com/stacksjs/dtsx/commit/62024d3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9a34251](https://github.com/stacksjs/dtsx/commit/9a34251)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9e63aa8](https://github.com/stacksjs/dtsx/commit/9e63aa8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c15304](https://github.com/stacksjs/dtsx/commit/0c15304)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([255e913](https://github.com/stacksjs/dtsx/commit/255e913)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([feee6e6](https://github.com/stacksjs/dtsx/commit/feee6e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5a69ced](https://github.com/stacksjs/dtsx/commit/5a69ced)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([843b57d](https://github.com/stacksjs/dtsx/commit/843b57d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fcadf17](https://github.com/stacksjs/dtsx/commit/fcadf17)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f5a3a3e](https://github.com/stacksjs/dtsx/commit/f5a3a3e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5db57cd](https://github.com/stacksjs/dtsx/commit/5db57cd)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbfa6e1](https://github.com/stacksjs/dtsx/commit/bbfa6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([050c85d](https://github.com/stacksjs/dtsx/commit/050c85d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbc305b](https://github.com/stacksjs/dtsx/commit/cbc305b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([22325a6](https://github.com/stacksjs/dtsx/commit/22325a6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([55f8103](https://github.com/stacksjs/dtsx/commit/55f8103)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9be8df](https://github.com/stacksjs/dtsx/commit/c9be8df)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([df8c374](https://github.com/stacksjs/dtsx/commit/df8c374)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cfe4051](https://github.com/stacksjs/dtsx/commit/cfe4051)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([29c6bfb](https://github.com/stacksjs/dtsx/commit/29c6bfb)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c3168aa](https://github.com/stacksjs/dtsx/commit/c3168aa)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([33a566b](https://github.com/stacksjs/dtsx/commit/33a566b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6d726b3](https://github.com/stacksjs/dtsx/commit/6d726b3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fe5be15](https://github.com/stacksjs/dtsx/commit/fe5be15)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1afdea2](https://github.com/stacksjs/dtsx/commit/1afdea2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a0cccac](https://github.com/stacksjs/dtsx/commit/a0cccac)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba310da](https://github.com/stacksjs/dtsx/commit/ba310da)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f881469](https://github.com/stacksjs/dtsx/commit/f881469)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbcb9f8](https://github.com/stacksjs/dtsx/commit/cbcb9f8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eccd364](https://github.com/stacksjs/dtsx/commit/eccd364)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9c0f6d5](https://github.com/stacksjs/dtsx/commit/9c0f6d5)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([41110f5](https://github.com/stacksjs/dtsx/commit/41110f5)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#78) ([03f22ac](https://github.com/stacksjs/dtsx/commit/03f22ac)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#78](https://github.com/stacksjs/dtsx/issues/78), [#78](https://github.com/stacksjs/dtsx/issues/78))
- **deps**: update actions/checkout action to v6 (#82) ([835ffe0](https://github.com/stacksjs/dtsx/commit/835ffe0)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#82](https://github.com/stacksjs/dtsx/issues/82), [#82](https://github.com/stacksjs/dtsx/issues/82))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.9...HEAD)

### 🚀 Features

- add `zig-dtsx` ([74dd741](https://github.com/stacksjs/dtsx/commit/74dd741)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- make use of `defaultValue` ([d82e9f4](https://github.com/stacksjs/dtsx/commit/d82e9f4)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- wip ([137b971](https://github.com/stacksjs/dtsx/commit/137b971)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([25960e6](https://github.com/stacksjs/dtsx/commit/25960e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([dfbd566](https://github.com/stacksjs/dtsx/commit/dfbd566)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0d0d6e1](https://github.com/stacksjs/dtsx/commit/0d0d6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([54e1824](https://github.com/stacksjs/dtsx/commit/54e1824)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.10 ([1007b0d](https://github.com/stacksjs/dtsx/commit/1007b0d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2bd423e](https://github.com/stacksjs/dtsx/commit/2bd423e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2e1b981](https://github.com/stacksjs/dtsx/commit/2e1b981)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c2e95d](https://github.com/stacksjs/dtsx/commit/0c2e95d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9a3224](https://github.com/stacksjs/dtsx/commit/c9a3224)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([8a534e9](https://github.com/stacksjs/dtsx/commit/8a534e9)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a8d7823](https://github.com/stacksjs/dtsx/commit/a8d7823)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fbb60f7](https://github.com/stacksjs/dtsx/commit/fbb60f7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1ec2503](https://github.com/stacksjs/dtsx/commit/1ec2503)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b7a3df4](https://github.com/stacksjs/dtsx/commit/b7a3df4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6a47af8](https://github.com/stacksjs/dtsx/commit/6a47af8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#3028) ([e8ddc81](https://github.com/stacksjs/dtsx/commit/e8ddc81)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3028](https://github.com/stacksjs/dtsx/issues/3028), [#3028](https://github.com/stacksjs/dtsx/issues/3028))
- **deps**: update all non-major dependencies (#3027) ([8d370be](https://github.com/stacksjs/dtsx/commit/8d370be)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3027](https://github.com/stacksjs/dtsx/issues/3027), [#3027](https://github.com/stacksjs/dtsx/issues/3027))
- **deps**: update dependency vite to 7.3.1 (#2987) ([43bb541](https://github.com/stacksjs/dtsx/commit/43bb541)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2987](https://github.com/stacksjs/dtsx/issues/2987), [#2987](https://github.com/stacksjs/dtsx/issues/2987))
- several minor perf improvements ([a6b1afe](https://github.com/stacksjs/dtsx/commit/a6b1afe)) _(by Chris <chrisbreuer93@gmail.com>)_
- update deps ([6045f6d](https://github.com/stacksjs/dtsx/commit/6045f6d)) _(by Chris <chrisbreuer93@gmail.com>)_
- adjust cover image ([ba0690b](https://github.com/stacksjs/dtsx/commit/ba0690b)) _(by Chris <chrisbreuer93@gmail.com>)_
- minor config cleanup ([65eaae5](https://github.com/stacksjs/dtsx/commit/65eaae5)) _(by Chris <chrisbreuer93@gmail.com>)_
- several minor updates ([9bdfba1](https://github.com/stacksjs/dtsx/commit/9bdfba1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency tsup to 8.5.1 (#2986) ([1e8dd6e](https://github.com/stacksjs/dtsx/commit/1e8dd6e)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2986](https://github.com/stacksjs/dtsx/issues/2986), [#2986](https://github.com/stacksjs/dtsx/issues/2986))
- **deps**: update dependency dawidd6/action-download-artifact to v14 (#2985) ([9aa0554](https://github.com/stacksjs/dtsx/commit/9aa0554)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2985](https://github.com/stacksjs/dtsx/issues/2985), [#2985](https://github.com/stacksjs/dtsx/issues/2985))
- **deps**: update dependency actions/upload-artifact to v6.0.0 (#2984) ([72ca5a5](https://github.com/stacksjs/dtsx/commit/72ca5a5)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2984](https://github.com/stacksjs/dtsx/issues/2984), [#2984](https://github.com/stacksjs/dtsx/issues/2984))
- **deps**: update all non-major dependencies (#3023) ([46d523a](https://github.com/stacksjs/dtsx/commit/46d523a)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3023](https://github.com/stacksjs/dtsx/issues/3023), [#3023](https://github.com/stacksjs/dtsx/issues/3023))
- **deps**: update dependency actions/github-script to v8 (#2983) ([927d5bd](https://github.com/stacksjs/dtsx/commit/927d5bd)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2983](https://github.com/stacksjs/dtsx/issues/2983), [#2983](https://github.com/stacksjs/dtsx/issues/2983))
- **deps**: update dependency actions/cache to v5.0.3 (#2982) ([74ce6ad](https://github.com/stacksjs/dtsx/commit/74ce6ad)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2982](https://github.com/stacksjs/dtsx/issues/2982), [#2982](https://github.com/stacksjs/dtsx/issues/2982))
- wip ([07e668b](https://github.com/stacksjs/dtsx/commit/07e668b)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1b0eb12](https://github.com/stacksjs/dtsx/commit/1b0eb12)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([fbf60e4](https://github.com/stacksjs/dtsx/commit/fbf60e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([d83519d](https://github.com/stacksjs/dtsx/commit/d83519d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#3020) ([32682c4](https://github.com/stacksjs/dtsx/commit/32682c4)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3020](https://github.com/stacksjs/dtsx/issues/3020), [#3020](https://github.com/stacksjs/dtsx/issues/3020))
- wip ([e6d093c](https://github.com/stacksjs/dtsx/commit/e6d093c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f3f1b9](https://github.com/stacksjs/dtsx/commit/8f3f1b9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2924dde](https://github.com/stacksjs/dtsx/commit/2924dde)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([68f134c](https://github.com/stacksjs/dtsx/commit/68f134c)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([6b034a0](https://github.com/stacksjs/dtsx/commit/6b034a0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b2e4832](https://github.com/stacksjs/dtsx/commit/b2e4832)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a378623](https://github.com/stacksjs/dtsx/commit/a378623)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([231cf85](https://github.com/stacksjs/dtsx/commit/231cf85)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0f622a](https://github.com/stacksjs/dtsx/commit/b0f622a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([061d148](https://github.com/stacksjs/dtsx/commit/061d148)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([eff635d](https://github.com/stacksjs/dtsx/commit/eff635d)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1787a1c](https://github.com/stacksjs/dtsx/commit/1787a1c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([61a135f](https://github.com/stacksjs/dtsx/commit/61a135f)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([e53d611](https://github.com/stacksjs/dtsx/commit/e53d611)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([3e40db0](https://github.com/stacksjs/dtsx/commit/3e40db0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([899bcd8](https://github.com/stacksjs/dtsx/commit/899bcd8)) _(by Chris <chrisbreuer93@gmail.com>)_
- several improvements ([da82012](https://github.com/stacksjs/dtsx/commit/da82012)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([22a10ef](https://github.com/stacksjs/dtsx/commit/22a10ef)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0032a9](https://github.com/stacksjs/dtsx/commit/b0032a9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4acb43e](https://github.com/stacksjs/dtsx/commit/4acb43e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a3fba2a](https://github.com/stacksjs/dtsx/commit/a3fba2a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5c5d15d](https://github.com/stacksjs/dtsx/commit/5c5d15d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bd0fb7e](https://github.com/stacksjs/dtsx/commit/bd0fb7e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([99f7ed7](https://github.com/stacksjs/dtsx/commit/99f7ed7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c93c65](https://github.com/stacksjs/dtsx/commit/0c93c65)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([19d80b4](https://github.com/stacksjs/dtsx/commit/19d80b4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([63d4ee7](https://github.com/stacksjs/dtsx/commit/63d4ee7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([71b0ad4](https://github.com/stacksjs/dtsx/commit/71b0ad4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([62024d3](https://github.com/stacksjs/dtsx/commit/62024d3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9a34251](https://github.com/stacksjs/dtsx/commit/9a34251)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9e63aa8](https://github.com/stacksjs/dtsx/commit/9e63aa8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c15304](https://github.com/stacksjs/dtsx/commit/0c15304)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([255e913](https://github.com/stacksjs/dtsx/commit/255e913)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([feee6e6](https://github.com/stacksjs/dtsx/commit/feee6e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5a69ced](https://github.com/stacksjs/dtsx/commit/5a69ced)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([843b57d](https://github.com/stacksjs/dtsx/commit/843b57d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fcadf17](https://github.com/stacksjs/dtsx/commit/fcadf17)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f5a3a3e](https://github.com/stacksjs/dtsx/commit/f5a3a3e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5db57cd](https://github.com/stacksjs/dtsx/commit/5db57cd)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbfa6e1](https://github.com/stacksjs/dtsx/commit/bbfa6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([050c85d](https://github.com/stacksjs/dtsx/commit/050c85d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbc305b](https://github.com/stacksjs/dtsx/commit/cbc305b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([22325a6](https://github.com/stacksjs/dtsx/commit/22325a6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([55f8103](https://github.com/stacksjs/dtsx/commit/55f8103)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9be8df](https://github.com/stacksjs/dtsx/commit/c9be8df)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([df8c374](https://github.com/stacksjs/dtsx/commit/df8c374)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cfe4051](https://github.com/stacksjs/dtsx/commit/cfe4051)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([29c6bfb](https://github.com/stacksjs/dtsx/commit/29c6bfb)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c3168aa](https://github.com/stacksjs/dtsx/commit/c3168aa)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([33a566b](https://github.com/stacksjs/dtsx/commit/33a566b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6d726b3](https://github.com/stacksjs/dtsx/commit/6d726b3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fe5be15](https://github.com/stacksjs/dtsx/commit/fe5be15)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1afdea2](https://github.com/stacksjs/dtsx/commit/1afdea2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a0cccac](https://github.com/stacksjs/dtsx/commit/a0cccac)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba310da](https://github.com/stacksjs/dtsx/commit/ba310da)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f881469](https://github.com/stacksjs/dtsx/commit/f881469)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbcb9f8](https://github.com/stacksjs/dtsx/commit/cbcb9f8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eccd364](https://github.com/stacksjs/dtsx/commit/eccd364)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9c0f6d5](https://github.com/stacksjs/dtsx/commit/9c0f6d5)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([41110f5](https://github.com/stacksjs/dtsx/commit/41110f5)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#78) ([03f22ac](https://github.com/stacksjs/dtsx/commit/03f22ac)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#78](https://github.com/stacksjs/dtsx/issues/78), [#78](https://github.com/stacksjs/dtsx/issues/78))
- **deps**: update actions/checkout action to v6 (#82) ([835ffe0](https://github.com/stacksjs/dtsx/commit/835ffe0)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#82](https://github.com/stacksjs/dtsx/issues/82), [#82](https://github.com/stacksjs/dtsx/issues/82))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.9...v0.9.10)

### 🚀 Features

- add `zig-dtsx` ([74dd741](https://github.com/stacksjs/dtsx/commit/74dd741)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- make use of `defaultValue` ([d82e9f4](https://github.com/stacksjs/dtsx/commit/d82e9f4)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- release v0.9.10 ([cfc7e59](https://github.com/stacksjs/dtsx/commit/cfc7e59)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2bd423e](https://github.com/stacksjs/dtsx/commit/2bd423e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2e1b981](https://github.com/stacksjs/dtsx/commit/2e1b981)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c2e95d](https://github.com/stacksjs/dtsx/commit/0c2e95d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9a3224](https://github.com/stacksjs/dtsx/commit/c9a3224)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([8a534e9](https://github.com/stacksjs/dtsx/commit/8a534e9)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a8d7823](https://github.com/stacksjs/dtsx/commit/a8d7823)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fbb60f7](https://github.com/stacksjs/dtsx/commit/fbb60f7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1ec2503](https://github.com/stacksjs/dtsx/commit/1ec2503)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b7a3df4](https://github.com/stacksjs/dtsx/commit/b7a3df4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6a47af8](https://github.com/stacksjs/dtsx/commit/6a47af8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#3028) ([e8ddc81](https://github.com/stacksjs/dtsx/commit/e8ddc81)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3028](https://github.com/stacksjs/dtsx/issues/3028), [#3028](https://github.com/stacksjs/dtsx/issues/3028))
- **deps**: update all non-major dependencies (#3027) ([8d370be](https://github.com/stacksjs/dtsx/commit/8d370be)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3027](https://github.com/stacksjs/dtsx/issues/3027), [#3027](https://github.com/stacksjs/dtsx/issues/3027))
- **deps**: update dependency vite to 7.3.1 (#2987) ([43bb541](https://github.com/stacksjs/dtsx/commit/43bb541)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2987](https://github.com/stacksjs/dtsx/issues/2987), [#2987](https://github.com/stacksjs/dtsx/issues/2987))
- several minor perf improvements ([a6b1afe](https://github.com/stacksjs/dtsx/commit/a6b1afe)) _(by Chris <chrisbreuer93@gmail.com>)_
- update deps ([6045f6d](https://github.com/stacksjs/dtsx/commit/6045f6d)) _(by Chris <chrisbreuer93@gmail.com>)_
- adjust cover image ([ba0690b](https://github.com/stacksjs/dtsx/commit/ba0690b)) _(by Chris <chrisbreuer93@gmail.com>)_
- minor config cleanup ([65eaae5](https://github.com/stacksjs/dtsx/commit/65eaae5)) _(by Chris <chrisbreuer93@gmail.com>)_
- several minor updates ([9bdfba1](https://github.com/stacksjs/dtsx/commit/9bdfba1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency tsup to 8.5.1 (#2986) ([1e8dd6e](https://github.com/stacksjs/dtsx/commit/1e8dd6e)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2986](https://github.com/stacksjs/dtsx/issues/2986), [#2986](https://github.com/stacksjs/dtsx/issues/2986))
- **deps**: update dependency dawidd6/action-download-artifact to v14 (#2985) ([9aa0554](https://github.com/stacksjs/dtsx/commit/9aa0554)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2985](https://github.com/stacksjs/dtsx/issues/2985), [#2985](https://github.com/stacksjs/dtsx/issues/2985))
- **deps**: update dependency actions/upload-artifact to v6.0.0 (#2984) ([72ca5a5](https://github.com/stacksjs/dtsx/commit/72ca5a5)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2984](https://github.com/stacksjs/dtsx/issues/2984), [#2984](https://github.com/stacksjs/dtsx/issues/2984))
- **deps**: update all non-major dependencies (#3023) ([46d523a](https://github.com/stacksjs/dtsx/commit/46d523a)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3023](https://github.com/stacksjs/dtsx/issues/3023), [#3023](https://github.com/stacksjs/dtsx/issues/3023))
- **deps**: update dependency actions/github-script to v8 (#2983) ([927d5bd](https://github.com/stacksjs/dtsx/commit/927d5bd)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2983](https://github.com/stacksjs/dtsx/issues/2983), [#2983](https://github.com/stacksjs/dtsx/issues/2983))
- **deps**: update dependency actions/cache to v5.0.3 (#2982) ([74ce6ad](https://github.com/stacksjs/dtsx/commit/74ce6ad)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2982](https://github.com/stacksjs/dtsx/issues/2982), [#2982](https://github.com/stacksjs/dtsx/issues/2982))
- wip ([07e668b](https://github.com/stacksjs/dtsx/commit/07e668b)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1b0eb12](https://github.com/stacksjs/dtsx/commit/1b0eb12)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([fbf60e4](https://github.com/stacksjs/dtsx/commit/fbf60e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([d83519d](https://github.com/stacksjs/dtsx/commit/d83519d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#3020) ([32682c4](https://github.com/stacksjs/dtsx/commit/32682c4)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3020](https://github.com/stacksjs/dtsx/issues/3020), [#3020](https://github.com/stacksjs/dtsx/issues/3020))
- wip ([e6d093c](https://github.com/stacksjs/dtsx/commit/e6d093c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f3f1b9](https://github.com/stacksjs/dtsx/commit/8f3f1b9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2924dde](https://github.com/stacksjs/dtsx/commit/2924dde)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([68f134c](https://github.com/stacksjs/dtsx/commit/68f134c)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([6b034a0](https://github.com/stacksjs/dtsx/commit/6b034a0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b2e4832](https://github.com/stacksjs/dtsx/commit/b2e4832)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a378623](https://github.com/stacksjs/dtsx/commit/a378623)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([231cf85](https://github.com/stacksjs/dtsx/commit/231cf85)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0f622a](https://github.com/stacksjs/dtsx/commit/b0f622a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([061d148](https://github.com/stacksjs/dtsx/commit/061d148)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([eff635d](https://github.com/stacksjs/dtsx/commit/eff635d)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1787a1c](https://github.com/stacksjs/dtsx/commit/1787a1c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([61a135f](https://github.com/stacksjs/dtsx/commit/61a135f)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([e53d611](https://github.com/stacksjs/dtsx/commit/e53d611)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([3e40db0](https://github.com/stacksjs/dtsx/commit/3e40db0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([899bcd8](https://github.com/stacksjs/dtsx/commit/899bcd8)) _(by Chris <chrisbreuer93@gmail.com>)_
- several improvements ([da82012](https://github.com/stacksjs/dtsx/commit/da82012)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([22a10ef](https://github.com/stacksjs/dtsx/commit/22a10ef)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0032a9](https://github.com/stacksjs/dtsx/commit/b0032a9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4acb43e](https://github.com/stacksjs/dtsx/commit/4acb43e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a3fba2a](https://github.com/stacksjs/dtsx/commit/a3fba2a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5c5d15d](https://github.com/stacksjs/dtsx/commit/5c5d15d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bd0fb7e](https://github.com/stacksjs/dtsx/commit/bd0fb7e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([99f7ed7](https://github.com/stacksjs/dtsx/commit/99f7ed7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c93c65](https://github.com/stacksjs/dtsx/commit/0c93c65)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([19d80b4](https://github.com/stacksjs/dtsx/commit/19d80b4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([63d4ee7](https://github.com/stacksjs/dtsx/commit/63d4ee7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([71b0ad4](https://github.com/stacksjs/dtsx/commit/71b0ad4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([62024d3](https://github.com/stacksjs/dtsx/commit/62024d3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9a34251](https://github.com/stacksjs/dtsx/commit/9a34251)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9e63aa8](https://github.com/stacksjs/dtsx/commit/9e63aa8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c15304](https://github.com/stacksjs/dtsx/commit/0c15304)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([255e913](https://github.com/stacksjs/dtsx/commit/255e913)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([feee6e6](https://github.com/stacksjs/dtsx/commit/feee6e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5a69ced](https://github.com/stacksjs/dtsx/commit/5a69ced)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([843b57d](https://github.com/stacksjs/dtsx/commit/843b57d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fcadf17](https://github.com/stacksjs/dtsx/commit/fcadf17)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f5a3a3e](https://github.com/stacksjs/dtsx/commit/f5a3a3e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5db57cd](https://github.com/stacksjs/dtsx/commit/5db57cd)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbfa6e1](https://github.com/stacksjs/dtsx/commit/bbfa6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([050c85d](https://github.com/stacksjs/dtsx/commit/050c85d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbc305b](https://github.com/stacksjs/dtsx/commit/cbc305b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([22325a6](https://github.com/stacksjs/dtsx/commit/22325a6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([55f8103](https://github.com/stacksjs/dtsx/commit/55f8103)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9be8df](https://github.com/stacksjs/dtsx/commit/c9be8df)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([df8c374](https://github.com/stacksjs/dtsx/commit/df8c374)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cfe4051](https://github.com/stacksjs/dtsx/commit/cfe4051)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([29c6bfb](https://github.com/stacksjs/dtsx/commit/29c6bfb)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c3168aa](https://github.com/stacksjs/dtsx/commit/c3168aa)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([33a566b](https://github.com/stacksjs/dtsx/commit/33a566b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6d726b3](https://github.com/stacksjs/dtsx/commit/6d726b3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fe5be15](https://github.com/stacksjs/dtsx/commit/fe5be15)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1afdea2](https://github.com/stacksjs/dtsx/commit/1afdea2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a0cccac](https://github.com/stacksjs/dtsx/commit/a0cccac)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba310da](https://github.com/stacksjs/dtsx/commit/ba310da)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f881469](https://github.com/stacksjs/dtsx/commit/f881469)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbcb9f8](https://github.com/stacksjs/dtsx/commit/cbcb9f8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eccd364](https://github.com/stacksjs/dtsx/commit/eccd364)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9c0f6d5](https://github.com/stacksjs/dtsx/commit/9c0f6d5)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([41110f5](https://github.com/stacksjs/dtsx/commit/41110f5)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#78) ([03f22ac](https://github.com/stacksjs/dtsx/commit/03f22ac)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#78](https://github.com/stacksjs/dtsx/issues/78), [#78](https://github.com/stacksjs/dtsx/issues/78))
- **deps**: update actions/checkout action to v6 (#82) ([835ffe0](https://github.com/stacksjs/dtsx/commit/835ffe0)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#82](https://github.com/stacksjs/dtsx/issues/82), [#82](https://github.com/stacksjs/dtsx/issues/82))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.9...HEAD)

### 🚀 Features

- add `zig-dtsx` ([74dd741](https://github.com/stacksjs/dtsx/commit/74dd741)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🐛 Bug Fixes

- make use of `defaultValue` ([d82e9f4](https://github.com/stacksjs/dtsx/commit/d82e9f4)) _(by Chris <chrisbreuer93@gmail.com>)_

### 🧹 Chores

- wip ([2bd423e](https://github.com/stacksjs/dtsx/commit/2bd423e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2e1b981](https://github.com/stacksjs/dtsx/commit/2e1b981)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c2e95d](https://github.com/stacksjs/dtsx/commit/0c2e95d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9a3224](https://github.com/stacksjs/dtsx/commit/c9a3224)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([8a534e9](https://github.com/stacksjs/dtsx/commit/8a534e9)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a8d7823](https://github.com/stacksjs/dtsx/commit/a8d7823)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fbb60f7](https://github.com/stacksjs/dtsx/commit/fbb60f7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1ec2503](https://github.com/stacksjs/dtsx/commit/1ec2503)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([b7a3df4](https://github.com/stacksjs/dtsx/commit/b7a3df4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6a47af8](https://github.com/stacksjs/dtsx/commit/6a47af8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#3028) ([e8ddc81](https://github.com/stacksjs/dtsx/commit/e8ddc81)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3028](https://github.com/stacksjs/dtsx/issues/3028), [#3028](https://github.com/stacksjs/dtsx/issues/3028))
- **deps**: update all non-major dependencies (#3027) ([8d370be](https://github.com/stacksjs/dtsx/commit/8d370be)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3027](https://github.com/stacksjs/dtsx/issues/3027), [#3027](https://github.com/stacksjs/dtsx/issues/3027))
- **deps**: update dependency vite to 7.3.1 (#2987) ([43bb541](https://github.com/stacksjs/dtsx/commit/43bb541)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2987](https://github.com/stacksjs/dtsx/issues/2987), [#2987](https://github.com/stacksjs/dtsx/issues/2987))
- several minor perf improvements ([a6b1afe](https://github.com/stacksjs/dtsx/commit/a6b1afe)) _(by Chris <chrisbreuer93@gmail.com>)_
- update deps ([6045f6d](https://github.com/stacksjs/dtsx/commit/6045f6d)) _(by Chris <chrisbreuer93@gmail.com>)_
- adjust cover image ([ba0690b](https://github.com/stacksjs/dtsx/commit/ba0690b)) _(by Chris <chrisbreuer93@gmail.com>)_
- minor config cleanup ([65eaae5](https://github.com/stacksjs/dtsx/commit/65eaae5)) _(by Chris <chrisbreuer93@gmail.com>)_
- several minor updates ([9bdfba1](https://github.com/stacksjs/dtsx/commit/9bdfba1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update dependency tsup to 8.5.1 (#2986) ([1e8dd6e](https://github.com/stacksjs/dtsx/commit/1e8dd6e)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2986](https://github.com/stacksjs/dtsx/issues/2986), [#2986](https://github.com/stacksjs/dtsx/issues/2986))
- **deps**: update dependency dawidd6/action-download-artifact to v14 (#2985) ([9aa0554](https://github.com/stacksjs/dtsx/commit/9aa0554)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2985](https://github.com/stacksjs/dtsx/issues/2985), [#2985](https://github.com/stacksjs/dtsx/issues/2985))
- **deps**: update dependency actions/upload-artifact to v6.0.0 (#2984) ([72ca5a5](https://github.com/stacksjs/dtsx/commit/72ca5a5)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2984](https://github.com/stacksjs/dtsx/issues/2984), [#2984](https://github.com/stacksjs/dtsx/issues/2984))
- **deps**: update all non-major dependencies (#3023) ([46d523a](https://github.com/stacksjs/dtsx/commit/46d523a)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3023](https://github.com/stacksjs/dtsx/issues/3023), [#3023](https://github.com/stacksjs/dtsx/issues/3023))
- **deps**: update dependency actions/github-script to v8 (#2983) ([927d5bd](https://github.com/stacksjs/dtsx/commit/927d5bd)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2983](https://github.com/stacksjs/dtsx/issues/2983), [#2983](https://github.com/stacksjs/dtsx/issues/2983))
- **deps**: update dependency actions/cache to v5.0.3 (#2982) ([74ce6ad](https://github.com/stacksjs/dtsx/commit/74ce6ad)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#2982](https://github.com/stacksjs/dtsx/issues/2982), [#2982](https://github.com/stacksjs/dtsx/issues/2982))
- wip ([07e668b](https://github.com/stacksjs/dtsx/commit/07e668b)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1b0eb12](https://github.com/stacksjs/dtsx/commit/1b0eb12)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([fbf60e4](https://github.com/stacksjs/dtsx/commit/fbf60e4)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([d83519d](https://github.com/stacksjs/dtsx/commit/d83519d)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#3020) ([32682c4](https://github.com/stacksjs/dtsx/commit/32682c4)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#3020](https://github.com/stacksjs/dtsx/issues/3020), [#3020](https://github.com/stacksjs/dtsx/issues/3020))
- wip ([e6d093c](https://github.com/stacksjs/dtsx/commit/e6d093c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f3f1b9](https://github.com/stacksjs/dtsx/commit/8f3f1b9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([2924dde](https://github.com/stacksjs/dtsx/commit/2924dde)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([68f134c](https://github.com/stacksjs/dtsx/commit/68f134c)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([6b034a0](https://github.com/stacksjs/dtsx/commit/6b034a0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b2e4832](https://github.com/stacksjs/dtsx/commit/b2e4832)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a378623](https://github.com/stacksjs/dtsx/commit/a378623)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([231cf85](https://github.com/stacksjs/dtsx/commit/231cf85)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0f622a](https://github.com/stacksjs/dtsx/commit/b0f622a)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([061d148](https://github.com/stacksjs/dtsx/commit/061d148)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([eff635d](https://github.com/stacksjs/dtsx/commit/eff635d)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([1787a1c](https://github.com/stacksjs/dtsx/commit/1787a1c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([61a135f](https://github.com/stacksjs/dtsx/commit/61a135f)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([e53d611](https://github.com/stacksjs/dtsx/commit/e53d611)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([3e40db0](https://github.com/stacksjs/dtsx/commit/3e40db0)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([899bcd8](https://github.com/stacksjs/dtsx/commit/899bcd8)) _(by Chris <chrisbreuer93@gmail.com>)_
- several improvements ([da82012](https://github.com/stacksjs/dtsx/commit/da82012)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([22a10ef](https://github.com/stacksjs/dtsx/commit/22a10ef)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([b0032a9](https://github.com/stacksjs/dtsx/commit/b0032a9)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([4acb43e](https://github.com/stacksjs/dtsx/commit/4acb43e)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([a3fba2a](https://github.com/stacksjs/dtsx/commit/a3fba2a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5c5d15d](https://github.com/stacksjs/dtsx/commit/5c5d15d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bd0fb7e](https://github.com/stacksjs/dtsx/commit/bd0fb7e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([99f7ed7](https://github.com/stacksjs/dtsx/commit/99f7ed7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c93c65](https://github.com/stacksjs/dtsx/commit/0c93c65)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([19d80b4](https://github.com/stacksjs/dtsx/commit/19d80b4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([63d4ee7](https://github.com/stacksjs/dtsx/commit/63d4ee7)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([71b0ad4](https://github.com/stacksjs/dtsx/commit/71b0ad4)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([62024d3](https://github.com/stacksjs/dtsx/commit/62024d3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9a34251](https://github.com/stacksjs/dtsx/commit/9a34251)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9e63aa8](https://github.com/stacksjs/dtsx/commit/9e63aa8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([0c15304](https://github.com/stacksjs/dtsx/commit/0c15304)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([255e913](https://github.com/stacksjs/dtsx/commit/255e913)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([feee6e6](https://github.com/stacksjs/dtsx/commit/feee6e6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5a69ced](https://github.com/stacksjs/dtsx/commit/5a69ced)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([843b57d](https://github.com/stacksjs/dtsx/commit/843b57d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fcadf17](https://github.com/stacksjs/dtsx/commit/fcadf17)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f5a3a3e](https://github.com/stacksjs/dtsx/commit/f5a3a3e)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([5db57cd](https://github.com/stacksjs/dtsx/commit/5db57cd)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([bbfa6e1](https://github.com/stacksjs/dtsx/commit/bbfa6e1)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([050c85d](https://github.com/stacksjs/dtsx/commit/050c85d)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbc305b](https://github.com/stacksjs/dtsx/commit/cbc305b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([22325a6](https://github.com/stacksjs/dtsx/commit/22325a6)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([55f8103](https://github.com/stacksjs/dtsx/commit/55f8103)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c9be8df](https://github.com/stacksjs/dtsx/commit/c9be8df)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([df8c374](https://github.com/stacksjs/dtsx/commit/df8c374)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cfe4051](https://github.com/stacksjs/dtsx/commit/cfe4051)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([29c6bfb](https://github.com/stacksjs/dtsx/commit/29c6bfb)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([c3168aa](https://github.com/stacksjs/dtsx/commit/c3168aa)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([33a566b](https://github.com/stacksjs/dtsx/commit/33a566b)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([6d726b3](https://github.com/stacksjs/dtsx/commit/6d726b3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([fe5be15](https://github.com/stacksjs/dtsx/commit/fe5be15)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([1afdea2](https://github.com/stacksjs/dtsx/commit/1afdea2)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([a0cccac](https://github.com/stacksjs/dtsx/commit/a0cccac)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba310da](https://github.com/stacksjs/dtsx/commit/ba310da)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([f881469](https://github.com/stacksjs/dtsx/commit/f881469)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([cbcb9f8](https://github.com/stacksjs/dtsx/commit/cbcb9f8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([eccd364](https://github.com/stacksjs/dtsx/commit/eccd364)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([9c0f6d5](https://github.com/stacksjs/dtsx/commit/9c0f6d5)) _(by Chris <chrisbreuer93@gmail.com>)_
- wip ([41110f5](https://github.com/stacksjs/dtsx/commit/41110f5)) _(by Chris <chrisbreuer93@gmail.com>)_
- **deps**: update all non-major dependencies (#78) ([03f22ac](https://github.com/stacksjs/dtsx/commit/03f22ac)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#78](https://github.com/stacksjs/dtsx/issues/78), [#78](https://github.com/stacksjs/dtsx/issues/78))
- **deps**: update actions/checkout action to v6 (#82) ([835ffe0](https://github.com/stacksjs/dtsx/commit/835ffe0)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#82](https://github.com/stacksjs/dtsx/issues/82), [#82](https://github.com/stacksjs/dtsx/issues/82))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.8...v0.9.9)

### 🧹 Chores

- release v0.9.9 ([a101b79](https://github.com/stacksjs/dtsx/commit/a101b79)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([3a6671a](https://github.com/stacksjs/dtsx/commit/3a6671a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#77) ([e7c57ea](https://github.com/stacksjs/dtsx/commit/e7c57ea)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#77](https://github.com/stacksjs/dtsx/issues/77), [#77](https://github.com/stacksjs/dtsx/issues/77))
- **deps**: update stacksjs/action-releaser action to v1.2.7 (#75) ([7ab2e54](https://github.com/stacksjs/dtsx/commit/7ab2e54)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#75](https://github.com/stacksjs/dtsx/issues/75), [#75](https://github.com/stacksjs/dtsx/issues/75))
- wip ([85e6a99](https://github.com/stacksjs/dtsx/commit/85e6a99)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.8...HEAD)

### 🧹 Chores

- wip ([3a6671a](https://github.com/stacksjs/dtsx/commit/3a6671a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#77) ([e7c57ea](https://github.com/stacksjs/dtsx/commit/e7c57ea)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#77](https://github.com/stacksjs/dtsx/issues/77), [#77](https://github.com/stacksjs/dtsx/issues/77))
- **deps**: update stacksjs/action-releaser action to v1.2.7 (#75) ([7ab2e54](https://github.com/stacksjs/dtsx/commit/7ab2e54)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#75](https://github.com/stacksjs/dtsx/issues/75), [#75](https://github.com/stacksjs/dtsx/issues/75))
- wip ([85e6a99](https://github.com/stacksjs/dtsx/commit/85e6a99)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.7...v0.9.8)

### 🧹 Chores

- release v0.9.8 ([74b1af8](https://github.com/stacksjs/dtsx/commit/74b1af8)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([164d314](https://github.com/stacksjs/dtsx/commit/164d314)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.7...HEAD)

### 🧹 Chores

- wip ([164d314](https://github.com/stacksjs/dtsx/commit/164d314)) _(by glennmichael123 <gtorregosa@gmail.com>)_

### Contributors

- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.6...v0.9.7)

### 🧹 Chores

- release v0.9.7 ([ef9e926](https://github.com/stacksjs/dtsx/commit/ef9e926)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#74) ([a7fc0b7](https://github.com/stacksjs/dtsx/commit/a7fc0b7)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#74](https://github.com/stacksjs/dtsx/issues/74), [#74](https://github.com/stacksjs/dtsx/issues/74))
- wip ([498f379](https://github.com/stacksjs/dtsx/commit/498f379)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#73) ([e6bf21d](https://github.com/stacksjs/dtsx/commit/e6bf21d)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#73](https://github.com/stacksjs/dtsx/issues/73), [#73](https://github.com/stacksjs/dtsx/issues/73))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.6...HEAD)

### 🧹 Chores

- **deps**: update all non-major dependencies (#74) ([a7fc0b7](https://github.com/stacksjs/dtsx/commit/a7fc0b7)) _(by Chris <chrisbreuer93@gmail.com>)_ ([#74](https://github.com/stacksjs/dtsx/issues/74), [#74](https://github.com/stacksjs/dtsx/issues/74))
- wip ([498f379](https://github.com/stacksjs/dtsx/commit/498f379)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update all non-major dependencies (#73) ([e6bf21d](https://github.com/stacksjs/dtsx/commit/e6bf21d)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#73](https://github.com/stacksjs/dtsx/issues/73), [#73](https://github.com/stacksjs/dtsx/issues/73))

### Contributors

- _Chris <chrisbreuer93@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.5...v0.9.6)

### 🧹 Chores

- release v0.9.6 ([96ff0d3](https://github.com/stacksjs/dtsx/commit/96ff0d3)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([afd963c](https://github.com/stacksjs/dtsx/commit/afd963c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.6 ([54bd734](https://github.com/stacksjs/dtsx/commit/54bd734)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update actions/checkout action to v5 (#57) ([e42db23](https://github.com/stacksjs/dtsx/commit/e42db23)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#57](https://github.com/stacksjs/dtsx/issues/57), [#57](https://github.com/stacksjs/dtsx/issues/57))
- wip ([dc3376f](https://github.com/stacksjs/dtsx/commit/dc3376f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7037407](https://github.com/stacksjs/dtsx/commit/7037407)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.6 ([30c5d79](https://github.com/stacksjs/dtsx/commit/30c5d79)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba2d477](https://github.com/stacksjs/dtsx/commit/ba2d477)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f5d43a](https://github.com/stacksjs/dtsx/commit/8f5d43a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7f4826f](https://github.com/stacksjs/dtsx/commit/7f4826f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update og-image and cover ([1dd3533](https://github.com/stacksjs/dtsx/commit/1dd3533)) _(by cab-mikee <mike.cabz32@gmail.com>)_
- update tools ([695648b](https://github.com/stacksjs/dtsx/commit/695648b)) _(by Adelino Ngomacha <adelinob335@gmail.com>)_

### 📄 Miscellaneous

- Merge pull request #56 from stacksjs/renovate/all-minor-patch ([b088b9d](https://github.com/stacksjs/dtsx/commit/b088b9d)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#56](https://github.com/stacksjs/dtsx/issues/56), [#56](https://github.com/stacksjs/dtsx/issues/56))

### Contributors

- _Adelino Ngomacha <adelinob335@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _cab-mikee <mike.cabz32@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

[Compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.5...HEAD)

### 🧹 Chores

- wip ([afd963c](https://github.com/stacksjs/dtsx/commit/afd963c)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.6 ([54bd734](https://github.com/stacksjs/dtsx/commit/54bd734)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- **deps**: update actions/checkout action to v5 (#57) ([e42db23](https://github.com/stacksjs/dtsx/commit/e42db23)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#57](https://github.com/stacksjs/dtsx/issues/57), [#57](https://github.com/stacksjs/dtsx/issues/57))
- wip ([dc3376f](https://github.com/stacksjs/dtsx/commit/dc3376f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7037407](https://github.com/stacksjs/dtsx/commit/7037407)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- release v0.9.6 ([30c5d79](https://github.com/stacksjs/dtsx/commit/30c5d79)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([ba2d477](https://github.com/stacksjs/dtsx/commit/ba2d477)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([8f5d43a](https://github.com/stacksjs/dtsx/commit/8f5d43a)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- wip ([7f4826f](https://github.com/stacksjs/dtsx/commit/7f4826f)) _(by glennmichael123 <gtorregosa@gmail.com>)_
- update og-image and cover ([1dd3533](https://github.com/stacksjs/dtsx/commit/1dd3533)) _(by cab-mikee <mike.cabz32@gmail.com>)_
- update tools ([695648b](https://github.com/stacksjs/dtsx/commit/695648b)) _(by Adelino Ngomacha <adelinob335@gmail.com>)_

### 📄 Miscellaneous

- Merge pull request #56 from stacksjs/renovate/all-minor-patch ([b088b9d](https://github.com/stacksjs/dtsx/commit/b088b9d)) _(by [renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot]))_ ([#56](https://github.com/stacksjs/dtsx/issues/56), [#56](https://github.com/stacksjs/dtsx/issues/56))

### Contributors

- _Adelino Ngomacha <adelinob335@gmail.com>_
- _[renovate[bot] <29139614+renovate[bot]@users.noreply.github.com>](https://github.com/renovate[bot])_
- _cab-mikee <mike.cabz32@gmail.com>_
- _glennmichael123 <gtorregosa@gmail.com>_

## v0.9.4...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.4...main)

### 🩹 Fixes

- Comment generation ([b3e430d](https://github.com/stacksjs/dtsx/commit/b3e430d))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.9.3...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.3...main)

### 🏡 Chore

- Wip ([511e01b](https://github.com/stacksjs/dtsx/commit/511e01b))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.9.2...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.2...main)

### 🏡 Chore

- Wip ([dd7d749](https://github.com/stacksjs/dtsx/commit/dd7d749))
- Wip ([8cad5b6](https://github.com/stacksjs/dtsx/commit/8cad5b6))
- Wip ([ae68c4e](https://github.com/stacksjs/dtsx/commit/ae68c4e))
- Wip ([1310a30](https://github.com/stacksjs/dtsx/commit/1310a30))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.9.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.1...main)

### 🏡 Chore

- Wip ([3670df1](https://github.com/stacksjs/dtsx/commit/3670df1))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.9.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.9.0...main)

### 🏡 Chore

- Wip ([702a71c](https://github.com/stacksjs/dtsx/commit/702a71c))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.8.3...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.8.3...main)

### 🏡 Chore

- Improve documentation and add bun-git-hooks ([ecd17ff](https://github.com/stacksjs/dtsx/commit/ecd17ff))
- Add input 0011 ([bdc64ad](https://github.com/stacksjs/dtsx/commit/bdc64ad))
- Add `defaultConfig` export ([1cb6e3f](https://github.com/stacksjs/dtsx/commit/1cb6e3f))
- Wip ([1658c57](https://github.com/stacksjs/dtsx/commit/1658c57))
- Wip ([a967f7f](https://github.com/stacksjs/dtsx/commit/a967f7f))
- Wip ([8f0d04c](https://github.com/stacksjs/dtsx/commit/8f0d04c))
- Wip ([39c4149](https://github.com/stacksjs/dtsx/commit/39c4149))
- Wip ([2f98a50](https://github.com/stacksjs/dtsx/commit/2f98a50))
- Wip ([a228a5b](https://github.com/stacksjs/dtsx/commit/a228a5b))
- Wip ([77778b9](https://github.com/stacksjs/dtsx/commit/77778b9))
- Wip ([9d33756](https://github.com/stacksjs/dtsx/commit/9d33756))
- Wip ([53da886](https://github.com/stacksjs/dtsx/commit/53da886))
- Wip ([db27a06](https://github.com/stacksjs/dtsx/commit/db27a06))
- Wip ([16f1500](https://github.com/stacksjs/dtsx/commit/16f1500))
- Wip ([1e3996e](https://github.com/stacksjs/dtsx/commit/1e3996e))
- Wip ([e808e1a](https://github.com/stacksjs/dtsx/commit/e808e1a))
- Wip ([d3bba15](https://github.com/stacksjs/dtsx/commit/d3bba15))
- Wip ([df6846d](https://github.com/stacksjs/dtsx/commit/df6846d))
- Wip ([d85a010](https://github.com/stacksjs/dtsx/commit/d85a010))
- Wip ([b2aef11](https://github.com/stacksjs/dtsx/commit/b2aef11))
- Wip ([08c4044](https://github.com/stacksjs/dtsx/commit/08c4044))
- Wip ([d9a3e8c](https://github.com/stacksjs/dtsx/commit/d9a3e8c))
- Wip ([9e465a7](https://github.com/stacksjs/dtsx/commit/9e465a7))
- Wip ([f25dd3d](https://github.com/stacksjs/dtsx/commit/f25dd3d))
- Wip ([084920a](https://github.com/stacksjs/dtsx/commit/084920a))
- Wip ([053bde5](https://github.com/stacksjs/dtsx/commit/053bde5))
- Wip ([5e4cad4](https://github.com/stacksjs/dtsx/commit/5e4cad4))
- Wip ([53806e8](https://github.com/stacksjs/dtsx/commit/53806e8))
- Wip ([1600c87](https://github.com/stacksjs/dtsx/commit/1600c87))
- Wip ([03d4575](https://github.com/stacksjs/dtsx/commit/03d4575))
- Wip ([959a730](https://github.com/stacksjs/dtsx/commit/959a730))
- Wip ([e1c7cfc](https://github.com/stacksjs/dtsx/commit/e1c7cfc))
- Wip ([af08d8d](https://github.com/stacksjs/dtsx/commit/af08d8d))
- Wip ([db7ed2a](https://github.com/stacksjs/dtsx/commit/db7ed2a))
- Wip ([afa595a](https://github.com/stacksjs/dtsx/commit/afa595a))
- Wip ([71291fd](https://github.com/stacksjs/dtsx/commit/71291fd))
- Wip ([4101fe0](https://github.com/stacksjs/dtsx/commit/4101fe0))
- Wip ([788c083](https://github.com/stacksjs/dtsx/commit/788c083))
- Wip ([9541ece](https://github.com/stacksjs/dtsx/commit/9541ece))
- Wip ([190aaba](https://github.com/stacksjs/dtsx/commit/190aaba))
- Wip ([b74c0e5](https://github.com/stacksjs/dtsx/commit/b74c0e5))
- Wip ([d36776d](https://github.com/stacksjs/dtsx/commit/d36776d))
- Wip ([d0166d9](https://github.com/stacksjs/dtsx/commit/d0166d9))
- Wip ([b3288be](https://github.com/stacksjs/dtsx/commit/b3288be))
- Wip ([47767b8](https://github.com/stacksjs/dtsx/commit/47767b8))
- Wip ([660ec1a](https://github.com/stacksjs/dtsx/commit/660ec1a))
- Wip ([8cbd29b](https://github.com/stacksjs/dtsx/commit/8cbd29b))
- Wip ([9f5c7da](https://github.com/stacksjs/dtsx/commit/9f5c7da))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))
- Cab-mikee ([@cab-mikee](https://github.com/cab-mikee))

## v0.8.2...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.8.2...main)

### 🏡 Chore

- Use stacks action releaser ([522b35e](https://github.com/stacksjs/dtsx/commit/522b35e))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))

## v0.8.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.8.1...main)

### 🚀 Enhancements

- Add output structure ([92bc1fa](https://github.com/stacksjs/dtsx/commit/92bc1fa))

### 🏡 Chore

- Add test 0010 example ([ec1ba90](https://github.com/stacksjs/dtsx/commit/ec1ba90))
- Lint ([c44ec28](https://github.com/stacksjs/dtsx/commit/c44ec28))

### ❤️ Contributors

- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))
- Cab-mikee ([@cab-mikee](https://github.com/cab-mikee))

## v0.8.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.8.0...main)

### 🚀 Enhancements

- **ci:** Add publish-commit workflow ([d084ecf](https://github.com/stacksjs/dtsx/commit/d084ecf))

### 📖 Documentation

- Improve dtsx docs ([fee64dd](https://github.com/stacksjs/dtsx/commit/fee64dd))
- Several minor updates ([ef24b18](https://github.com/stacksjs/dtsx/commit/ef24b18))
- Link to projects ([f24372a](https://github.com/stacksjs/dtsx/commit/f24372a))
- Improve sponsors ([7a06301](https://github.com/stacksjs/dtsx/commit/7a06301))
- Use github code theme ([34d8ecc](https://github.com/stacksjs/dtsx/commit/34d8ecc))

### 🏡 Chore

- Minor adjustments ([729d2b5](https://github.com/stacksjs/dtsx/commit/729d2b5))
- Update renovate config ([0d80cba](https://github.com/stacksjs/dtsx/commit/0d80cba))
- Improve sponsor.md ([8ce298c](https://github.com/stacksjs/dtsx/commit/8ce298c))
- Add bunfig example ([2dfd9ce](https://github.com/stacksjs/dtsx/commit/2dfd9ce))
- Use bunfig ([cebb053](https://github.com/stacksjs/dtsx/commit/cebb053))
- Improve debug logs ([ccf56ac](https://github.com/stacksjs/dtsx/commit/ccf56ac))
- Wip ([8dc5b80](https://github.com/stacksjs/dtsx/commit/8dc5b80))
- Update readme ([7d2d441](https://github.com/stacksjs/dtsx/commit/7d2d441))
- Update deps ([28e0498](https://github.com/stacksjs/dtsx/commit/28e0498))
- Sponsor changes ([6bf4424](https://github.com/stacksjs/dtsx/commit/6bf4424))
- Improve dictionary ([60f535e](https://github.com/stacksjs/dtsx/commit/60f535e))
- Add github funding ([7ff10b0](https://github.com/stacksjs/dtsx/commit/7ff10b0))
- Add stacks docs and cursor rules ([c9c4611](https://github.com/stacksjs/dtsx/commit/c9c4611))
- Update cover ([a2ea621](https://github.com/stacksjs/dtsx/commit/a2ea621))
- Bin build changes and stargazers ([75e9be5](https://github.com/stacksjs/dtsx/commit/75e9be5))
- Dep updates ([3ae7fff](https://github.com/stacksjs/dtsx/commit/3ae7fff))
- Improve build.ts and generate.ts ([029098f](https://github.com/stacksjs/dtsx/commit/029098f))

### ❤️ Contributors

- Cab-mikee ([@cab-mikee](https://github.com/cab-mikee))
- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))
- Test User ([@osintorg](https://github.com/osintorg))

## v0.8.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.8.0...main)

### 🚀 Enhancements

- **ci:** Add publish-commit workflow ([d084ecf](https://github.com/stacksjs/dtsx/commit/d084ecf))

### 📖 Documentation

- Improve dtsx docs ([fee64dd](https://github.com/stacksjs/dtsx/commit/fee64dd))
- Several minor updates ([ef24b18](https://github.com/stacksjs/dtsx/commit/ef24b18))
- Link to projects ([f24372a](https://github.com/stacksjs/dtsx/commit/f24372a))
- Improve sponsors ([7a06301](https://github.com/stacksjs/dtsx/commit/7a06301))
- Use github code theme ([34d8ecc](https://github.com/stacksjs/dtsx/commit/34d8ecc))

### 🏡 Chore

- Minor adjustments ([729d2b5](https://github.com/stacksjs/dtsx/commit/729d2b5))
- Update renovate config ([0d80cba](https://github.com/stacksjs/dtsx/commit/0d80cba))
- Improve sponsor.md ([8ce298c](https://github.com/stacksjs/dtsx/commit/8ce298c))
- Add bunfig example ([2dfd9ce](https://github.com/stacksjs/dtsx/commit/2dfd9ce))
- Use bunfig ([cebb053](https://github.com/stacksjs/dtsx/commit/cebb053))
- Improve debug logs ([ccf56ac](https://github.com/stacksjs/dtsx/commit/ccf56ac))
- Wip ([8dc5b80](https://github.com/stacksjs/dtsx/commit/8dc5b80))
- Update readme ([7d2d441](https://github.com/stacksjs/dtsx/commit/7d2d441))
- Update deps ([28e0498](https://github.com/stacksjs/dtsx/commit/28e0498))
- Sponsor changes ([6bf4424](https://github.com/stacksjs/dtsx/commit/6bf4424))
- Improve dictionary ([60f535e](https://github.com/stacksjs/dtsx/commit/60f535e))
- Add github funding ([7ff10b0](https://github.com/stacksjs/dtsx/commit/7ff10b0))
- Add stacks docs and cursor rules ([c9c4611](https://github.com/stacksjs/dtsx/commit/c9c4611))
- Update cover ([a2ea621](https://github.com/stacksjs/dtsx/commit/a2ea621))
- Bin build changes and stargazers ([75e9be5](https://github.com/stacksjs/dtsx/commit/75e9be5))
- Dep updates ([3ae7fff](https://github.com/stacksjs/dtsx/commit/3ae7fff))
- Improve build.ts and generate.ts ([029098f](https://github.com/stacksjs/dtsx/commit/029098f))

### ❤️ Contributors

- Cab-mikee ([@cab-mikee](https://github.com/cab-mikee))
- Chris ([@chrisbbreuer](https://github.com/chrisbbreuer))
- Test User ([@osintorg](https://github.com/osintorg))

## v0.7.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.7.0...main)

### 🏡 Chore

- Adjust plugin recommendations ([298c328](https://github.com/stacksjs/dtsx/commit/298c328))
- Adjust release action ([1a69215](https://github.com/stacksjs/dtsx/commit/1a69215))
- Add failing test ([c4d1510](https://github.com/stacksjs/dtsx/commit/c4d1510))
- **typo:** Fixes typo ([#26](https://github.com/stacksjs/dtsx/pull/26))
- Add two more disabled examples ([e475fe6](https://github.com/stacksjs/dtsx/commit/e475fe6))
- Improve ternary types ([e23f56b](https://github.com/stacksjs/dtsx/commit/e23f56b))
- Slightly improve output formatting ([568e84e](https://github.com/stacksjs/dtsx/commit/568e84e))
- Several minor adjustments ([b28c856](https://github.com/stacksjs/dtsx/commit/b28c856))
- Add placeholder example ([b5ffe42](https://github.com/stacksjs/dtsx/commit/b5ffe42))
- Improve output structure ([4e0296a](https://github.com/stacksjs/dtsx/commit/4e0296a))
- Adjust default/mixed import handling ([197ba16](https://github.com/stacksjs/dtsx/commit/197ba16))
- Wip ([1256d8f](https://github.com/stacksjs/dtsx/commit/1256d8f))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))
- Jyotirmoy Bandyopadhayaya ([@BRAVO68WEB](http://github.com/BRAVO68WEB))

## v0.6.2...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.6.2...main)

### 🏡 Chore

- Update dtsx plugin ([f413a80](https://github.com/stacksjs/dtsx/commit/f413a80))
- Adjust readme ([14eea76](https://github.com/stacksjs/dtsx/commit/14eea76))
- Improve export processing ([2dd4d30](https://github.com/stacksjs/dtsx/commit/2dd4d30))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.6.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.6.1...main)

### 🏡 Chore

- Improve branded type handling ([3df7622](https://github.com/stacksjs/dtsx/commit/3df7622))
- Add example test 4 & 5 ([73d0659](https://github.com/stacksjs/dtsx/commit/73d0659))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.6.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.6.0...main)

### 🏡 Chore

- Adjust changelog ([dfdf3cc](https://github.com/stacksjs/dtsx/commit/dfdf3cc))
- Couple minor fixes ([cf0928f](https://github.com/stacksjs/dtsx/commit/cf0928f))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.5.4...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.5.4...main)

### 🏡 Chore

- Add tests ([ba4db2f](https://github.com/stacksjs/dtsx/commit/ba4db2f))
- Adjust error message ([408ea3a](https://github.com/stacksjs/dtsx/commit/408ea3a))
- Add changelog ([bcfcd63](https://github.com/stacksjs/dtsx/commit/bcfcd63))
- Remove @ts-expect-error ([a90462f](https://github.com/stacksjs/dtsx/commit/a90462f))
- Check nested tsconfigs ([60582af](https://github.com/stacksjs/dtsx/commit/60582af))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.5.3...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.5.3...main)

### 🏡 Chore

- Wip ([fdbb721](https://github.com/stacksjs/dtsx/commit/fdbb721))
- Improve `trackTypeUsage` ([0691934](https://github.com/stacksjs/dtsx/commit/0691934))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.5.2...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.5.2...main)

### 🏡 Chore

- Update `bun-plugin-dtsx` ([0d85166](https://github.com/stacksjs/dtsx/commit/0d85166))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.5.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.5.1...main)

### 🏡 Chore

- Resolve lint errors ([fa023d4](https://github.com/stacksjs/dtsx/commit/fa023d4))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.5.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.5.0...main)

### 🏡 Chore

- Fix lint issues ([6d8ba64](https://github.com/stacksjs/dtsx/commit/6d8ba64))
- Add some jsdocs ([de495ee](https://github.com/stacksjs/dtsx/commit/de495ee))
- Add two examples ([0e996ab](https://github.com/stacksjs/dtsx/commit/0e996ab))
- Remove unused script ([c2ecc45](https://github.com/stacksjs/dtsx/commit/c2ecc45))
- Several minor adjustments ([a6ef9a1](https://github.com/stacksjs/dtsx/commit/a6ef9a1))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.4.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.4.0...main)

### 🏡 Chore

- Remove unused tests ([b312746](https://github.com/stacksjs/dtsx/commit/b312746))
- Code cleanup ([e218652](https://github.com/stacksjs/dtsx/commit/e218652))
- Add example 2 ([3ae49be](https://github.com/stacksjs/dtsx/commit/3ae49be))
- Wip ([9cf9a18](https://github.com/stacksjs/dtsx/commit/9cf9a18))
- Wip ([91cb55f](https://github.com/stacksjs/dtsx/commit/91cb55f))
- Wip ([bfc96c1](https://github.com/stacksjs/dtsx/commit/bfc96c1))
- Wip ([8f455e1](https://github.com/stacksjs/dtsx/commit/8f455e1))
- Wip ([d9ed8a1](https://github.com/stacksjs/dtsx/commit/d9ed8a1))
- Wip ([cfc3831](https://github.com/stacksjs/dtsx/commit/cfc3831))
- Wip ([8dbb04c](https://github.com/stacksjs/dtsx/commit/8dbb04c))
- Wip ([928842d](https://github.com/stacksjs/dtsx/commit/928842d))
- Wip ([524af20](https://github.com/stacksjs/dtsx/commit/524af20))
- Wip ([3a19f8b](https://github.com/stacksjs/dtsx/commit/3a19f8b))
- Wip ([7833930](https://github.com/stacksjs/dtsx/commit/7833930))
- Wip ([8d7e1cc](https://github.com/stacksjs/dtsx/commit/8d7e1cc))
- Wip ([a6d9afa](https://github.com/stacksjs/dtsx/commit/a6d9afa))
- Wip ([161dc9a](https://github.com/stacksjs/dtsx/commit/161dc9a))
- Wip ([db92cdd](https://github.com/stacksjs/dtsx/commit/db92cdd))
- Wip ([1ccd221](https://github.com/stacksjs/dtsx/commit/1ccd221))
- Wip ([a7e6e7f](https://github.com/stacksjs/dtsx/commit/a7e6e7f))
- Wip ([864627e](https://github.com/stacksjs/dtsx/commit/864627e))
- Wip ([55f7e49](https://github.com/stacksjs/dtsx/commit/55f7e49))
- Wip ([a0347c5](https://github.com/stacksjs/dtsx/commit/a0347c5))
- Wip ([9cd4e4e](https://github.com/stacksjs/dtsx/commit/9cd4e4e))
- Wip ([64e8811](https://github.com/stacksjs/dtsx/commit/64e8811))
- Wip ([a93b244](https://github.com/stacksjs/dtsx/commit/a93b244))
- Wip ([90af188](https://github.com/stacksjs/dtsx/commit/90af188))
- Wip ([184099e](https://github.com/stacksjs/dtsx/commit/184099e))
- Wip ([c2f18b0](https://github.com/stacksjs/dtsx/commit/c2f18b0))
- Wip ([35bff54](https://github.com/stacksjs/dtsx/commit/35bff54))
- Wip ([ef13eee](https://github.com/stacksjs/dtsx/commit/ef13eee))
- Wip ([845a982](https://github.com/stacksjs/dtsx/commit/845a982))
- Wip ([63be9e3](https://github.com/stacksjs/dtsx/commit/63be9e3))
- Wip ([5326f73](https://github.com/stacksjs/dtsx/commit/5326f73))
- Wip ([d274699](https://github.com/stacksjs/dtsx/commit/d274699))
- Wip ([3cc9f12](https://github.com/stacksjs/dtsx/commit/3cc9f12))
- Wip ([bc5a88a](https://github.com/stacksjs/dtsx/commit/bc5a88a))
- Wip ([4f09533](https://github.com/stacksjs/dtsx/commit/4f09533))
- Wip ([04012b7](https://github.com/stacksjs/dtsx/commit/04012b7))
- Wip ([e17362a](https://github.com/stacksjs/dtsx/commit/e17362a))
- Wip ([efb6e86](https://github.com/stacksjs/dtsx/commit/efb6e86))
- Wip ([752fc35](https://github.com/stacksjs/dtsx/commit/752fc35))
- Wip ([d74fcee](https://github.com/stacksjs/dtsx/commit/d74fcee))
- Wip ([9497d6f](https://github.com/stacksjs/dtsx/commit/9497d6f))
- Wip ([7e3207f](https://github.com/stacksjs/dtsx/commit/7e3207f))
- Wip ([3bd5594](https://github.com/stacksjs/dtsx/commit/3bd5594))
- Wip ([eb80c40](https://github.com/stacksjs/dtsx/commit/eb80c40))
- Wip ([7a93677](https://github.com/stacksjs/dtsx/commit/7a93677))
- Wip ([25bad46](https://github.com/stacksjs/dtsx/commit/25bad46))
- Wip ([9be5305](https://github.com/stacksjs/dtsx/commit/9be5305))
- Wip ([8fd07e8](https://github.com/stacksjs/dtsx/commit/8fd07e8))
- Wip ([0e5506d](https://github.com/stacksjs/dtsx/commit/0e5506d))
- Wip ([5fe77c2](https://github.com/stacksjs/dtsx/commit/5fe77c2))
- Wip ([46c9738](https://github.com/stacksjs/dtsx/commit/46c9738))
- Wip ([bfee39d](https://github.com/stacksjs/dtsx/commit/bfee39d))
- Wip ([9593749](https://github.com/stacksjs/dtsx/commit/9593749))
- Wip ([b6d90c2](https://github.com/stacksjs/dtsx/commit/b6d90c2))
- Wip ([9c05c88](https://github.com/stacksjs/dtsx/commit/9c05c88))
- Wip ([e892723](https://github.com/stacksjs/dtsx/commit/e892723))
- Wip ([3420eb0](https://github.com/stacksjs/dtsx/commit/3420eb0))
- Wip ([dfc8cb2](https://github.com/stacksjs/dtsx/commit/dfc8cb2))
- Wip ([5ca36da](https://github.com/stacksjs/dtsx/commit/5ca36da))
- Wip ([cfdf372](https://github.com/stacksjs/dtsx/commit/cfdf372))
- Wip ([f1a8c70](https://github.com/stacksjs/dtsx/commit/f1a8c70))
- Wip ([764b967](https://github.com/stacksjs/dtsx/commit/764b967))
- Wip ([b018295](https://github.com/stacksjs/dtsx/commit/b018295))
- Wip ([8fe72b0](https://github.com/stacksjs/dtsx/commit/8fe72b0))
- Wip ([62f0bc9](https://github.com/stacksjs/dtsx/commit/62f0bc9))
- Wip ([be4fe59](https://github.com/stacksjs/dtsx/commit/be4fe59))
- Wip ([9c11f7a](https://github.com/stacksjs/dtsx/commit/9c11f7a))
- Wip ([75afa55](https://github.com/stacksjs/dtsx/commit/75afa55))
- Wip ([1e6a590](https://github.com/stacksjs/dtsx/commit/1e6a590))
- Wip ([3fbbdd5](https://github.com/stacksjs/dtsx/commit/3fbbdd5))
- Wip ([294ee81](https://github.com/stacksjs/dtsx/commit/294ee81))
- Wip ([4cf18c5](https://github.com/stacksjs/dtsx/commit/4cf18c5))
- Wip ([ece5654](https://github.com/stacksjs/dtsx/commit/ece5654))
- Wip ([34b637c](https://github.com/stacksjs/dtsx/commit/34b637c))
- Improve `as const` handling ([fa2ea83](https://github.com/stacksjs/dtsx/commit/fa2ea83))
- Wip ([01dc5cb](https://github.com/stacksjs/dtsx/commit/01dc5cb))
- Wip ([64851ec](https://github.com/stacksjs/dtsx/commit/64851ec))
- Wip ([cae2210](https://github.com/stacksjs/dtsx/commit/cae2210))
- Wip ([b7db6c1](https://github.com/stacksjs/dtsx/commit/b7db6c1))
- Wip ([1bd6deb](https://github.com/stacksjs/dtsx/commit/1bd6deb))
- Wip ([63f7e4f](https://github.com/stacksjs/dtsx/commit/63f7e4f))
- Wip ([3fd45d3](https://github.com/stacksjs/dtsx/commit/3fd45d3))
- Wip ([6ecbe9e](https://github.com/stacksjs/dtsx/commit/6ecbe9e))
- Wip ([a516408](https://github.com/stacksjs/dtsx/commit/a516408))
- Wip ([a22e238](https://github.com/stacksjs/dtsx/commit/a22e238))
- Wip ([aff343c](https://github.com/stacksjs/dtsx/commit/aff343c))
- Wip ([d28d9dd](https://github.com/stacksjs/dtsx/commit/d28d9dd))
- Wip ([db1a261](https://github.com/stacksjs/dtsx/commit/db1a261))
- Wip ([3b12b44](https://github.com/stacksjs/dtsx/commit/3b12b44))
- Wip ([6786b14](https://github.com/stacksjs/dtsx/commit/6786b14))
- Wip ([c2f82a4](https://github.com/stacksjs/dtsx/commit/c2f82a4))
- Wip ([91a5a8e](https://github.com/stacksjs/dtsx/commit/91a5a8e))
- Wip ([1511b1a](https://github.com/stacksjs/dtsx/commit/1511b1a))
- Wip ([e7d9d4f](https://github.com/stacksjs/dtsx/commit/e7d9d4f))
- Wip ([aeeb237](https://github.com/stacksjs/dtsx/commit/aeeb237))
- Wip ([efd05fc](https://github.com/stacksjs/dtsx/commit/efd05fc))
- Wip ([52fb5c6](https://github.com/stacksjs/dtsx/commit/52fb5c6))
- Wip ([b7f8212](https://github.com/stacksjs/dtsx/commit/b7f8212))
- Wip ([a958eb5](https://github.com/stacksjs/dtsx/commit/a958eb5))
- Wip ([b3dcb31](https://github.com/stacksjs/dtsx/commit/b3dcb31))
- Wip ([2710821](https://github.com/stacksjs/dtsx/commit/2710821))
- Wip ([a4ac02d](https://github.com/stacksjs/dtsx/commit/a4ac02d))
- Wip ([8655dca](https://github.com/stacksjs/dtsx/commit/8655dca))
- Wip ([0294627](https://github.com/stacksjs/dtsx/commit/0294627))
- Wip ([36e997b](https://github.com/stacksjs/dtsx/commit/36e997b))
- Wip ([57d017d](https://github.com/stacksjs/dtsx/commit/57d017d))
- Wip ([00fb715](https://github.com/stacksjs/dtsx/commit/00fb715))
- Wip ([df30cd0](https://github.com/stacksjs/dtsx/commit/df30cd0))

### ❤️ Contributors

- Chris ([@chrisbbreuer](http://github.com/chrisbbreuer))

## v0.3.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.3.0...main)

### 🚀 Enhancements

- Handle default export ([f7a9abd](https://github.com/stacksjs/dtsx/commit/f7a9abd))

### 🏡 Chore

- Add `example-6` ([1e65061](https://github.com/stacksjs/dtsx/commit/1e65061))
- Ensure generated dir is emptied ([3be1fcf](https://github.com/stacksjs/dtsx/commit/3be1fcf))
- Add more tests ([f8caae7](https://github.com/stacksjs/dtsx/commit/f8caae7))
- Wip ([d8ea411](https://github.com/stacksjs/dtsx/commit/d8ea411))
- Wip ([60d190c](https://github.com/stacksjs/dtsx/commit/60d190c))
- Wip ([3c44dba](https://github.com/stacksjs/dtsx/commit/3c44dba))
- Wip ([7245f8b](https://github.com/stacksjs/dtsx/commit/7245f8b))
- Wip ([bc11fd4](https://github.com/stacksjs/dtsx/commit/bc11fd4))
- Wip ([ddb23d1](https://github.com/stacksjs/dtsx/commit/ddb23d1))
- Wip ([0bec3d9](https://github.com/stacksjs/dtsx/commit/0bec3d9))
- Wip ([9c11ad7](https://github.com/stacksjs/dtsx/commit/9c11ad7))
- Wip ([414908d](https://github.com/stacksjs/dtsx/commit/414908d))
- Wip ([65638e7](https://github.com/stacksjs/dtsx/commit/65638e7))
- Wip ([26a33bb](https://github.com/stacksjs/dtsx/commit/26a33bb))
- Wip ([9626ab3](https://github.com/stacksjs/dtsx/commit/9626ab3))
- Wip ([1de0a20](https://github.com/stacksjs/dtsx/commit/1de0a20))
- Wip ([cad86bf](https://github.com/stacksjs/dtsx/commit/cad86bf))
- Wip ([19b0abf](https://github.com/stacksjs/dtsx/commit/19b0abf))
- Wip ([05ba6d0](https://github.com/stacksjs/dtsx/commit/05ba6d0))
- Wip ([382d80f](https://github.com/stacksjs/dtsx/commit/382d80f))
- Wip ([61a188a](https://github.com/stacksjs/dtsx/commit/61a188a))
- Wip ([c5125b2](https://github.com/stacksjs/dtsx/commit/c5125b2))
- Wip ([359bea6](https://github.com/stacksjs/dtsx/commit/359bea6))
- Wip ([d45a5de](https://github.com/stacksjs/dtsx/commit/d45a5de))
- Wip ([d079742](https://github.com/stacksjs/dtsx/commit/d079742))
- Wip ([c71dccd](https://github.com/stacksjs/dtsx/commit/c71dccd))
- Wip ([8aca257](https://github.com/stacksjs/dtsx/commit/8aca257))
- Wip ([ffae900](https://github.com/stacksjs/dtsx/commit/ffae900))
- Wip ([f4c17f2](https://github.com/stacksjs/dtsx/commit/f4c17f2))
- Wip ([d5be422](https://github.com/stacksjs/dtsx/commit/d5be422))
- Wip ([6cdeeab](https://github.com/stacksjs/dtsx/commit/6cdeeab))
- Wip ([c44e042](https://github.com/stacksjs/dtsx/commit/c44e042))
- Wip ([9f33cf4](https://github.com/stacksjs/dtsx/commit/9f33cf4))
- Wip ([53468ea](https://github.com/stacksjs/dtsx/commit/53468ea))
- Wip ([c00745b](https://github.com/stacksjs/dtsx/commit/c00745b))
- Wip ([d2b839b](https://github.com/stacksjs/dtsx/commit/d2b839b))
- Wip ([27898d4](https://github.com/stacksjs/dtsx/commit/27898d4))
- Wip ([23937c3](https://github.com/stacksjs/dtsx/commit/23937c3))
- Wip ([98a7bd6](https://github.com/stacksjs/dtsx/commit/98a7bd6))
- Wip ([84c687e](https://github.com/stacksjs/dtsx/commit/84c687e))
- Wip ([0552414](https://github.com/stacksjs/dtsx/commit/0552414))
- Wip ([d2ab838](https://github.com/stacksjs/dtsx/commit/d2ab838))
- Wip ([14dada6](https://github.com/stacksjs/dtsx/commit/14dada6))
- Wip ([bd0940d](https://github.com/stacksjs/dtsx/commit/bd0940d))
- Wip ([7235b4c](https://github.com/stacksjs/dtsx/commit/7235b4c))
- Wip ([10d9089](https://github.com/stacksjs/dtsx/commit/10d9089))
- Wip ([594671c](https://github.com/stacksjs/dtsx/commit/594671c))
- Wip ([4704436](https://github.com/stacksjs/dtsx/commit/4704436))
- Wip ([03e59cb](https://github.com/stacksjs/dtsx/commit/03e59cb))
- Wip ([ab7b1e3](https://github.com/stacksjs/dtsx/commit/ab7b1e3))
- Wip ([e8f52a9](https://github.com/stacksjs/dtsx/commit/e8f52a9))
- Wip ([4d49453](https://github.com/stacksjs/dtsx/commit/4d49453))
- Wip ([4714cca](https://github.com/stacksjs/dtsx/commit/4714cca))
- Wip ([cb2e1d4](https://github.com/stacksjs/dtsx/commit/cb2e1d4))
- Wip ([5a93a7f](https://github.com/stacksjs/dtsx/commit/5a93a7f))
- Wip ([fc45d68](https://github.com/stacksjs/dtsx/commit/fc45d68))
- Wip ([95ffea6](https://github.com/stacksjs/dtsx/commit/95ffea6))
- Wip ([5b2042a](https://github.com/stacksjs/dtsx/commit/5b2042a))
- Wip ([87157e0](https://github.com/stacksjs/dtsx/commit/87157e0))
- Wip ([cbce3c1](https://github.com/stacksjs/dtsx/commit/cbce3c1))
- Wip ([65ce8dd](https://github.com/stacksjs/dtsx/commit/65ce8dd))
- Wip ([7d8b374](https://github.com/stacksjs/dtsx/commit/7d8b374))
- Wip ([95c4b6d](https://github.com/stacksjs/dtsx/commit/95c4b6d))
- Wip ([357e385](https://github.com/stacksjs/dtsx/commit/357e385))
- Wip ([6936767](https://github.com/stacksjs/dtsx/commit/6936767))
- Wip ([61961a2](https://github.com/stacksjs/dtsx/commit/61961a2))
- Wip ([93af5dd](https://github.com/stacksjs/dtsx/commit/93af5dd))
- Wip ([31f8f9f](https://github.com/stacksjs/dtsx/commit/31f8f9f))
- Wip ([ebba5f7](https://github.com/stacksjs/dtsx/commit/ebba5f7))
- Wip ([32188de](https://github.com/stacksjs/dtsx/commit/32188de))
- Wip ([e06753d](https://github.com/stacksjs/dtsx/commit/e06753d))
- Wip ([e73671d](https://github.com/stacksjs/dtsx/commit/e73671d))
- Wip ([1533ddf](https://github.com/stacksjs/dtsx/commit/1533ddf))
- Wip ([f51f28f](https://github.com/stacksjs/dtsx/commit/f51f28f))
- Wip ([1a8a76e](https://github.com/stacksjs/dtsx/commit/1a8a76e))
- Wip ([73d453e](https://github.com/stacksjs/dtsx/commit/73d453e))
- Wip ([381b121](https://github.com/stacksjs/dtsx/commit/381b121))
- Wip ([619dfa2](https://github.com/stacksjs/dtsx/commit/619dfa2))
- Wip ([2b87a9b](https://github.com/stacksjs/dtsx/commit/2b87a9b))
- Wip ([6c9e509](https://github.com/stacksjs/dtsx/commit/6c9e509))
- Wip ([38c8c80](https://github.com/stacksjs/dtsx/commit/38c8c80))
- Wip ([1cea1fe](https://github.com/stacksjs/dtsx/commit/1cea1fe))
- Wip ([d25a710](https://github.com/stacksjs/dtsx/commit/d25a710))
- Wip ([017a250](https://github.com/stacksjs/dtsx/commit/017a250))
- Wip ([d754d9c](https://github.com/stacksjs/dtsx/commit/d754d9c))
- Wip ([8ca41d5](https://github.com/stacksjs/dtsx/commit/8ca41d5))
- Wip ([f46c849](https://github.com/stacksjs/dtsx/commit/f46c849))
- Wip ([54e763e](https://github.com/stacksjs/dtsx/commit/54e763e))
- Wip ([d932a45](https://github.com/stacksjs/dtsx/commit/d932a45))
- Wip ([3d8a35f](https://github.com/stacksjs/dtsx/commit/3d8a35f))
- Wip ([e83ce80](https://github.com/stacksjs/dtsx/commit/e83ce80))
- Wip ([a196117](https://github.com/stacksjs/dtsx/commit/a196117))
- Wip ([c422afb](https://github.com/stacksjs/dtsx/commit/c422afb))
- Wip ([1e863e2](https://github.com/stacksjs/dtsx/commit/1e863e2))
- Wip ([3464760](https://github.com/stacksjs/dtsx/commit/3464760))
- Wip ([9e36c08](https://github.com/stacksjs/dtsx/commit/9e36c08))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.2.2...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.2.2...main)

### 🏡 Chore

- Extract adjustments ([3cc76b5](https://github.com/stacksjs/dtsx/commit/3cc76b5))
- Resolve lint errors ([3b1d97c](https://github.com/stacksjs/dtsx/commit/3b1d97c))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.2.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.2.1...main)

### 🏡 Chore

- Remove `c12` dep ([e9d6a1b](https://github.com/stacksjs/dtsx/commit/e9d6a1b))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.2.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.2.0...main)

### 🏡 Chore

- Improve the readme ([aa6c02a](https://github.com/stacksjs/dtsx/commit/aa6c02a))
- Remove unused dep ([03d57bb](https://github.com/stacksjs/dtsx/commit/03d57bb))
- Improve readme ([b156264](https://github.com/stacksjs/dtsx/commit/b156264))
- Adjust readme ([31c72bb](https://github.com/stacksjs/dtsx/commit/31c72bb))
- Ensure dist is deleted ([a61e051](https://github.com/stacksjs/dtsx/commit/a61e051))
- Wip ([9e54629](https://github.com/stacksjs/dtsx/commit/9e54629))
- Minify build ([c4c5d56](https://github.com/stacksjs/dtsx/commit/c4c5d56))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.1.1...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.1.1...main)

### 🚀 Enhancements

- Add binaries ([1e3eec3](https://github.com/stacksjs/dtsx/commit/1e3eec3))

### 🏡 Chore

- Rename package ([05948f1](https://github.com/stacksjs/dtsx/commit/05948f1))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.1.0...main

[compare changes](https://github.com/stacksjs/dtsx/compare/v0.1.0...main)

### 🏡 Chore

- Add `dtsx` bin to gitignore ([abc38dc](https://github.com/stacksjs/dtsx/commit/abc38dc))
- Rely on `prepublishOnly` ([143d499](https://github.com/stacksjs/dtsx/commit/143d499))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## ...main

### 🏡 Chore

- Wip ([b81e275](https://github.com/stacksjs/dtsx/commit/b81e275))
- Wip ([083d9bc](https://github.com/stacksjs/dtsx/commit/083d9bc))
- Wip ([f3fec05](https://github.com/stacksjs/dtsx/commit/f3fec05))
- Wip ([5bbae44](https://github.com/stacksjs/dtsx/commit/5bbae44))
- Wip ([a92e32b](https://github.com/stacksjs/dtsx/commit/a92e32b))
- Wip ([caedf34](https://github.com/stacksjs/dtsx/commit/caedf34))
- Wip ([78f51b3](https://github.com/stacksjs/dtsx/commit/78f51b3))
- Wip ([5d17c51](https://github.com/stacksjs/dtsx/commit/5d17c51))
- Wip ([ea4cba6](https://github.com/stacksjs/dtsx/commit/ea4cba6))
- Wip ([6bd1502](https://github.com/stacksjs/dtsx/commit/6bd1502))
- Wip ([d3a42cf](https://github.com/stacksjs/dtsx/commit/d3a42cf))
- Wip ([8598729](https://github.com/stacksjs/dtsx/commit/8598729))
- Wip ([c1dbbde](https://github.com/stacksjs/dtsx/commit/c1dbbde))
- Wip ([08f015a](https://github.com/stacksjs/dtsx/commit/08f015a))
- Wip ([98f08ef](https://github.com/stacksjs/dtsx/commit/98f08ef))
- Wip ([b3f3882](https://github.com/stacksjs/dtsx/commit/b3f3882))
- Wip ([35d193f](https://github.com/stacksjs/dtsx/commit/35d193f))
- Wip ([7672e85](https://github.com/stacksjs/dtsx/commit/7672e85))
- Wip ([7c2ced6](https://github.com/stacksjs/dtsx/commit/7c2ced6))
- Wip ([f15f20c](https://github.com/stacksjs/dtsx/commit/f15f20c))
- Wip ([75233fa](https://github.com/stacksjs/dtsx/commit/75233fa))
- Wip ([f2fc599](https://github.com/stacksjs/dtsx/commit/f2fc599))
- Wip ([c81df0a](https://github.com/stacksjs/dtsx/commit/c81df0a))
- Wip ([6b8bb5b](https://github.com/stacksjs/dtsx/commit/6b8bb5b))
- Wip ([ea6b0a0](https://github.com/stacksjs/dtsx/commit/ea6b0a0))
- Wip ([77daa03](https://github.com/stacksjs/dtsx/commit/77daa03))
- Wip ([f138e2d](https://github.com/stacksjs/dtsx/commit/f138e2d))
- Wip ([fc7283c](https://github.com/stacksjs/dtsx/commit/fc7283c))
- Wip ([1aa14fd](https://github.com/stacksjs/dtsx/commit/1aa14fd))
- Wip ([8db4670](https://github.com/stacksjs/dtsx/commit/8db4670))
- Wip ([a1d0cf4](https://github.com/stacksjs/dtsx/commit/a1d0cf4))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## v0.0.1...main

[compare changes](https://github.com/stacksjs/reverse-proxy/compare/v0.0.1...main)

### 🏡 Chore

- Wip ([c5e31d5](https://github.com/stacksjs/reverse-proxy/commit/c5e31d5))
- Wip ([6020df1](https://github.com/stacksjs/reverse-proxy/commit/6020df1))
- Wip ([be3dde1](https://github.com/stacksjs/reverse-proxy/commit/be3dde1))
- Wip ([e9e0feb](https://github.com/stacksjs/reverse-proxy/commit/e9e0feb))
- Wip ([383854c](https://github.com/stacksjs/reverse-proxy/commit/383854c))
- Wip ([363445b](https://github.com/stacksjs/reverse-proxy/commit/363445b))
- Add `rp` ([beced3c](https://github.com/stacksjs/reverse-proxy/commit/beced3c))
- Wip ([99cf0df](https://github.com/stacksjs/reverse-proxy/commit/99cf0df))
- Wip ([c9341a4](https://github.com/stacksjs/reverse-proxy/commit/c9341a4))
- Use `bun publish` ([6f6ae9d](https://github.com/stacksjs/reverse-proxy/commit/6f6ae9d))
- Add tests ([da19c51](https://github.com/stacksjs/reverse-proxy/commit/da19c51))
- Ignore docs cache ([81f2296](https://github.com/stacksjs/reverse-proxy/commit/81f2296))
- Use bunx ([ec65717](https://github.com/stacksjs/reverse-proxy/commit/ec65717))
- Adjust examples ([d4745fc](https://github.com/stacksjs/reverse-proxy/commit/d4745fc))
- Adjust build process ([1e5c63c](https://github.com/stacksjs/reverse-proxy/commit/1e5c63c))
- Remove postcompile ([52a9bc6](https://github.com/stacksjs/reverse-proxy/commit/52a9bc6))
- Remove lint:fix-unsafe ([91ad947](https://github.com/stacksjs/reverse-proxy/commit/91ad947))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

## ...main

### 🏡 Chore

- Initial commit ([beb4d96](https://github.com/stacksjs/reverse-proxy/commit/beb4d96))
- Wip ([8e3fce6](https://github.com/stacksjs/reverse-proxy/commit/8e3fce6))
- Wip ([bbb6783](https://github.com/stacksjs/reverse-proxy/commit/bbb6783))
- Wip ([2cfb363](https://github.com/stacksjs/reverse-proxy/commit/2cfb363))
- Wip ([6bb85ac](https://github.com/stacksjs/reverse-proxy/commit/6bb85ac))
- Wip ([602c9e1](https://github.com/stacksjs/reverse-proxy/commit/602c9e1))
- Wip ([5986105](https://github.com/stacksjs/reverse-proxy/commit/5986105))
- Wip ([c2bfec6](https://github.com/stacksjs/reverse-proxy/commit/c2bfec6))
- Wip ([454dd58](https://github.com/stacksjs/reverse-proxy/commit/454dd58))
- Wip ([b55ae41](https://github.com/stacksjs/reverse-proxy/commit/b55ae41))
- Wip ([e2f1350](https://github.com/stacksjs/reverse-proxy/commit/e2f1350))
- Wip ([61b2aa5](https://github.com/stacksjs/reverse-proxy/commit/61b2aa5))
- Wip ([a80283b](https://github.com/stacksjs/reverse-proxy/commit/a80283b))
- Wip ([97b9b16](https://github.com/stacksjs/reverse-proxy/commit/97b9b16))
- Wip ([fc8d633](https://github.com/stacksjs/reverse-proxy/commit/fc8d633))
- Wip ([e924f9c](https://github.com/stacksjs/reverse-proxy/commit/e924f9c))
- Wip ([249e8fa](https://github.com/stacksjs/reverse-proxy/commit/249e8fa))
- Wip ([1045bb1](https://github.com/stacksjs/reverse-proxy/commit/1045bb1))
- Wip ([c0a8bad](https://github.com/stacksjs/reverse-proxy/commit/c0a8bad))
- Wip ([f28b118](https://github.com/stacksjs/reverse-proxy/commit/f28b118))
- Wip ([712a5bf](https://github.com/stacksjs/reverse-proxy/commit/712a5bf))
- Wip ([2786e8d](https://github.com/stacksjs/reverse-proxy/commit/2786e8d))
- Wip ([1290366](https://github.com/stacksjs/reverse-proxy/commit/1290366))
- Wip ([030a8b7](https://github.com/stacksjs/reverse-proxy/commit/030a8b7))
- Wip ([2116f75](https://github.com/stacksjs/reverse-proxy/commit/2116f75))
- Wip ([5352f7a](https://github.com/stacksjs/reverse-proxy/commit/5352f7a))
- Wip ([1b99dd0](https://github.com/stacksjs/reverse-proxy/commit/1b99dd0))

### ❤️ Contributors

- Chris <chrisbreuer93@gmail.com>

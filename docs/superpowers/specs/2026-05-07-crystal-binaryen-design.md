# Crystal Binaryen shard — design

Status: **tier-1 implemented as of 2026-05-07.** Living document; updated to reflect what was actually built.
Date: 2026-05-07
Author: bcardiff (with Claude)

## Goal

Provide a Crystal shard that wraps [binaryen-c](https://github.com/WebAssembly/binaryen) so Crystal programs can build, parse, validate, optimize, and emit WebAssembly modules.

The shard ships in two layers:

1. A `lib LibBinaryen` FFI layer covering the binaryen-c surface we need, with correct return types.
2. An idiomatic `Binaryen::*` Crystal API on top, presenting binaryen's concepts as Crystal classes/structs/enums and following stdlib conventions.

The long-term target is **coverage parity** with `binaryen-c.h`. Tier-1 (this release) is hand-curated and covers ~80 functions — enough to emit working WASM modules. Tier-2 and tier-3 are deferred (see "Coverage tiers" and "Bindings pipeline" below).

## Non-goals

- Executing the emitted WebAssembly. (The shard does not embed or depend on a wasm runtime.)
- A higher-level "Crystal-to-WASM" compiler frontend. The shard is the codegen substrate, not a compiler.
- Hiding native semantics behind unrelated abstractions. The wrapper is idiomatic, but it stays close to binaryen's mental model.

## Prior art and inspirations

**Crystal ecosystem**

- `bcardiff/crystal-fswatch` — the original template: a `crystal_lib`-driven generator with a small `sed` post-process pipeline. We adopted this *intent* (a generated raw layer + idiomatic facade), but discovered during implementation that `crystal_lib` drops return types on most binaryen-c functions, so v0.1 falls back to hand-curated declarations. The generator scripts remain in the repo as scaffolding for future regeneration.
- `crystal-lang/crystal-db` — source of the `Disposable` mixin pattern. Replicated on `Binaryen::Module`.
- The Crystal compiler's own `LLVM::*` wrapper — closest analogue: a hand-curated `lib` block plus thin OO classes wrapping a large C codegen API. Primary stylistic reference for naming and layering.
- `crystal-lang/openssl`, `crystal-lang/sqlite3.cr` — confirm the "raw lib + idiomatic facade" split as the standard ecosystem norm.
- `crystal-lang/crystal_lib` — libclang-driven binding generator; carried as a development dependency for future regeneration work.

**Binaryen wrappers in other OOP languages**

- `binaryen-rs` (Rust, pepyakin) — `binaryen-sys` (bindgen-generated) + a safe `binaryen` wrapper with RAII for module disposal. Validates the two-layer architecture.
- `binaryen.js` (official) — `Module` with namespaced operation accessors: `module.i32.add(a, b)`. We mirror this namespacing in the small block DSL (`fn.i32.add(...)`), not in the main mirror layer.
- Python and Go wrappers exist but are thinner and more hand-curated.

## Design criteria

1. **Parity, not opinion.** Every public binaryen-c function maps to *something* in the shard — preferably an idiomatic wrapper method, otherwise raw `LibBinaryen.foo` access. We do not silently omit features.
2. **Two clean layers.** Wrapper code never speaks to native pointers directly; the raw layer never imports the wrapper layer. The raw layer is loaded by default, but power users opt in via `require "binaryen/raw"` for a stable handle.
3. **Tiered coverage with graceful degradation.** Tier-1 ships hand-curated for correctness; tier-2/3 are deferred until either the generator improves or those tiers are explicitly hand-curated. Coverage gaps are visible (the lib block is a single readable file) rather than silent.
4. **Crystal stdlib feel.** Block forms (`Module.open { ... }`), `?`/`!` method pairs, exceptions for failures, enums for closed sets, `Slice(UInt8)` for byte buffers, `IO`-friendly variants on serializers.
5. **Lossless raw access.** Power users can call `LibBinaryen.foo` directly when the wrapper doesn't yet cover what they need.

### Coverage tiers

- **Tier 1 (v0.1, this release):** module create/dispose/parse/read; value types (`i32/i64/f32/f64`, `funcref/externref/anyref/none/auto/unreachable`); tuples; literals (`i32/i64/f32/f64`); MVP arithmetic/comparison ops; expressions (const, local.get/set/tee, global.get/set, binary, unary, select, block, if, loop, br, br_table, call, return_, nop, unreachable); module declarations (add_function, add_function_export, add_function_import, add_global, add_memory); features bitset; validate; optimize; run_passes; write/read text+binary (with `IO` overloads). Enough to emit working WASM.
- **Tier 2 (deferred):** features behind `BinaryenSetFeature` flags — bulk memory, sign-ext (multivalue is in tier-1 via `Type[...]`), reference types, tail calls, exception handling, atomics, SIMD, table operations, element segments, call_indirect, tags.
- **Tier 3 (deferred):** GC types, `TypeBuilder`, `Relooper`, `ExpressionRunner`, ESM exports, stack IR, side-effect analysis (`SideEffects`), expression introspection (`ExpressionId`).

Tier-2 and tier-3 functions can be added to the hand-curated `lib_binaryen.cr` and a wrapper as needs arise.

## Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│  src/binaryen/dsl.cr      (optional block DSL — examples only)   │
├──────────────────────────────────────────────────────────────────┤
│  src/binaryen.cr          (entry point)                          │
│  src/binaryen/{module,type,literal,op,expression,function,       │
│                features,disposable,error}.cr  (wrapper layer)    │
│  src/binaryen/module/{expressions,declarations,serialize}.cr     │
├──────────────────────────────────────────────────────────────────┤
│  src/binaryen/lib_binaryen.cr   (lib LibBinaryen — hand-curated) │
│  src/binaryen/raw.cr            (opt-in re-export)               │
├──────────────────────────────────────────────────────────────────┤
│  scripts/lib_binaryen.cr        (skeleton — kept for future)     │
│  scripts/generate.sh            (deferred — see below)           │
└──────────────────────────────────────────────────────────────────┘

Native:  -lbinaryen  (libbinaryen.dylib / .so)
         No pkg-config; located via env var, devenv/nix, or system path.
```

The wrapper layer is the only thing application code touches. The raw layer is reachable via `LibBinaryen.foo` after `require "binaryen"`; power users wanting a stable, explicit handle can `require "binaryen/raw"`.

## Bindings pipeline

**Original plan (deferred):** `crystal_lib` parses `binaryen-c.h` via libclang, emits `lib LibBinaryen` text, `sed` patches known glitches, output committed. Modeled after `bcardiff/crystal-fswatch`.

**What actually happened:** `crystal_lib` dropped return types on **~1290 of 1381** binaryen-c functions — every function returning a `BinaryenXxxRef` (which is `wasm::Xxx*` in C++) got emitted with no return type, defaulting to `Void`. That makes the file useless for the wrapper layer (e.g., `LibBinaryen.module_create` returns nothing instead of a module ref). A pure-`sed` recovery wasn't safe (would assign fake `UInt64` returns to legitimately-void C functions), and a post-processor consulting binaryen-c.h was more tooling than tier-1 needed.

**What we did instead:** the file at `src/binaryen/lib_binaryen.cr` is **hand-curated** — ~80 functions with explicit, correct signatures verified against `binaryen-c.h`. The generator scripts (`scripts/generate.sh`, `scripts/lib_binaryen.cr`) remain in the repo as scaffolding; they don't run as part of the build, and `crystal_lib` is held as a `development_dependencies` for whoever picks up the regeneration work.

The hand-curated file's top-of-file comment explains the situation, points to `binaryen-c.h` as the source of truth, and instructs how to add new declarations (look up the C signature, add a `fun` line, run `crystal build --no-codegen`).

**Reviving the generator** is a tier-2/3 task. Two viable paths:
1. Write a Crystal post-processor that reads `binaryen-c.h` directly to recover return types, applied as a final step in `generate.sh`.
2. Wait for or contribute to upstream `crystal_lib` improvements that preserve return types from typedef'd opaque pointers.

## Main types (as built)

```crystal
module Binaryen
  VERSION = "0.1.0"

  # ── Wrapper layer (tier-1) ──────────────────────────────────
  class Module                # owns Pointer(LibBinaryen::Module); includes Disposable
  struct Expression           # wraps Pointer(LibBinaryen::Expression)
  struct Function             # wraps Pointer(LibBinaryen::Function)
  struct Export               # wraps Pointer(LibBinaryen::Export)
  struct Import               # value record: kind + ext_module + base + internal
  struct Global               # wraps Pointer(LibBinaryen::Global)
  struct Memory               # name-only struct; binaryen has implicit memory

  struct Type                 # value-type (i32/i64/...) and tuples
  struct Literal              # wraps LibBinaryen::Literal (by value)
  struct Op                   # struct with class constants populated at startup
                              # from binaryen-c's runtime op accessors

  enum ExternalKind : UInt32  # function | table | memory | global | tag
  @[Flags] enum Features : UInt32  # atomics | bulk_memory | simd128 | ...

  module Disposable           # mixin: closed?, close, dispose, finalize, do_close
  class Error < Exception
  class ValidationError < Error
  class ParseError < Error
  class UnsupportedFeatureError < Error
  class DisposedError < Error
end
```

**Deferred to tier-2 / tier-3** (referenced in coverage tiers above, not in tier-1 wrappers):
- `Table`, `ElementSegment`, `Tag` opaque-handle wrappers
- `HeapType`, `PackedType`, `TypeBuilder` (GC)
- `Relooper`, `ExpressionRunner` one-shot builders
- `SideEffects`, `ExpressionId` introspection enums

These are also not yet in the hand-curated `lib_binaryen.cr`; adding them is "look up the C signature, add a `fun` line, write a wrapper struct".

### Type-system representation

`Binaryen::Type` is a value `struct` wrapping a `LibBinaryen::Type` (`UInt64`, the `uintptr_t` from binaryen-c with hidden interning). Singletons and composites:

```crystal
Type.i32           # Type.singleton wrapping BinaryenTypeInt32()
Type.f64
Type.none
Type.auto
Type[Type.i32, Type.f32]   # tuple via BinaryenTypeCreate
```

Symbols (`:i32`) and bare enums were considered and rejected — neither models tuples or open-ended GC heap types.

`Op` is a `struct` with class-level constants (`Op::AddI32`, `Op::SubF64`, …) populated at program startup from binaryen-c's runtime accessors (`BinaryenAddInt32()` etc.). It's not a Crystal `enum` because the integer values are runtime-determined; struct-with-constants is a faithful translation that keeps the call-site ergonomics enum-like.

`Literal` is a Crystal `struct` whose constructors mirror `BinaryenLiteralInt32`, `BinaryenLiteralFloat64`, etc. `#to_unsafe` returns a `LibBinaryen::Literal` for pass-by-value.

### Naming convention

- Wrappers use Crystal nouns: `Binaryen::Module`, `Binaryen::Expression`, `Binaryen::Function`. The `Binaryen` C prefix is dropped.
- Methods are snake_case. The type prefix is dropped when redundant on the receiver.
  - `BinaryenLocalGet(mod, idx, type)` → `mod.local_get(idx, type)`
  - `BinaryenAddFunction(...)` → `mod.add_function(...)`
  - `BinaryenModuleValidate(mod)` → `mod.validate?` / `mod.validate!`
  - `BinaryenModuleAllocateAndWriteText(mod)` → `mod.to_wat`
  - `BinaryenModuleAllocateAndWrite(mod, ...)` → `mod.to_wasm`
- Predicate getters end in `?`; bang versions raise on validation/parse failure.
- Crystal-reserved-name collisions in `lib` blocks: `if`, `loop`, `break`, `switch`, `return` are problematic as `fun` names (Crystal parses them as keywords), so the lib uses underscored variants (`fun if_ = BinaryenIf`, etc.). The wrapper layer is unaffected — `def if(...)` works because it's a method name on a receiver, except `def return` (kept as `def return_` because of stricter parser rules).

## Module lifecycle and `Disposable`

```crystal
module Binaryen
  module Disposable
    @closed = false

    def closed? : Bool
      @closed
    end

    def close : Nil           # idempotent
      return if @closed
      @closed = true
      do_close
    end

    def dispose : Nil          # alias; matches binaryen vocabulary
      close
    end

    def finalize
      close
    end

    protected abstract def do_close : Nil
  end

  class Module
    include Disposable

    def self.new : Module
      new(LibBinaryen.module_create)
    end

    def self.parse_text(wat : String) : Module
      ref = LibBinaryen.module_parse(wat)
      raise ParseError.new("invalid wat") if ref.null?
      new(ref)
    end

    def self.read(bytes : Bytes) : Module
      ref = LibBinaryen.module_read(bytes.to_unsafe.as(LibC::Char*), bytes.size.to_u64)
      raise ParseError.new("invalid wasm binary") if ref.null?
      new(ref)
    end

    def self.open(& : Module ->)            # block form, recommended
      mod = new
      begin
        yield mod
      ensure
        mod.close
      end
    end

    private def initialize(@ref : Pointer(LibBinaryen::Module))
    end

    protected def do_close : Nil
      LibBinaryen.module_dispose(@ref)
    end

    def to_unsafe : Pointer(LibBinaryen::Module)
      raise DisposedError.new("module already disposed") if closed?
      @ref
    end
  end
end
```

Design notes:

- `Disposable` is reusable for any future binding for a long-lived native owner.
- One-shot builders (`Relooper`, `TypeBuilder`, `ExpressionRunner` — *deferred*) would, when added, *not* include `Disposable`. They expose a single `#build`/`#render`/`#run` method that calls the corresponding `*AndDispose` C function and then becomes useless.
- `#to_unsafe` raises `DisposedError` after `close` rather than returning a dangling pointer; cheap guard, makes use-after-dispose loud rather than a segfault.
- `Module.open { |m| ... }` is the recommended ergonomic. `Module.new` + `finalize` is the safety net for REPL / long-lived use.

## Building expressions: mirror API (tier-1)

```crystal
class Binaryen::Module
  # ── values / locals / globals ──────────────────────────────
  def const(literal : Literal) : Expression
  def local_get(index : UInt32, type : Type) : Expression
  def local_set(index : UInt32, value : Expression) : Expression
  def local_tee(index : UInt32, value : Expression, type : Type) : Expression
  def global_get(name : String, type : Type) : Expression
  def global_set(name : String, value : Expression) : Expression

  # ── pure expression constructors ───────────────────────────
  def binary(op : Op, lhs : Expression, rhs : Expression) : Expression
  def unary(op : Op, value : Expression) : Expression
  # NOTE: BinaryenSelect takes 3 expression args; binaryen infers the type.
  def select(cond : Expression, a : Expression, b : Expression) : Expression
  def block(name : String?, children : Array(Expression), type : Type = Type.auto) : Expression
  def if(cond : Expression, then_ : Expression, else_ : Expression? = nil) : Expression
  def loop(name : String, body : Expression) : Expression
  def br(name : String, cond : Expression? = nil, value : Expression? = nil) : Expression
  def br_table(names : Array(String), default : String,
               cond : Expression, value : Expression? = nil) : Expression
  def call(target : String, args : Array(Expression), result_type : Type) : Expression
  def return_(value : Expression? = nil) : Expression
  def nop : Expression
  def unreachable : Expression
  # call_indirect, table operations, ref/atomics/simd/gc/try-catch — tier-2/3

  # ── module-level adders ────────────────────────────────────
  def add_function(name : String, params : Type, results : Type,
                   vars : Array(Type), body : Expression) : Function
  def add_function_export(internal : String, external : String) : Export
  # binaryen-c's BinaryenAddFunctionImport returns void; the wrapper synthesizes
  # a Crystal `Import` value record from the inputs for symmetry.
  def add_function_import(internal : String, ext_module : String, ext_base : String,
                          params : Type, results : Type) : Import
  def add_global(name : String, type : Type, mutable : Bool, init : Expression) : Global
  def add_memory(initial : UInt32, maximum : UInt32?, export_name : String? = nil,
                 shared : Bool = false) : Memory
  # add_table, add_active_element_segment, add_passive_element_segment — tier-2

  def set_features(features : Features) : Nil
  def features : Features

  # ── module-level operations ────────────────────────────────
  def validate? : Bool
  def validate! : self
  def optimize : Nil
  def run_passes(passes : Enumerable(String)) : Nil

  def to_wat : String
  def to_wat(io : IO) : Int64

  def to_wasm : Bytes
  def to_wasm(io : IO) : Int64
end
```

Conventions:

- `Array(Expression)` / `Array(Type)` / `Array(String)` are accepted at the wrapper boundary; conversion to `(ptr, size)` for the C call is internal.
- `Type` values are passed in/out; raw `LibBinaryen::Type` integers do not appear in the wrapper.
- `to_wat` and `to_wasm` follow `Object#to_s` / `Object#to_s(io)` — both an allocating and an `IO`-streaming variant; the IO form returns the byte count written.

## Block DSL (examples only)

Lives in `src/binaryen/dsl.cr`, opt-in via `require "binaryen/dsl"`. It is *not* a coverage layer; it exists to keep README and example code short.

- `Binaryen.build { |b| ... }` constructs a `Module` and yields a `Builder` proxy. On exception the module is auto-disposed.
- `Builder#func(name, *, params:, results:, vars: [] of Type, &)` yields a `FnBuilder` whose `#i32` / `#i64` / `#f32` / `#f64` accessors return per-type op shortcuts (`fn.i32.add(a, b)` ≡ `mod.binary(Op::AddI32, a, b)`). Borrowed from `binaryen.js`'s namespacing.
- `FnBuilder#local_get(idx)` infers the type from the param/var list.
- The block's last expression becomes the body.
- Tier-1 DSL covers `add` / `sub` / `mul` over each of the four numeric types (i32/i64/f32/f64). Anything else: drop into `b.module` and use the mirror API directly.

## Errors

```crystal
class Binaryen::Error                   < Exception
class Binaryen::ValidationError         < Binaryen::Error
class Binaryen::ParseError              < Binaryen::Error
class Binaryen::UnsupportedFeatureError < Binaryen::Error
class Binaryen::DisposedError           < Binaryen::Error
```

- `validate!` raises `ValidationError`; `validate?` returns `Bool`. Binaryen-c does not return a structured diagnostic — it prints to stderr. The wrapper calls `BinaryenSetColorsEnabled(false)` ahead of validate to reduce noise; the exception message is generic, and stderr passes through to the terminal (capturing it cleanly across platforms is deferred).
- `read` raises `ParseError` on null returns. **Known limitation:** `parse_text` does not catch invalid WAT cleanly — `BinaryenModuleParse` calls `abort()` on parse errors instead of returning null. Pass only WAT you trust. Documented in README; corresponding test is commented out.
- `UnsupportedFeatureError` is reserved for tier-2/3 stubs that may be added later; no method raises it in v0.1.
- `to_unsafe` after `close` raises `DisposedError`.

## Threading and global state

- A `Module` is **not** thread-safe; documented on the class. The shard takes no locks.
- Multiple independent `Module` instances on different fibers are fine subject to binaryen's global state.
- Process-global binaryen settings (colors, debug info, optimize level, shrink level): only `BinaryenSetColorsEnabled` is wired through (called inside `validate!`). The rest can be added as `Binaryen.colors_enabled = false` / `Binaryen.optimize_level = 2` etc. when needed.

## Testing (as built)

Three layers using Crystal's stdlib spec, all green at 40 examples / 0 failures:

1. **Smoke spec** (`spec/lib_binaryen_spec.cr`) — handful of raw-layer calls confirming linkage and singleton stability.
2. **Wrapper specs** (`spec/binaryen/*_spec.cr`) — feature-by-feature: `Disposable`, `Error`, `Type`, `Literal`, `Op`, `Module` (lifecycle, expressions, declarations, serialize). The spec set tracks tier-1 coverage.
3. **Round-trip spec** (`spec/round_trip_spec.cr`) — build a known module → emit WAT/WASM → parse/read back → validate → re-emit WAT and assert structure.
4. **DSL spec** (`spec/dsl_spec.cr`) — exercises the block DSL through the same `add` example used in the README.

Disciplines:
- **Disposal hygiene.** Specs use `Module.open { ... }` and assert `closed?`; double-`dispose` is asserted to be a no-op.
- **No external network or wasm-runtime dep.** The shard does not run the emitted wasm.

## Examples (live in `examples/`)

### Example A — `add(i32, i32) → i32` via the mirror API

```crystal
require "binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32),
    mod.local_get(1_u32, i32))
  mod.add_function("add",
    params: Binaryen::Type[i32, i32], results: i32,
    vars:    [] of Binaryen::Type,
    body:    body)
  mod.add_function_export("add", "add")
  mod.validate!
  puts mod.to_wat
  File.write("/tmp/add.wasm", mod.to_wasm)
end
```

### Example B — same, via the block DSL

```crystal
require "binaryen"
require "binaryen/dsl"

mod = Binaryen.build do |b|
  b.func "add",
    params: {Binaryen::Type.i32, Binaryen::Type.i32},
    results: Binaryen::Type.i32 do |fn|
    fn.i32.add(fn.local_get(0), fn.local_get(1))
  end
  b.export_function "add"
end
mod.validate!
puts mod.to_wat
mod.dispose
```

### Example C — module with a memory + import

```crystal
require "binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32

  mod.add_function_import("log", "env", "log",
    params: i32, results: Binaryen::Type.none)
  mod.add_memory(initial: 1_u32, maximum: nil, export_name: "memory")

  body = mod.block(nil, [
    mod.call("log", [mod.local_get(0_u32, i32)], Binaryen::Type.none),
    mod.binary(Binaryen::Op::MulI32,
      mod.local_get(0_u32, i32),
      mod.const(Binaryen::Literal.i32(2))),
  ], type: i32)

  mod.add_function("double_and_log", params: i32, results: i32,
                   vars: [] of Binaryen::Type, body: body)
  mod.add_function_export("double_and_log", "double_and_log")
  mod.validate!
  puts mod.to_wat
end
```

## Known limitations and deferred work

- `parse_text` aborts the process on invalid WAT (binaryen-c limitation).
- Binaryen's stderr output during validation/optimization passes through to the terminal; capture is deferred.
- The generator pipeline (`scripts/generate.sh`) doesn't currently produce usable output; v0.1 is hand-curated. See "Bindings pipeline" above for the two viable paths to revive it.
- Tier-2 (atomics, SIMD, multivalue refinements, exception handling, tail calls, table ops, element segments, tags) and tier-3 (GC types, type builder, relooper, expression runner) are not yet wrapped or even declared in `lib_binaryen.cr` — adding them is bounded work: read the C signature, add a `fun` line, add a wrapper.
- `Binaryen.colors_enabled =`, `Binaryen.optimize_level =`, etc. process-global setters are not yet exposed (only `set_colors_enabled` is called internally inside `validate!`).

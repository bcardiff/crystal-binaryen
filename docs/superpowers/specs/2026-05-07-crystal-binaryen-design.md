# Crystal Binaryen shard — design

Status: draft, awaiting review
Date: 2026-05-07
Author: bcardiff (with Claude)

## Goal

Provide a Crystal shard that wraps [binaryen-c](https://github.com/WebAssembly/binaryen) so Crystal programs can build, parse, validate, optimize, and emit WebAssembly modules.

The shard ships in two layers:

1. A raw `lib LibBinaryen` FFI layer mirroring `binaryen-c.h` 1:1, generated from the header and committed to the repo.
2. An idiomatic `Binaryen::*` Crystal API on top, presenting binaryen's concepts as Crystal classes/structs/enums and following stdlib conventions.

The long-term target is **coverage parity** with `binaryen-c.h`. We accept that some C constructs are awkward to bind and start with a tier-1 surface that is enough to emit working modules; tier-2 and tier-3 features are added as the generator and wrapper grow.

## Non-goals

- Executing the emitted WebAssembly. (The shard does not embed or depend on a wasm runtime.)
- A higher-level "Crystal-to-WASM" compiler frontend. The shard is the codegen substrate, not a compiler.
- Hiding native semantics behind unrelated abstractions. The wrapper is idiomatic, but it stays close to binaryen's mental model.

## Prior art and inspirations

**Crystal ecosystem (binding shards we draw from)**

- `bcardiff/crystal-fswatch` — same author, same shape: a `crystal_lib`-driven generator with a small `sed` post-process pipeline. We adopt this template directly (see "Bindings pipeline" below).
- `crystal-lang/crystal-db` — source of the `Disposable` mixin pattern. We replicate it on `Binaryen::Module` and any other long-lived native owner we add later.
- The Crystal compiler's own `LLVM::*` wrapper (in `crystal-lang/crystal`) — closest analogue: a hand-curated `lib` block plus thin OO classes (`LLVM::Module`, `LLVM::Builder`, `LLVM::Value`) wrapping a large C codegen API. Primary stylistic reference for naming and layering.
- `crystal-lang/openssl`, `crystal-lang/sqlite3.cr` — confirm the "raw lib + idiomatic facade" split as the standard ecosystem norm.
- `crystal-lang/crystal_lib` — libclang-driven binding generator, used as the upstream of our `scripts/lib_binaryen.cr` skeleton.

**Binaryen wrappers in other OOP languages**

- `binaryen-rs` (Rust, pepyakin) — `binaryen-sys` (bindgen-generated) + a safe `binaryen` wrapper with RAII for module disposal. Validates the two-layer architecture we are taking.
- `binaryen.js` (official) — `Module` with namespaced operation accessors: `module.i32.add(a, b)`, `module.local.get(0, binaryen.i32)`. We mirror this namespacing in the small block DSL (`fn.i32.add(...)`), not in the main mirror layer.
- Python and Go wrappers exist but are thinner and more hand-curated; they confirm that "generated bindings + curated wrapper" is not the typical path elsewhere. We choose it because of the parity goal.

## Design criteria

1. **Parity, not opinion.** Every public C function maps to *something* — preferably a wrapper method, otherwise raw `LibBinaryen.foo` access. We do not silently omit features.
2. **Two clean layers.** Wrapper code never speaks to native pointers directly; the raw layer never imports the wrapper layer. The raw layer is `private` to the `Binaryen` namespace and opt-in for power users via `require "binaryen/raw"`.
3. **Regeneratable, with graceful degradation.** Bumping binaryen versions is a one-command refresh of the generator. When upstream introduces APIs the generator can't translate, we substitute `Void*` or skip the symbol and leave a comment naming what was skipped and why. Coverage grows in tiers (see below) — partial coverage is acceptable; silent gaps are not.
4. **Crystal stdlib feel.** Block forms (`Module.open { ... }`), `?`/`!` method pairs, exceptions for failures, enums for closed sets, `Slice(UInt8)` for byte buffers, `IO`-friendly variants on serializers.
5. **Lossless raw access.** Power users can drop into `LibBinaryen` without forking us.

### Coverage tiers

- **Tier 1 (v0.1):** module create/dispose, value types (`i32/i64/f32/f64`), MVP expressions (const, local.get/set, binary, unary, calls, blocks, ifs, loops, br), function add/export/import, memory, validate, write text/binary, parse text/binary, basic optimization. Enough to emit working WASM.
- **Tier 2:** features behind `BinaryenSetFeature` flags — bulk memory, sign-ext, multivalue, reference types, tail calls, exception handling, atomics, SIMD.
- **Tier 3:** GC types, `TypeBuilder`, `Relooper`, `ExpressionRunner`, tags, ESM exports, stack IR.

Tier-1 wrappers ship with the first release. Tier-2 and tier-3 may exist in the raw layer ahead of friendly wrappers; calls to unwrapped tier-2/3 methods on the wrapper layer raise `Binaryen::UnsupportedFeatureError` naming the binaryen-c symbol so users can drop to `LibBinaryen.*`.

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│  src/binaryen/dsl.cr      (optional block DSL — examples only) │
├────────────────────────────────────────────────────────────────┤
│  src/binaryen.cr          (Binaryen::Module, Expression,       │
│  src/binaryen/*.cr         Function, Type, Op enums, errors)   │
├────────────────────────────────────────────────────────────────┤
│  src/binaryen/lib_binaryen.cr   (lib LibBinaryen — generated)  │
├────────────────────────────────────────────────────────────────┤
│  scripts/lib_binaryen.cr        (skeleton: @[Include]+@[Link]) │
│  scripts/generate.sh            (crystal_lib | sed | format)   │
└────────────────────────────────────────────────────────────────┘

Native:  -lbinaryen  (libbinaryen.dylib / .so)
         No pkg-config; located via env var, devenv/nix, or system path.
```

The wrapper layer is the only thing application code touches. The raw layer is `private` to the `Binaryen` namespace by default and exposed via `require "binaryen/raw"`.

## Bindings pipeline

Modeled on `bcardiff/crystal-fswatch`.

**Skeleton — `scripts/lib_binaryen.cr`**
```crystal
@[Include(
  "binaryen-c.h",
  prefix: %w(Binaryen binaryen))]
@[Link("binaryen")]
lib LibBinaryen
end
```

**Generator — `scripts/generate.sh`**
- Resolves the binaryen include directory from `$BINARYEN_INCLUDE` (with a probe-based fallback — `pkg-config` is *not* available for binaryen, so the probe tries `command -v wasm-as` to derive `<prefix>/include` and falls back to common paths). The resolved path is rendered into a temp skeleton; the committed skeleton has no machine-specific paths.
- Runs `crystal run lib/crystal_lib/src/main.cr -- <temp_skeleton>` to produce the raw `lib` text.
- Pipes through one or more `sed` rewrites for known tweaks. Each `sed` is accompanied by a comment in the script naming *why* it exists. Anticipated tweaks (similar to crystal-fswatch's pattern):
  - inject `@[Flags]` before generated enums that are bitsets (`Features`, `SideEffects`).
  - swap aliases that crystal_lib doesn't know (e.g., `LibC::Bool` → `Bool`).
  - comment out symbols that crystal_lib mis-translates (variadics, hard fn-pointer arities), preserving the symbol name in the comment so we can revisit it.
  - rewrite ambiguous `Void**` args where we have a known better signature.
- Final pass: `crystal tool format`.
- Output: `src/binaryen/lib_binaryen.cr`, committed.

`crystal_lib` is **not** a runtime dependency — it lives under `lib/` only when the generator is run. Users installing the shard never invoke the generator.

A leading comment block in `src/binaryen/lib_binaryen.cr` lists every skipped C symbol with a one-line rationale, so coverage gaps are auditable from the file itself.

## Main types

```crystal
module Binaryen
  VERSION = "0.1.0"

  # ── Wrapper layer ───────────────────────────────────────────
  class Module                # owns BinaryenModuleRef; Disposable
  struct Expression           # wraps BinaryenExpressionRef (non-owning, lives w/ Module)
  struct Function             # wraps BinaryenFunctionRef
  struct Export               # wraps BinaryenExportRef
  struct Import               # kind + module/base/etc.
  struct Global               # BinaryenGlobalRef
  struct Memory               # logical handle; binaryen has implicit memory
  struct Table                # BinaryenTableRef
  struct ElementSegment       # BinaryenElementSegmentRef
  struct Tag                  # BinaryenTagRef (exception-handling, tier-2)

  struct Type                 # value-type (i32/i64/...) and tuples
  struct HeapType             # GC heap types (tier-3)
  struct PackedType           # i8/i16 packing for fields (tier-3)
  struct Literal              # BinaryenLiteral struct (by value)

  # one-shot builders that consume themselves on build
  class Relooper              # → Expression via #render_and_dispose
  class TypeBuilder           # → HeapType array via #build_and_dispose
  class ExpressionRunner      # → Expression? via #run_and_dispose

  # closed sets are enums
  enum Op                     # BinaryenOp (add/sub/mul/.../i32_to_f64/...)
  enum ExternalKind           # function | table | memory | global | tag
  enum ExpressionId           # block | if | loop | break | call | ...
  enum SideEffects            # bitset
  @[Flags] enum Features      # mvp | atomics | simd128 | bulk_memory | ...

  # errors (see "Errors" below)
  class Error                       < Exception
  class ValidationError             < Error
  class ParseError                  < Error
  class UnsupportedFeatureError     < Error
  class DisposedError               < Error
end
```

### Type-system representation

`Binaryen::Type` is a value `struct` wrapping a `LibBinaryen::BinaryenType` (which is a `uintptr_t` with hidden interning). Singletons and composites:

```crystal
Type.i32           # Type.singleton wrapping BinaryenTypeInt32()
Type.f64
Type.none
Type.auto
Type[Type.i32, Type.f32]   # tuple via BinaryenTypeCreate
```

Symbols (`:i32`, `:f64`) and bare enums were considered and rejected — neither models tuples or open-ended GC heap types. The struct prints nicely (`#to_s` reads back `i32` / `(i32, f32)`), supports equality on the underlying `uintptr_t`, and survives binaryen's interning model without leaking it.

`Op` is generated as a closed enum from the binaryen-c constructors. Constants live in the enum, not as bare integers. New ops appear automatically when the bindings are regenerated.

`Literal` is a Crystal `struct` whose constructors mirror `BinaryenLiteralInt32`, `BinaryenLiteralFloat64`, etc. `#to_unsafe` returns a `LibBinaryen::BinaryenLiteral` for pass-by-value.

### Naming convention

- Wrappers use Crystal nouns: `Binaryen::Module`, `Binaryen::Expression`, `Binaryen::Function`. The `Binaryen` C prefix is dropped.
- Methods are snake_case. The type prefix is dropped when redundant on the receiver.
  - `BinaryenLocalGet(mod, idx, type)` → `mod.local_get(idx, type)`
  - `BinaryenAddFunction(...)` → `mod.add_function(...)`
  - `BinaryenModuleValidate(mod)` → `mod.validate?` / `mod.validate!`
  - `BinaryenModuleWriteText(mod)` → `mod.to_wat`
  - `BinaryenModuleWrite(mod, ...)` → `mod.to_wasm`
- Predicate getters end in `?`; bang versions raise on validation/parse failure.
- Crystal-reserved-name collisions: `if`, `loop`, `select` are usable as `def` names. Where ambiguity bites (`return`), suffix with underscore: `return_`.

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
      ref = LibBinaryen.module_read(bytes, bytes.size)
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

    private def initialize(@ref : LibBinaryen::BinaryenModuleRef)
    end

    protected def do_close : Nil
      LibBinaryen.module_dispose(@ref)
    end

    def to_unsafe : LibBinaryen::BinaryenModuleRef
      raise DisposedError.new("module already disposed") if closed?
      @ref
    end
  end
end
```

Design notes:

- `Disposable` is reusable for any future binding for a long-lived native owner.
- One-shot builders (`Relooper`, `TypeBuilder`, `ExpressionRunner`) are *not* `Disposable`. They expose a single `#build` / `#render` / `#run` method that calls the corresponding `*AndDispose` C function and then becomes useless. Calling `#build` twice raises.
- `#to_unsafe` raises `DisposedError` after `close` rather than returning a dangling pointer; cheap guard, makes use-after-dispose loud rather than a segfault.
- `Module.open { |m| ... }` is the recommended ergonomic. `Module.new` + `finalize` is the safety net for REPL / long-lived use.

## Building expressions: mirror API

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
  def select(cond : Expression, a : Expression, b : Expression, type : Type) : Expression
  def block(name : String?, children : Array(Expression), type : Type = Type.auto) : Expression
  def if(cond : Expression, then_ : Expression, else_ : Expression? = nil) : Expression
  def loop(name : String, body : Expression) : Expression
  def br(name : String, cond : Expression? = nil, value : Expression? = nil) : Expression
  def br_table(names : Array(String), default : String,
               cond : Expression, value : Expression? = nil) : Expression
  def call(target : String, args : Array(Expression), result_type : Type) : Expression
  def call_indirect(table : String, target : Expression, args : Array(Expression),
                    params : Type, results : Type) : Expression
  def return_(value : Expression? = nil) : Expression
  def nop : Expression
  def unreachable : Expression
  # … memory / table / ref / atomics / simd / gc / try-catch / etc. (Tier 2-3)

  # ── module-level adders ────────────────────────────────────
  def add_function(name : String, params : Type, results : Type,
                   vars : Array(Type), body : Expression) : Function
  def add_function_export(internal : String, external : String) : Export
  def add_function_import(internal : String, ext_module : String, ext_base : String,
                          params : Type, results : Type) : Import
  def add_global(name : String, type : Type, mutable : Bool, init : Expression) : Global
  def add_memory(initial : UInt32, maximum : UInt32?, export_name : String? = nil,
                 shared : Bool = false) : Memory
  def add_table(name : String, initial : UInt32, maximum : UInt32?,
                element_type : Type) : Table
  def add_active_element_segment(...) : ElementSegment
  def add_passive_element_segment(...) : ElementSegment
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

- `Array(Expression)` / `Array(Type)` are accepted at the wrapper boundary; conversion to `(ptr, size)` for the C call is internal. Future overloads for `Slice` / `Tuple` may be added if profiling warrants.
- `Type` values are passed in/out; raw `BinaryenType` integers do not appear in the wrapper.
- `to_wat` and `to_wasm` follow `Object#to_s` / `Object#to_s(io)` — both an allocating and an `IO`-streaming variant; the IO form returns the byte count written.

## Block DSL (examples only)

Lives in `src/binaryen/dsl.cr`, opt-in via `require "binaryen/dsl"`. It is *not* a coverage layer; it exists to keep README and example code short.

- `Binaryen.build { |b| ... }` constructs a `Module` and yields a `Builder` proxy.
- `Builder#func(name, params:, results:, vars: [] of Type, &)` yields a `FnBuilder` whose `#i32` / `#i64` / `#f32` / `#f64` accessors return per-type op shortcuts. Borrowed from `binaryen.js`'s namespacing.
- `FnBuilder#local_get(idx)` infers the type from the param/var list.
- The block's last expression becomes the body.
- DSL covers MVP ops needed for examples. For anything else, drop into `b.module` and use the mirror API directly.

## Errors

```crystal
class Binaryen::Error                   < Exception
class Binaryen::ValidationError         < Binaryen::Error
class Binaryen::ParseError              < Binaryen::Error
class Binaryen::UnsupportedFeatureError < Binaryen::Error
class Binaryen::DisposedError           < Binaryen::Error
```

- `validate!` raises `ValidationError`; `validate?` returns `Bool`. Binaryen-c does not return a structured diagnostic — it prints to stderr. v1 disables color via `BinaryenSetColorsEnabled(false)` and best-effort captures stderr around the call; if capture is impractical, the exception message is empty and stderr passes through to the terminal. (The mechanism — pipe redirection, `freopen`, or accepting the limitation — is settled during implementation.)
- `parse_text` / `read` raise `ParseError` on null returns.
- Tier-2/3 mirror methods that aren't yet wrapped raise `UnsupportedFeatureError` with the binaryen-c symbol name in the message.
- `to_unsafe` after `close` raises `DisposedError`.

## Threading and global state

- A `Module` is **not** thread-safe; documented on the class. The shard takes no locks.
- Multiple independent `Module` instances on different fibers are fine subject to binaryen's global state.
- Process-global binaryen settings (colors, debug info, optimize level, shrink level) are exposed as module-level methods on `Binaryen`: `Binaryen.colors_enabled = false`, `Binaryen.optimize_level = 2`, etc. Documented as process-global; the shard sets none of them by default.

## Testing

Three layers using Crystal's stdlib spec:

1. **Smoke specs** (`spec/lib_binaryen_spec.cr`) — handful of raw-layer calls confirming linkage, sentinel return values, basic `Module create/dispose`. Catches binaryen ABI breaks on bumps.
2. **Wrapper specs** (`spec/binaryen/*_spec.cr`) — feature-by-feature: `Module`, `Type`, `Expression` constructors, `Function`, exports, optimization, parse/print round-trip. The spec set tracks tier-1 coverage.
3. **Round-trip specs** (`spec/round_trip_spec.cr`) — build a known module, write WAT, parse it back, compare structure / re-emitted bytes.

Additional disciplines:

- **Validation goldens.** `.wat` files under `spec/fixtures/`, built programmatically and asserted as exact strings. Diffs are intentional and reviewed.
- **Disposal hygiene.** Specs use `Module.open { ... }` and assert `closed?` is true; double-`dispose` is asserted to be a no-op.
- **No external network or wasm-runtime dep.** The shard does not run the emitted wasm. If execution tests are added later, they go behind a separate spec tag and require an explicit runtime opt-in.

## Examples

### Example A — `add(i32, i32) → i32` via the mirror API

```crystal
require "binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32),
    mod.local_get(1_u32, i32))
  mod.add_function("add",
    params: Binaryen::Type[i32, i32],
    results: i32,
    vars:    [] of Binaryen::Type,
    body:    body)
  mod.add_function_export("add", "add")
  mod.validate!
  puts mod.to_wat
  File.write("add.wasm", mod.to_wasm)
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

## Open questions deferred to implementation

- Exact set of `sed` tweaks needed in `generate.sh` — known only after the first generator run.
- Whether `validate!` can capture binaryen's stderr cleanly on macOS and Linux without a forked process; v1 may degrade to "raise with empty message and let stderr show through."
- Tuple `Type[...]` constructor ergonomics under Crystal type inference for varargs vs `Array`/`Tuple` overloads.
- Final list of skipped binaryen-c symbols and their classification (variadic / fn-pointer / tier-3) — produced by the first generator run.

These are surfaceable during implementation; none change the architecture.

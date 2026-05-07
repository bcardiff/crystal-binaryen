# Crystal Binaryen Tier-1 Implementation Plan

> **Status: executed 2026-05-07.** See "Post-implementation deltas" below for what changed during execution. Final state: 25 commits on `main`, 40 specs / 0 failures.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a v0.1 of the `binaryen` Crystal shard that exposes a generated raw `LibBinaryen` FFI layer plus an idiomatic `Binaryen::*` wrapper covering Tier 1 (module create/dispose, value types, MVP expressions, function/export/import/memory, validate, optimize, write/read text+binary).

## Post-implementation deltas

The plan below was executed by 23 subagent dispatches between commits `a0f5f74` and `7ee5f88`. Two structural pivots and several smaller corrections happened en route. They are captured in the design doc (`docs/superpowers/specs/2026-05-07-crystal-binaryen-design.md`); summarized here for the plan-as-history record:

1. **Generator pipeline shelved (Task 4 pivot).** `crystal_lib` dropped return types on ~1290 of 1381 functions — every `BinaryenXxxRef`-returning function silently became `Void`. Decision (in dialogue with the user): replace the generated `lib_binaryen.cr` with a hand-curated tier-1 lib block (~80 functions) verified against `binaryen-c.h`. Generator scripts in `scripts/` stay as scaffolding for a future revival; `crystal_lib` remains a dev dependency. Commit `f2247c8`.

2. **`generate.sh` redirect bug fix.** The originally-published sed pipeline's trailing inline-comment-with-backslash didn't act as a line continuation under POSIX shell, so `> "$OUTPUT"` ran as a separate command and truncated the output. Moved the rationale comment to a leading block. Commit `4472ad1`. The plan body and the generated script are both updated.

3. **Lib symbol naming differs from plan.** Tasks 5+ in the plan reference `LibBinaryen::BinaryenModuleRef`, `LibBinaryen::BinaryenType`, etc. The hand-curated lib uses crystal_lib's prefix-stripped convention (`LibBinaryen::Module`, `LibBinaryen::Type`, `LibBinaryen::Op`, `LibBinaryen::Index`, `LibBinaryen::Features`, with module/expression/etc. as opaque pointer types: `Pointer(LibBinaryen::Module)` aka `Module*`). All subagent prompts handled this translation case-by-case.

4. **`select` has no `type` parameter.** The plan listed `Module#select(cond, a, b, type) : Expression`. The actual binaryen-c signature is `BinaryenSelect(module, condition, ifTrue, ifFalse)` — binaryen infers the type. Wrapper updated; design doc fixed.

5. **`BinaryenSetMemory` has 13 params (extra `segmentNames`).** Plan task 16 had a 12-param shape; reality has `segmentNames` between `exportName` and `segmentDatas`. The wrapper passes nulls for all segment-related params for tier-1.

6. **`shared` / `memory64` / `segment_passives` are `Bool`, not `LibC::Int`.** Caught while running `examples/double_and_log.cr` in Task 23; fixed inline in `lib_binaryen.cr` and the wrapper.

7. **Crystal reserved-word funs.** `BinaryenIf`, `BinaryenLoop`, `BinaryenBreak`, `BinaryenSwitch`, `BinaryenReturn` declared in the lib as `if_`, `loop_`, `break_`, `switch_`, `return_`. Wrapper-side, `def if(...)` etc. work as method names on a receiver; `def return` does not (kept as `def return_`).

8. **`add_function_import` returns `Import`.** Plan had `Nil` first then noted the discrepancy. Final wrapper synthesizes a Crystal `Import` value record from the inputs (binaryen-c's `BinaryenAddFunctionImport` returns void).

9. **`add_global` lib param is `mutable_` (LibC::Int).** Crystal-keyword collision in the lib decl; wrapper takes `mutable : Bool` and converts.

10. **Features enum dropped `MVP = 0`.** Crystal's `@[Flags]` rejects `0` members; `Features::None` is synthesized for the empty bitset.

11. **`Op` is a struct, not an enum.** Binaryen-c's `BinaryenOp` values come from runtime accessors (`BinaryenAddInt32()`); they're not compile-time constants. The wrapper is a struct with class-level constants populated at startup, behaving enum-like at call sites.

12. **Memory wrapper is name-only.** No `LibBinaryen::Memory` opaque type was added; `Binaryen::Memory` is a Crystal-side bookkeeping struct holding only the internal name. Same for `Table` (deferred entirely).

13. **`parse_text` known limitation surfaced.** `BinaryenModuleParse` `abort()`s on invalid WAT instead of returning null, so the planned `expect_raises(ParseError)` test was commented out with a note. Documented in README.

14. **No CI/format-check task in the plan body** — per user direction during brainstorming. The "Acceptance" block at the end of the plan that references `crystal tool format --check` was honored (passes); CI configuration is deliberately not part of v0.1.

The plan body below is preserved as-written (a snapshot of the original strategy) for historical reference. The design doc is the as-built source of truth.

---

**Architecture:** Two layers. `lib/lib_binaryen.cr` is generated by a `crystal_lib`-driven script (modeled on `bcardiff/crystal-fswatch`) and committed; the raw lib is `private` to the namespace except via `require "binaryen/raw"`. The `Binaryen::*` wrappers (`Module`, `Expression`, `Function`, `Type`, `Literal`, `Op`, `Disposable` mixin, error hierarchy) sit on top, with snake_case method names mirroring binaryen-c.

**Tech Stack:** Crystal `>= 1.18.2`, libbinaryen (dynamic, `-lbinaryen`, supplied by devenv/nix at `pkgs.binaryen`), `crystal_lib` (development dependency), Crystal's stdlib `Spec` for tests.

**Reference doc:** `docs/superpowers/specs/2026-05-07-crystal-binaryen-design.md`.

---

## Working assumptions

- The repo is the existing `crystal init lib` skeleton at `/Users/bcardiff/Projects/crystal/crystal-binaryen`.
- `binaryen-c.h` is reachable on the developer machine; `generate.sh` resolves `BINARYEN_INCLUDE` from env or by probing `command -v wasm-as`. On the maintainer's machine devenv provides `/nix/store/.../binaryen-124/include/binaryen-c.h`. The committed skeleton has no machine-specific path.
- A few specific binaryen-c symbol/type names appear in code below (e.g., `LibBinaryen.module_create`, `LibBinaryen::BinaryenModuleRef`). After Task 4, validate them against the actually-generated `lib_binaryen.cr` and adjust subsequent tasks — `crystal_lib`'s prefix-stripping (we use `prefix: %w(Binaryen binaryen)`) yields snake_case method names like `module_create`, but exact arities/argument names need to be confirmed against the generated file. Each task that calls into `LibBinaryen` says "see generated signature" rather than presuming.
- All commits skip a CI matrix (per design doc) but always pass `crystal spec` and `crystal tool format --check` locally.

## File map

| Path | Responsibility |
|---|---|
| `shard.yml` | Add `crystal_lib` to `development_dependencies`, declare `libraries: libbinaryen` metadata. |
| `scripts/lib_binaryen.cr` | crystal_lib skeleton with `@[Include]` + `@[Link]`. Committed. |
| `scripts/generate.sh` | Resolves `BINARYEN_INCLUDE`, runs crystal_lib, applies `sed` tweaks, formats. Each tweak has a trailing comment naming why. |
| `src/binaryen/lib_binaryen.cr` | **Generated** raw FFI. Committed. Top-of-file comment lists skipped C symbols + reasons. |
| `src/binaryen/raw.cr` | Public re-export of `LibBinaryen` for power users. |
| `src/binaryen/disposable.cr` | `Binaryen::Disposable` mixin. |
| `src/binaryen/error.cr` | Error hierarchy. |
| `src/binaryen/type.cr` | `Binaryen::Type` struct. |
| `src/binaryen/literal.cr` | `Binaryen::Literal` struct. |
| `src/binaryen/op.cr` | `Binaryen::Op` enum (tier-1 ops). |
| `src/binaryen/expression.cr` | `Binaryen::Expression` struct. |
| `src/binaryen/function.cr` | `Binaryen::Function`, `Export`, `Import`, `Global`, `Memory`, `Table` structs. |
| `src/binaryen/module.cr` | `Binaryen::Module` class — declarations + create/dispose/open. |
| `src/binaryen/module/expressions.cr` | `Module` mirror methods for value/local/global/control-flow expressions. |
| `src/binaryen/module/declarations.cr` | `Module` mirror methods for `add_function`, exports, imports, globals, memory, table. |
| `src/binaryen/module/serialize.cr` | `Module#to_wat`, `to_wasm`, `validate?`, `validate!`, `optimize`, `run_passes`, `parse_text`, `read`, `set_features`. |
| `src/binaryen/dsl.cr` | Optional block DSL for examples. |
| `src/binaryen.cr` | Top-level entry point that requires the wrapper files. |
| `spec/spec_helper.cr` | Spec setup. |
| `spec/lib_binaryen_spec.cr` | Smoke specs against the raw layer. |
| `spec/binaryen/disposable_spec.cr` | Disposable contract. |
| `spec/binaryen/type_spec.cr` | Type singletons + tuples. |
| `spec/binaryen/literal_spec.cr` | Literal constructors. |
| `spec/binaryen/module_spec.cr` | Lifecycle + open form. |
| `spec/binaryen/expression_spec.cr` | Mirror expression constructors. |
| `spec/binaryen/serialize_spec.cr` | Validate, optimize, to_wat, to_wasm, parse_text, read. |
| `spec/round_trip_spec.cr` | Build → wat → parse → emit, compare. |
| `spec/dsl_spec.cr` | Block DSL covering examples. |
| `examples/add_mirror.cr` | Mirror-API `add` module. |
| `examples/add_dsl.cr` | DSL-form `add` module. |
| `examples/double_and_log.cr` | Module with import + memory. |
| `README.md` | Usage, generation, examples. |

---

## Task 1: Bootstrap shard.yml and add `crystal_lib`

**Files:**
- Modify: `shard.yml`

- [ ] **Step 1: Update `shard.yml`**

```yaml
name: binaryen
version: 0.1.0

authors:
  - Brian J. Cardiff <bcardiff@gmail.com>

crystal: '>= 1.18.2'

license: MIT

libraries:
  libbinaryen: ~> 124

development_dependencies:
  crystal_lib:
    github: crystal-lang/crystal_lib
```

- [ ] **Step 2: Install dev deps**

Run: `shards install`
Expected: `lib/crystal_lib/` and `lib/clang/` populated; no errors.

- [ ] **Step 3: Commit**

```bash
git add shard.yml shard.lock
git commit -m "shard.yml: add crystal_lib dev dep, declare libbinaryen"
```

---

## Task 2: Add the crystal_lib skeleton

**Files:**
- Create: `scripts/lib_binaryen.cr`

- [ ] **Step 1: Create skeleton**

```crystal
# scripts/lib_binaryen.cr — input to crystal_lib.
# generate.sh resolves BINARYEN_INCLUDE and templates the @[Include] path
# at run time before passing this file to crystal_lib.
@[Include(
  "__BINARYEN_HEADER__",
  prefix: %w(Binaryen binaryen))]
@[Link("binaryen")]
lib LibBinaryen
end
```

- [ ] **Step 2: Commit**

```bash
git add scripts/lib_binaryen.cr
git commit -m "scripts: add crystal_lib skeleton"
```

---

## Task 3: Add the `generate.sh` script

**Files:**
- Create: `scripts/generate.sh`

- [ ] **Step 1: Create the script**

```bash
#!/bin/sh
set -eu

SCRIPT_PATH="$(realpath "$0")"
SCRIPT_ROOT="$(dirname "$SCRIPT_PATH")"
REPO_ROOT="$(dirname "$SCRIPT_ROOT")"

CRYSTAL_LIB="$REPO_ROOT/lib/crystal_lib/src/main.cr"
SKELETON="$SCRIPT_ROOT/lib_binaryen.cr"
OUTPUT="$REPO_ROOT/src/binaryen/lib_binaryen.cr"

# Resolve binaryen header path:
#   1. $BINARYEN_INCLUDE wins
#   2. derive from `wasm-as` location (devenv/nix/brew/system)
#   3. fall back to /usr/local/include
if [ -z "${BINARYEN_INCLUDE:-}" ]; then
  if WASM_AS="$(command -v wasm-as 2>/dev/null)"; then
    BINARYEN_INCLUDE="$(dirname "$(dirname "$WASM_AS")")/include"
  else
    BINARYEN_INCLUDE="/usr/local/include"
  fi
fi

if [ ! -f "$BINARYEN_INCLUDE/binaryen-c.h" ]; then
  echo "binaryen-c.h not found in $BINARYEN_INCLUDE — set BINARYEN_INCLUDE" >&2
  exit 1
fi

TMP_SKEL="$(mktemp -t lib_binaryen.XXXXXX.cr)"
trap 'rm -f "$TMP_SKEL"' EXIT
sed "s|__BINARYEN_HEADER__|$BINARYEN_INCLUDE/binaryen-c.h|" "$SKELETON" > "$TMP_SKEL"

mkdir -p "$(dirname "$OUTPUT")"

# Sed tweaks applied to the generated output (with rationale):
#   - inject @[Flags] before bitset-style enums (Features, SideEffects)

{
  cat <<'EOH'
# This file is generated by scripts/generate.sh from scripts/lib_binaryen.cr.
# Do NOT edit by hand. Re-run `scripts/generate.sh` to refresh.
#
# Skipped/adjusted symbols (with rationale) appear inline below.
EOH
  crystal run "$CRYSTAL_LIB" -- "$TMP_SKEL"
} | sed -E '/^[[:space:]]*enum (Features|SideEffects)/i\
@[Flags]' > "$OUTPUT"

crystal tool format "$OUTPUT"

echo "Generated: $OUTPUT"
```

- [ ] **Step 2: Make it executable**

Run: `chmod +x scripts/generate.sh`

- [ ] **Step 3: Commit**

```bash
git add scripts/generate.sh
git commit -m "scripts: add generate.sh (crystal_lib + sed pipeline)"
```

---

## Task 4: Run the generator and commit the raw lib

**Files:**
- Create: `src/binaryen/lib_binaryen.cr` (via the script)

- [ ] **Step 1: Run the script**

Run: `BINARYEN_INCLUDE=$(dirname $(dirname $(command -v wasm-as)))/include scripts/generate.sh`
Expected: `Generated: src/binaryen/lib_binaryen.cr` and the file contains a `lib LibBinaryen` block with hundreds of `fun` declarations and several `enum` definitions.

- [ ] **Step 2: Manually inspect the output**

Read the generated file. Confirm:
- The header comment is preserved.
- `Features` and `SideEffects` enums (if generated) carry `@[Flags]`.
- No obviously broken declarations (truncated lines, dangling type references).

If `crystal_lib` chokes on any symbol:
- Rerun and grep stderr for the symbol name.
- Add a targeted `sed` step in `generate.sh` to comment out the offending line and emit a `# skipped <Symbol>: <reason>` comment in its place.
- Re-run `generate.sh`. Iterate until the output type-checks.

- [ ] **Step 3: Verify it compiles**

Run: `crystal build --no-codegen src/binaryen/lib_binaryen.cr`
Expected: no errors.

- [ ] **Step 4: Commit**

```bash
git add src/binaryen/lib_binaryen.cr scripts/generate.sh
git commit -m "Generate raw LibBinaryen bindings"
```

(`generate.sh` is re-added in case Step 2 added new sed lines.)

---

## Task 5: Wire the raw layer into the project + smoke spec

**Files:**
- Create: `src/binaryen/raw.cr`
- Replace: `src/binaryen.cr`
- Replace: `spec/spec_helper.cr`
- Create: `spec/lib_binaryen_spec.cr`

- [ ] **Step 1: Write the smoke spec**

```crystal
# spec/lib_binaryen_spec.cr
require "./spec_helper"

describe LibBinaryen do
  it "creates and disposes a module without crashing" do
    ref = LibBinaryen.module_create
    ref.should_not be_null
    LibBinaryen.module_dispose(ref)
  end

  it "returns a stable singleton for BinaryenTypeInt32" do
    LibBinaryen.type_int32.should eq(LibBinaryen.type_int32)
  end
end
```

- [ ] **Step 2: Create the spec_helper**

```crystal
# spec/spec_helper.cr
require "spec"
require "../src/binaryen"
require "../src/binaryen/raw"
```

- [ ] **Step 3: Create raw re-export**

```crystal
# src/binaryen/raw.cr
require "./lib_binaryen"
# `require "binaryen/raw"` opts power users into the raw layer.
```

- [ ] **Step 4: Replace src/binaryen.cr with the entry point**

```crystal
# src/binaryen.cr
require "./binaryen/lib_binaryen"

module Binaryen
  VERSION = "0.1.0"
end
```

- [ ] **Step 5: Run specs to verify it passes**

Run: `crystal spec spec/lib_binaryen_spec.cr`
Expected: 2 examples, 0 failures.

If `LibBinaryen.module_create` or `LibBinaryen.type_int32` differ from the generated names, update the spec accordingly — the test exists to confirm linkage and naming.

- [ ] **Step 6: Commit**

```bash
git add src/binaryen.cr src/binaryen/raw.cr spec/spec_helper.cr spec/lib_binaryen_spec.cr
git rm spec/binaryen_spec.cr
git commit -m "Wire raw LibBinaryen into entry point + smoke spec"
```

---

## Task 6: `Binaryen::Disposable` mixin

**Files:**
- Create: `src/binaryen/disposable.cr`
- Create: `spec/binaryen/disposable_spec.cr`

- [ ] **Step 1: Write the failing spec**

```crystal
# spec/binaryen/disposable_spec.cr
require "../spec_helper"

private class Sentinel
  include Binaryen::Disposable
  getter close_count = 0

  protected def do_close : Nil
    @close_count += 1
  end
end

describe Binaryen::Disposable do
  it "starts open" do
    Sentinel.new.closed?.should be_false
  end

  it "calls do_close on close" do
    s = Sentinel.new
    s.close
    s.closed?.should be_true
    s.close_count.should eq(1)
  end

  it "is idempotent" do
    s = Sentinel.new
    s.close
    s.close
    s.close_count.should eq(1)
  end

  it "exposes #dispose as an alias of #close" do
    s = Sentinel.new
    s.dispose
    s.closed?.should be_true
  end
end
```

- [ ] **Step 2: Run, expect failure**

Run: `crystal spec spec/binaryen/disposable_spec.cr`
Expected: error — `Binaryen::Disposable` undefined.

- [ ] **Step 3: Implement the mixin**

```crystal
# src/binaryen/disposable.cr
module Binaryen
  module Disposable
    @closed = false

    def closed? : Bool
      @closed
    end

    def close : Nil
      return if @closed
      @closed = true
      do_close
    end

    def dispose : Nil
      close
    end

    def finalize
      close
    end

    protected abstract def do_close : Nil
  end
end
```

- [ ] **Step 4: Require it from the entry point**

In `src/binaryen.cr`, add `require "./binaryen/disposable"` after the `require "./binaryen/lib_binaryen"` line.

- [ ] **Step 5: Run, expect pass**

Run: `crystal spec spec/binaryen/disposable_spec.cr`
Expected: 4 examples, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/disposable.cr src/binaryen.cr spec/binaryen/disposable_spec.cr
git commit -m "Binaryen::Disposable mixin"
```

---

## Task 7: Error types

**Files:**
- Create: `src/binaryen/error.cr`
- Create: `spec/binaryen/error_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/error_spec.cr
require "../spec_helper"

describe Binaryen::Error do
  it "has the documented hierarchy" do
    Binaryen::ValidationError.new("x").should be_a(Binaryen::Error)
    Binaryen::ParseError.new("x").should be_a(Binaryen::Error)
    Binaryen::UnsupportedFeatureError.new("x").should be_a(Binaryen::Error)
    Binaryen::DisposedError.new("x").should be_a(Binaryen::Error)
    Binaryen::Error.new("x").should be_a(Exception)
  end
end
```

- [ ] **Step 2: Run, expect failure**

Run: `crystal spec spec/binaryen/error_spec.cr` — fails (constants undefined).

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/error.cr
module Binaryen
  class Error < Exception
  end

  class ValidationError < Error
  end

  class ParseError < Error
  end

  class UnsupportedFeatureError < Error
  end

  class DisposedError < Error
  end
end
```

- [ ] **Step 4: Require from entry point**

Add `require "./binaryen/error"` after `disposable`.

- [ ] **Step 5: Run, expect pass**

Run: `crystal spec spec/binaryen/error_spec.cr` — 1 example, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/error.cr src/binaryen.cr spec/binaryen/error_spec.cr
git commit -m "Binaryen error hierarchy"
```

---

## Task 8: `Binaryen::Type` struct

**Files:**
- Create: `src/binaryen/type.cr`
- Create: `spec/binaryen/type_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/type_spec.cr
require "../spec_helper"

describe Binaryen::Type do
  it "exposes value-type singletons" do
    Binaryen::Type.i32.should eq(Binaryen::Type.i32)
    Binaryen::Type.i64.should_not eq(Binaryen::Type.i32)
    Binaryen::Type.none.should eq(Binaryen::Type.none)
    Binaryen::Type.auto.should eq(Binaryen::Type.auto)
  end

  it "builds tuple types via Type[...]" do
    t = Binaryen::Type[Binaryen::Type.i32, Binaryen::Type.f64]
    t.should_not eq(Binaryen::Type.i32)
    t.arity.should eq(2)
  end

  it "knows the arity of singletons" do
    Binaryen::Type.i32.arity.should eq(1)
    Binaryen::Type.none.arity.should eq(0)
  end

  it "round-trips through to_unsafe" do
    raw = Binaryen::Type.i32.to_unsafe
    Binaryen::Type.new(raw).should eq(Binaryen::Type.i32)
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/type.cr
module Binaryen
  struct Type
    def initialize(@raw : LibBinaryen::BinaryenType)
    end

    def self.none : Type;        new(LibBinaryen.type_none) end
    def self.i32 : Type;         new(LibBinaryen.type_int32) end
    def self.i64 : Type;         new(LibBinaryen.type_int64) end
    def self.f32 : Type;         new(LibBinaryen.type_float32) end
    def self.f64 : Type;         new(LibBinaryen.type_float64) end
    def self.v128 : Type;        new(LibBinaryen.type_vec128) end
    def self.funcref : Type;     new(LibBinaryen.type_funcref) end
    def self.externref : Type;   new(LibBinaryen.type_externref) end
    def self.anyref : Type;      new(LibBinaryen.type_anyref) end
    def self.unreachable : Type; new(LibBinaryen.type_unreachable) end
    def self.auto : Type;        new(LibBinaryen.type_auto) end

    def self.[](*types : Type) : Type
      arr = types.to_a.map(&.to_unsafe)
      new(LibBinaryen.type_create(arr.to_unsafe, arr.size.to_u32))
    end

    def arity : UInt32
      LibBinaryen.type_arity(@raw)
    end

    def to_unsafe : LibBinaryen::BinaryenType
      @raw
    end

    def ==(other : Type) : Bool
      @raw == other.@raw
    end

    def hash(hasher)
      @raw.hash(hasher)
    end
  end
end
```

If the generated method names differ (e.g., `LibBinaryen.type_int32` vs `LibBinaryen.type_i32`), adjust to match what's in `src/binaryen/lib_binaryen.cr`.

- [ ] **Step 4: Require from entry point**

Add `require "./binaryen/type"`.

- [ ] **Step 5: Run, expect pass**

Run: `crystal spec spec/binaryen/type_spec.cr`
Expected: 4 examples, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/type.cr src/binaryen.cr spec/binaryen/type_spec.cr
git commit -m "Binaryen::Type: singletons + tuples"
```

---

## Task 9: `Binaryen::Literal` struct

**Files:**
- Create: `src/binaryen/literal.cr`
- Create: `spec/binaryen/literal_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/literal_spec.cr
require "../spec_helper"

describe Binaryen::Literal do
  it "constructs i32 literals" do
    lit = Binaryen::Literal.i32(7)
    lit.type.should eq(Binaryen::Type.i32)
  end

  it "constructs i64 / f32 / f64 literals" do
    Binaryen::Literal.i64(99_i64).type.should eq(Binaryen::Type.i64)
    Binaryen::Literal.f32(1.5_f32).type.should eq(Binaryen::Type.f32)
    Binaryen::Literal.f64(2.5).type.should eq(Binaryen::Type.f64)
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/literal.cr
module Binaryen
  struct Literal
    def initialize(@raw : LibBinaryen::BinaryenLiteral)
    end

    def self.i32(value : Int32) : Literal
      new(LibBinaryen.literal_int32(value))
    end

    def self.i64(value : Int64) : Literal
      new(LibBinaryen.literal_int64(value))
    end

    def self.f32(value : Float32) : Literal
      new(LibBinaryen.literal_float32(value))
    end

    def self.f64(value : Float64) : Literal
      new(LibBinaryen.literal_float64(value))
    end

    def type : Type
      Type.new(@raw.type)
    end

    def to_unsafe : LibBinaryen::BinaryenLiteral
      @raw
    end
  end
end
```

`@raw.type` assumes the generated `BinaryenLiteral` struct exposes a `type` field; if the generated field name differs (`type_`, `kind`, etc.), adjust.

- [ ] **Step 4: Require from entry point** — `require "./binaryen/literal"`.

- [ ] **Step 5: Run, expect pass** — 2 examples, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/literal.cr src/binaryen.cr spec/binaryen/literal_spec.cr
git commit -m "Binaryen::Literal value constructors"
```

---

## Task 10: `Binaryen::Op` enum (tier-1 ops)

**Files:**
- Create: `src/binaryen/op.cr`
- Create: `spec/binaryen/op_spec.cr`

For tier 1 we hand-curate the enum to the MVP op set. Names mirror the binaryen-c constructors with the `Binaryen` prefix dropped (e.g., `BinaryenAddInt32` → `AddI32`).

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/op_spec.cr
require "../spec_helper"

describe Binaryen::Op do
  it "wraps the binaryen-c op constructor for AddI32" do
    Binaryen::Op::AddI32.to_unsafe.should eq(LibBinaryen.add_int32)
  end

  it "knows distinct ops are distinct" do
    Binaryen::Op::AddI32.should_not eq(Binaryen::Op::SubI32)
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/op.cr
module Binaryen
  # Tier-1 operator codes. Wraps the BinaryenOp values returned by
  # `BinaryenAdd*`, `BinaryenSub*`, etc.
  struct Op
    {% for name, fun_name in {
                              AddI32:   :add_int32,
                              SubI32:   :sub_int32,
                              MulI32:   :mul_int32,
                              DivSI32:  :div_s_int32,
                              DivUI32:  :div_u_int32,
                              EqI32:    :eq_int32,
                              NeI32:    :ne_int32,
                              LtSI32:   :lt_s_int32,
                              LtUI32:   :lt_u_int32,
                              GtSI32:   :gt_s_int32,
                              GtUI32:   :gt_u_int32,
                              LeSI32:   :le_s_int32,
                              GeSI32:   :ge_s_int32,
                              EqzI32:   :eqz_int32,
                              AddI64:   :add_int64,
                              SubI64:   :sub_int64,
                              MulI64:   :mul_int64,
                              AddF32:   :add_float32,
                              SubF32:   :sub_float32,
                              MulF32:   :mul_float32,
                              DivF32:   :div_float32,
                              AddF64:   :add_float64,
                              SubF64:   :sub_float64,
                              MulF64:   :mul_float64,
                              DivF64:   :div_float64,
                              NegF32:   :neg_float32,
                              NegF64:   :neg_float64,
                              AbsF32:   :abs_float32,
                              AbsF64:   :abs_float64,
                            } %}
      {{name.id}} = new(LibBinaryen.{{fun_name.id}})
    {% end %}

    def initialize(@raw : LibBinaryen::BinaryenOp)
    end

    def to_unsafe : LibBinaryen::BinaryenOp
      @raw
    end

    def ==(other : Op) : Bool
      @raw == other.@raw
    end
  end
end
```

If `BinaryenOp` is generated as a plain integer alias rather than a struct field, the comparison and `to_unsafe` still hold. Confirm method names against `lib_binaryen.cr`. If a name is mistranslated by `crystal_lib`, fix it in `generate.sh` rather than working around it here.

- [ ] **Step 4: Require from entry point** — `require "./binaryen/op"`.

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/op.cr src/binaryen.cr spec/binaryen/op_spec.cr
git commit -m "Binaryen::Op enum (tier-1 ops)"
```

---

## Task 11: Value-typed wrappers — `Expression`, `Function`, `Export`, `Import`, `Global`, `Memory`, `Table`

**Files:**
- Create: `src/binaryen/expression.cr`
- Create: `src/binaryen/function.cr` (holds Function + Export + Import + Global + Memory + Table to keep related types together)

These are thin value-wrappers around opaque `BinaryenXxxRef` pointers. They expose `to_unsafe` and `==`. They do NOT include `Disposable` — they're owned by the `Module` that produced them.

- [ ] **Step 1: Write the spec**

Skip a dedicated spec for now — these wrappers are exercised by Task 13 onward through the `Module` API. (We can add direct specs later if a wrapper grows logic.)

- [ ] **Step 2: Implement Expression**

```crystal
# src/binaryen/expression.cr
module Binaryen
  struct Expression
    def initialize(@raw : LibBinaryen::BinaryenExpressionRef)
    end

    def to_unsafe : LibBinaryen::BinaryenExpressionRef
      @raw
    end

    def ==(other : Expression) : Bool
      @raw == other.@raw
    end
  end
end
```

- [ ] **Step 3: Implement the entity wrappers**

```crystal
# src/binaryen/function.cr
module Binaryen
  struct Function
    def initialize(@raw : LibBinaryen::BinaryenFunctionRef)
    end

    def to_unsafe; @raw; end
    def ==(other : Function); @raw == other.@raw; end
  end

  struct Export
    def initialize(@raw : LibBinaryen::BinaryenExportRef)
    end

    def to_unsafe; @raw; end
    def ==(other : Export); @raw == other.@raw; end
  end

  struct Import
    getter kind : ExternalKind
    getter ext_module : String
    getter base : String
    getter internal : String

    def initialize(@kind, @ext_module, @base, @internal)
    end
  end

  struct Global
    def initialize(@raw : LibBinaryen::BinaryenGlobalRef)
    end

    def to_unsafe; @raw; end
    def ==(other : Global); @raw == other.@raw; end
  end

  struct Memory
    def initialize(@name : String)
    end

    getter name : String
  end

  struct Table
    def initialize(@raw : LibBinaryen::BinaryenTableRef)
    end

    def to_unsafe; @raw; end
    def ==(other : Table); @raw == other.@raw; end
  end

  enum ExternalKind : UInt32
    Function = 0
    Table    = 1
    Memory   = 2
    Global   = 3
    Tag      = 4
  end
end
```

`ExternalKind` integer values mirror the binaryen-c return values from `BinaryenExternalFunction()` etc. After Task 4, sanity-check these against the generated header — if values differ, prefer fetching them from `LibBinaryen.external_function`/`...` rather than hardcoding.

- [ ] **Step 4: Require from entry point**

Add `require "./binaryen/expression"` and `require "./binaryen/function"`.

- [ ] **Step 5: Verify it compiles**

Run: `crystal spec --no-color`
Expected: still passes (no new specs yet, existing ones still green).

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/expression.cr src/binaryen/function.cr src/binaryen.cr
git commit -m "Binaryen entity value-wrappers"
```

---

## Task 12: `Binaryen::Module` — create / dispose / open / `to_unsafe`

**Files:**
- Create: `src/binaryen/module.cr`
- Create: `spec/binaryen/module_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/module_spec.cr
require "../spec_helper"

describe Binaryen::Module do
  it "creates and disposes via .new" do
    mod = Binaryen::Module.new
    mod.closed?.should be_false
    mod.dispose
    mod.closed?.should be_true
  end

  it "disposes via the block form" do
    captured : Binaryen::Module? = nil
    Binaryen::Module.open do |mod|
      captured = mod
      mod.closed?.should be_false
    end
    captured.not_nil!.closed?.should be_true
  end

  it "raises DisposedError on to_unsafe after close" do
    mod = Binaryen::Module.new
    mod.close
    expect_raises(Binaryen::DisposedError) { mod.to_unsafe }
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/module.cr
module Binaryen
  # A WebAssembly module under construction or being read.
  #
  # Not thread-safe; binaryen-c is not thread-safe, and this wrapper
  # holds no internal lock. Coordinate access externally.
  class Module
    include Disposable

    def self.new : Module
      new(LibBinaryen.module_create)
    end

    def self.open(& : Module ->)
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

- [ ] **Step 4: Require from entry point** — `require "./binaryen/module"`.

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/module.cr src/binaryen.cr spec/binaryen/module_spec.cr
git commit -m "Binaryen::Module create/dispose/open"
```

---

## Task 13: `Module` value/local/global expression methods

**Files:**
- Create: `src/binaryen/module/expressions.cr`
- Create: `spec/binaryen/expression_spec.cr`

`Module` reopens itself across multiple files (Crystal supports this).

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/expression_spec.cr
require "../spec_helper"

describe Binaryen::Module do
  it "creates const expressions" do
    Binaryen::Module.open do |mod|
      e = mod.const(Binaryen::Literal.i32(42))
      e.should be_a(Binaryen::Expression)
    end
  end

  it "creates local_get / local_set / local_tee" do
    Binaryen::Module.open do |mod|
      v = mod.local_get(0_u32, Binaryen::Type.i32)
      mod.local_set(0_u32, v).should be_a(Binaryen::Expression)
      mod.local_tee(0_u32, v, Binaryen::Type.i32).should be_a(Binaryen::Expression)
    end
  end

  it "creates global_get / global_set" do
    Binaryen::Module.open do |mod|
      mod.add_global("g", Binaryen::Type.i32, mutable: true,
                     init: mod.const(Binaryen::Literal.i32(0)))
      e = mod.global_get("g", Binaryen::Type.i32)
      e.should be_a(Binaryen::Expression)
      mod.global_set("g", mod.const(Binaryen::Literal.i32(7))).should be_a(Binaryen::Expression)
    end
  end

  it "creates binary / unary / select expressions" do
    Binaryen::Module.open do |mod|
      lhs = mod.const(Binaryen::Literal.i32(1))
      rhs = mod.const(Binaryen::Literal.i32(2))
      mod.binary(Binaryen::Op::AddI32, lhs, rhs).should be_a(Binaryen::Expression)
      mod.unary(Binaryen::Op::EqzI32, lhs).should be_a(Binaryen::Expression)
      mod.select(lhs, rhs, lhs, Binaryen::Type.i32).should be_a(Binaryen::Expression)
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/module/expressions.cr
class Binaryen::Module
  def const(literal : Literal) : Expression
    Expression.new(LibBinaryen.const(self, literal.to_unsafe))
  end

  def local_get(index : UInt32, type : Type) : Expression
    Expression.new(LibBinaryen.local_get(self, index, type.to_unsafe))
  end

  def local_set(index : UInt32, value : Expression) : Expression
    Expression.new(LibBinaryen.local_set(self, index, value.to_unsafe))
  end

  def local_tee(index : UInt32, value : Expression, type : Type) : Expression
    Expression.new(LibBinaryen.local_tee(self, index, value.to_unsafe, type.to_unsafe))
  end

  def global_get(name : String, type : Type) : Expression
    Expression.new(LibBinaryen.global_get(self, name, type.to_unsafe))
  end

  def global_set(name : String, value : Expression) : Expression
    Expression.new(LibBinaryen.global_set(self, name, value.to_unsafe))
  end

  def binary(op : Op, lhs : Expression, rhs : Expression) : Expression
    Expression.new(LibBinaryen.binary(self, op.to_unsafe, lhs.to_unsafe, rhs.to_unsafe))
  end

  def unary(op : Op, value : Expression) : Expression
    Expression.new(LibBinaryen.unary(self, op.to_unsafe, value.to_unsafe))
  end

  def select(cond : Expression, a : Expression, b : Expression, type : Type) : Expression
    Expression.new(LibBinaryen.select(self, cond.to_unsafe, a.to_unsafe, b.to_unsafe, type.to_unsafe))
  end
end
```

If the generated FFI uses `LibBinaryen::C` or unprefixed names, adjust. Use `mod.to_unsafe` implicitly via the `to_unsafe` Crystal convention (passing `self` works because `to_unsafe` returns the ref).

- [ ] **Step 4: Require from module** — at the *bottom* of `src/binaryen/module.cr` add `require "./module/expressions"`. (Reopening `Module` across files works because Crystal merges the class.)

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/module/expressions.cr src/binaryen/module.cr spec/binaryen/expression_spec.cr
git commit -m "Module: const/local/global/binary/unary/select"
```

---

## Task 14: `Module` control-flow expression methods

**Files:**
- Modify: `src/binaryen/module/expressions.cr`
- Modify: `spec/binaryen/expression_spec.cr`

- [ ] **Step 1: Add the spec cases**

Append to `spec/binaryen/expression_spec.cr`:

```crystal
describe Binaryen::Module do
  it "creates blocks, ifs, loops, br, br_table" do
    Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      one = mod.const(Binaryen::Literal.i32(1))
      two = mod.const(Binaryen::Literal.i32(2))

      mod.block(nil, [one, two], type: i32).should be_a(Binaryen::Expression)
      mod.block("lbl", [one], type: i32).should be_a(Binaryen::Expression)
      mod.if(one, two, mod.const(Binaryen::Literal.i32(3))).should be_a(Binaryen::Expression)
      mod.loop("l", one).should be_a(Binaryen::Expression)
      mod.br("l").should be_a(Binaryen::Expression)
      mod.br_table(["a", "b"], "default", one).should be_a(Binaryen::Expression)
      mod.return_(one).should be_a(Binaryen::Expression)
      mod.nop.should be_a(Binaryen::Expression)
      mod.unreachable.should be_a(Binaryen::Expression)
    end
  end

  it "creates calls" do
    Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      mod.add_function_import("ext", "env", "ext", params: i32, results: i32)
      e = mod.call("ext", [mod.const(Binaryen::Literal.i32(1))], i32)
      e.should be_a(Binaryen::Expression)
    end
  end
end
```

- [ ] **Step 2: Run, expect failures**

- [ ] **Step 3: Add control-flow methods**

Append to `src/binaryen/module/expressions.cr`:

```crystal
class Binaryen::Module
  def block(name : String?, children : Array(Expression),
            type : Type = Type.auto) : Expression
    raw_children = children.map(&.to_unsafe)
    Expression.new(LibBinaryen.block(self, name, raw_children.to_unsafe,
                                     raw_children.size.to_u32, type.to_unsafe))
  end

  def if(cond : Expression, then_ : Expression, else_ : Expression? = nil) : Expression
    Expression.new(LibBinaryen.if(self, cond.to_unsafe, then_.to_unsafe,
                                  else_.try(&.to_unsafe) || Pointer(Void).null))
  end

  def loop(name : String, body : Expression) : Expression
    Expression.new(LibBinaryen.loop(self, name, body.to_unsafe))
  end

  def br(name : String, cond : Expression? = nil, value : Expression? = nil) : Expression
    Expression.new(LibBinaryen.break(self, name,
                                     cond.try(&.to_unsafe) || Pointer(Void).null,
                                     value.try(&.to_unsafe) || Pointer(Void).null))
  end

  def br_table(names : Array(String), default : String,
               cond : Expression, value : Expression? = nil) : Expression
    raw_names = names.map(&.to_unsafe)
    Expression.new(LibBinaryen.switch(self, raw_names.to_unsafe,
                                      raw_names.size.to_u32, default,
                                      cond.to_unsafe,
                                      value.try(&.to_unsafe) || Pointer(Void).null))
  end

  def call(target : String, args : Array(Expression), result_type : Type) : Expression
    raw_args = args.map(&.to_unsafe)
    Expression.new(LibBinaryen.call(self, target, raw_args.to_unsafe,
                                    raw_args.size.to_u32, result_type.to_unsafe))
  end

  def return_(value : Expression? = nil) : Expression
    Expression.new(LibBinaryen.return(self, value.try(&.to_unsafe) || Pointer(Void).null))
  end

  def nop : Expression
    Expression.new(LibBinaryen.nop(self))
  end

  def unreachable : Expression
    Expression.new(LibBinaryen.unreachable(self))
  end
end
```

The C names `BinaryenIf`, `BinaryenBreak`, `BinaryenSwitch`, `BinaryenReturn` likely become `LibBinaryen.if`, `.break`, `.switch`, `.return` respectively after prefix stripping. `if` and `return` are Crystal keywords but legal as method names on `LibBinaryen` (they're `fun` declarations, not control flow). Confirm against the generated file.

- [ ] **Step 4: Run, expect pass.**

- [ ] **Step 5: Commit**

```bash
git add src/binaryen/module/expressions.cr spec/binaryen/expression_spec.cr
git commit -m "Module: control-flow expressions + call"
```

---

## Task 15: `Module` declarations — `add_function`, exports, imports, globals

**Files:**
- Create: `src/binaryen/module/declarations.cr`
- Create: `spec/binaryen/declarations_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/declarations_spec.cr
require "../spec_helper"

describe Binaryen::Module do
  it "adds a function and exports it" do
    Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      body = mod.binary(Binaryen::Op::AddI32,
        mod.local_get(0_u32, i32), mod.local_get(1_u32, i32))
      fn = mod.add_function("add",
        params: Binaryen::Type[i32, i32], results: i32,
        vars: [] of Binaryen::Type, body: body)
      fn.should be_a(Binaryen::Function)
      mod.add_function_export("add", "add").should be_a(Binaryen::Export)
    end
  end

  it "imports a function" do
    Binaryen::Module.open do |mod|
      imp = mod.add_function_import("log", "env", "log",
        params: Binaryen::Type.i32, results: Binaryen::Type.none)
      imp.kind.should eq(Binaryen::ExternalKind::Function)
      imp.ext_module.should eq("env")
      imp.base.should eq("log")
      imp.internal.should eq("log")
    end
  end

  it "adds a mutable global" do
    Binaryen::Module.open do |mod|
      mod.add_global("g", Binaryen::Type.i32, mutable: true,
                     init: mod.const(Binaryen::Literal.i32(1))).should be_a(Binaryen::Global)
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/module/declarations.cr
class Binaryen::Module
  def add_function(name : String, params : Type, results : Type,
                   vars : Array(Type), body : Expression) : Function
    raw_vars = vars.map(&.to_unsafe)
    Function.new(LibBinaryen.add_function(self, name,
                                          params.to_unsafe, results.to_unsafe,
                                          raw_vars.to_unsafe, raw_vars.size.to_u32,
                                          body.to_unsafe))
  end

  def add_function_export(internal : String, external : String) : Export
    Export.new(LibBinaryen.add_function_export(self, internal, external))
  end

  # Returns Nil because BinaryenAddFunctionImport is void in binaryen-c.
  # (The design doc lists `Import` as the return type; reconcile during
  # implementation: either (a) leave as Nil and update the design, or (b)
  # construct an `Import` value record from the inputs and return it.
  # Recommend (b) for symmetry with add_function/add_global.)
  def add_function_import(internal : String, ext_module : String, ext_base : String,
                          params : Type, results : Type) : Import
    LibBinaryen.add_function_import(self, internal, ext_module, ext_base,
                                    params.to_unsafe, results.to_unsafe)
    Import.new(ExternalKind::Function, ext_module, ext_base, internal)
  end

  def add_global(name : String, type : Type, mutable : Bool, init : Expression) : Global
    Global.new(LibBinaryen.add_global(self, name, type.to_unsafe, mutable, init.to_unsafe))
  end
end
```

- [ ] **Step 4: Require from `module.cr`** — append `require "./module/declarations"` after the expressions require.

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/module/declarations.cr src/binaryen/module.cr spec/binaryen/declarations_spec.cr
git commit -m "Module: add_function/export/import/global"
```

---

## Task 16: `Module` memory + features

**Files:**
- Modify: `src/binaryen/module/declarations.cr`
- Modify: `spec/binaryen/declarations_spec.cr`
- Create: `src/binaryen/features.cr`

- [ ] **Step 1: Add features enum**

```crystal
# src/binaryen/features.cr
module Binaryen
  @[Flags]
  enum Features : UInt32
    MVP                 = 0
    Atomics             = 1 << 0
    BulkMemory          = 1 << 1
    MutableGlobals      = 1 << 2
    NontrappingFPToInt  = 1 << 3
    SignExt             = 1 << 4
    SIMD128             = 1 << 5
    ExceptionHandling   = 1 << 6
    TailCall            = 1 << 7
    ReferenceTypes      = 1 << 8
    Multivalue          = 1 << 9
    GC                  = 1 << 10
    Memory64            = 1 << 11
    RelaxedSIMD         = 1 << 12
    ExtendedConst       = 1 << 13
    Strings             = 1 << 14
    MultiMemory         = 1 << 15
  end
end
```

Bit values mirror `BinaryenFeatureXxx()` returns. After Task 4, validate by replacing the constants with calls to `LibBinaryen.feature_atomics` etc. if that keeps the binding faithful — feature flags shift over time; reading them from binaryen-c is the safer long-term choice.

- [ ] **Step 2: Add memory + features specs**

```crystal
# Append to spec/binaryen/declarations_spec.cr
describe Binaryen::Module do
  it "adds a memory" do
    Binaryen::Module.open do |mod|
      mem = mod.add_memory(initial: 1_u32, maximum: nil, export_name: "memory")
      mem.name.should eq("0")  # binaryen default name
    end
  end

  it "sets and reads features" do
    Binaryen::Module.open do |mod|
      mod.set_features(Binaryen::Features::SignExt | Binaryen::Features::Multivalue)
      mod.features.should eq(Binaryen::Features::SignExt | Binaryen::Features::Multivalue)
    end
  end
end
```

- [ ] **Step 3: Run, expect failure**

- [ ] **Step 4: Implement**

Append to `src/binaryen/module/declarations.cr`:

```crystal
class Binaryen::Module
  def add_memory(initial : UInt32, maximum : UInt32?, export_name : String? = nil,
                 shared : Bool = false) : Memory
    LibBinaryen.set_memory(self,
      initial,
      maximum || initial,                                 # 0 = no max in binaryen-c, nil → ==initial
      export_name,
      Pointer(LibC::Char).null, Pointer(UInt32).null,    # segments
      Pointer(UInt8).null, Pointer(UInt32).null, Pointer(UInt32).null,
      0_u32,
      shared,
      false,                                              # memory64
      "0")                                                # internal name
    Memory.new("0")
  end

  def set_features(features : Features) : Nil
    LibBinaryen.module_set_features(self, features.to_u32)
  end

  def features : Features
    Features.new(LibBinaryen.module_get_features(self))
  end
end
```

`set_memory`'s C signature has many parameters (segments, etc.) — the precise call site here is provisional. Read the generated `LibBinaryen.set_memory` declaration after Task 4 and adjust positional args accordingly. If the resulting call shape is awkward, split into a helper that takes `MemorySegment` records and have `add_memory` forward to it.

- [ ] **Step 5: Require features**

Add `require "./binaryen/features"` to `src/binaryen.cr`.

- [ ] **Step 6: Run, expect pass.**

- [ ] **Step 7: Commit**

```bash
git add src/binaryen/features.cr src/binaryen/module/declarations.cr src/binaryen.cr spec/binaryen/declarations_spec.cr
git commit -m "Module: memory + features"
```

---

## Task 17: `Module` validation

**Files:**
- Create: `src/binaryen/module/serialize.cr`
- Create: `spec/binaryen/serialize_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/binaryen/serialize_spec.cr
require "../spec_helper"

private def build_add(mod)
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32), mod.local_get(1_u32, i32))
  mod.add_function("add", params: Binaryen::Type[i32, i32], results: i32,
                   vars: [] of Binaryen::Type, body: body)
  mod.add_function_export("add", "add")
end

describe Binaryen::Module do
  it "validates a well-formed module" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      mod.validate?.should be_true
      mod.validate!.should be(mod)
    end
  end

  it "raises ValidationError on a broken module" do
    Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      # body type mismatch: returns i32, declared return is f64
      bad = mod.const(Binaryen::Literal.i32(0))
      mod.add_function("bad", params: i32, results: Binaryen::Type.f64,
                       vars: [] of Binaryen::Type, body: bad)
      mod.validate?.should be_false
      expect_raises(Binaryen::ValidationError) { mod.validate! }
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/module/serialize.cr
class Binaryen::Module
  def validate? : Bool
    LibBinaryen.module_validate(self) != 0
  end

  def validate! : self
    LibBinaryen.set_colors_enabled(false)
    raise ValidationError.new("module failed validation") unless validate?
    self
  end
end
```

Stderr capture is deferred — `BinaryenSetColorsEnabled` reduces noise; binaryen still prints to stderr. If a follow-up improves this, it lands as its own change.

- [ ] **Step 4: Require from `module.cr`** — `require "./module/serialize"`.

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/module/serialize.cr src/binaryen/module.cr spec/binaryen/serialize_spec.cr
git commit -m "Module: validate? / validate!"
```

---

## Task 18: `Module` optimize / run_passes

**Files:**
- Modify: `src/binaryen/module/serialize.cr`
- Modify: `spec/binaryen/serialize_spec.cr`

- [ ] **Step 1: Add the spec**

```crystal
# Append to spec/binaryen/serialize_spec.cr
describe Binaryen::Module do
  it "optimize is callable" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      mod.optimize.should be_nil
      mod.validate!
    end
  end

  it "run_passes accepts a list" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      mod.run_passes(["dce", "remove-unused-names"]).should be_nil
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# Append to src/binaryen/module/serialize.cr
class Binaryen::Module
  def optimize : Nil
    LibBinaryen.module_optimize(self)
  end

  def run_passes(passes : Enumerable(String)) : Nil
    raw = passes.map(&.itself).to_a            # ensure it's an Array(String)
    cstrs = raw.map(&.to_unsafe)
    LibBinaryen.module_run_passes(self, cstrs.to_unsafe, cstrs.size.to_u32)
  end
end
```

- [ ] **Step 4: Run, expect pass.**

- [ ] **Step 5: Commit**

```bash
git add src/binaryen/module/serialize.cr spec/binaryen/serialize_spec.cr
git commit -m "Module: optimize / run_passes"
```

---

## Task 19: `Module` to_wat / to_wasm (+ IO variants)

**Files:**
- Modify: `src/binaryen/module/serialize.cr`
- Modify: `spec/binaryen/serialize_spec.cr`

- [ ] **Step 1: Add the spec**

```crystal
# Append to spec/binaryen/serialize_spec.cr
describe Binaryen::Module do
  it "emits WAT containing the function name" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      wat = mod.to_wat
      wat.should contain("add")
    end
  end

  it "writes WAT into an IO" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      io = IO::Memory.new
      n = mod.to_wat(io)
      n.should eq(io.size.to_i64)
      io.to_s.should contain("add")
    end
  end

  it "emits valid WASM bytes" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      bytes = mod.to_wasm
      bytes[0..3].should eq(Bytes[0x00, 0x61, 0x73, 0x6d])  # \0asm
    end
  end

  it "writes WASM into an IO" do
    Binaryen::Module.open do |mod|
      build_add(mod)
      io = IO::Memory.new
      n = mod.to_wasm(io)
      n.should eq(io.size.to_i64)
      io.to_slice[0..3].should eq(Bytes[0x00, 0x61, 0x73, 0x6d])
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# Append to src/binaryen/module/serialize.cr
class Binaryen::Module
  def to_wat : String
    ptr = LibBinaryen.module_allocate_and_write_text(self)
    String.new(ptr).tap { LibC.free(ptr.as(Void*)) }
  end

  def to_wat(io : IO) : Int64
    str = to_wat
    bytes = str.to_slice
    io.write(bytes)
    bytes.size.to_i64
  end

  def to_wasm : Bytes
    result = LibBinaryen.module_allocate_and_write(self, Pointer(LibC::Char).null)
    bytes = Bytes.new(result.binary.as(UInt8*), result.binary_bytes)
    out = Bytes.new(bytes.size)
    out.copy_from(bytes)
    LibC.free(result.binary.as(Void*))
    out
  end

  def to_wasm(io : IO) : Int64
    bytes = to_wasm
    io.write(bytes)
    bytes.size.to_i64
  end
end
```

Two C calls of note: `BinaryenModuleAllocateAndWrite` returns a struct with `binary`, `binaryBytes`, optional `sourceMap`. `BinaryenModuleAllocateAndWriteText` returns a `*char`. After Task 4, confirm field names — `crystal_lib` typically lowercases (`binary`, `binary_bytes`).

- [ ] **Step 4: Require LibC at top of file**

Add `require "c/stdlib"` (or `require "c/string"` / use `LibC.free`) at the top of `src/binaryen/module/serialize.cr` if `LibC.free` isn't available without it. (Crystal's stdlib already declares `LibC.free` via `require "c/stdlib"`.)

- [ ] **Step 5: Run, expect pass.**

- [ ] **Step 6: Commit**

```bash
git add src/binaryen/module/serialize.cr spec/binaryen/serialize_spec.cr
git commit -m "Module: to_wat / to_wasm + IO variants"
```

---

## Task 20: `Module.parse_text` / `Module.read`

**Files:**
- Modify: `src/binaryen/module.cr`
- Modify: `spec/binaryen/module_spec.cr`

- [ ] **Step 1: Add the spec**

```crystal
# Append to spec/binaryen/module_spec.cr
describe Binaryen::Module do
  it "parses WAT" do
    src = <<-WAT
    (module
      (func (export "id") (param i32) (result i32) (local.get 0)))
    WAT
    mod = Binaryen::Module.parse_text(src)
    begin
      mod.validate!
      mod.to_wat.should contain("id")
    ensure
      mod.dispose
    end
  end

  it "raises ParseError on bad WAT" do
    expect_raises(Binaryen::ParseError) do
      Binaryen::Module.parse_text("(module BROKEN")
    end
  end

  it "reads WASM bytes" do
    bytes = Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      mod.add_function("id", params: i32, results: i32,
                       vars: [] of Binaryen::Type,
                       body: mod.local_get(0_u32, i32))
      mod.add_function_export("id", "id")
      mod.to_wasm
    end

    mod = Binaryen::Module.read(bytes)
    begin
      mod.validate!
    ensure
      mod.dispose
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# Append to src/binaryen/module.cr (above the trailing requires)
class Binaryen::Module
  def self.parse_text(wat : String) : Module
    ref = LibBinaryen.module_parse(wat)
    raise ParseError.new("invalid wat") if ref.null?
    new(ref)
  end

  def self.read(bytes : Bytes) : Module
    ref = LibBinaryen.module_read(bytes.to_unsafe.as(LibC::Char*), bytes.size)
    raise ParseError.new("invalid wasm binary") if ref.null?
    new(ref)
  end
end
```

- [ ] **Step 4: Run, expect pass.**

- [ ] **Step 5: Commit**

```bash
git add src/binaryen/module.cr spec/binaryen/module_spec.cr
git commit -m "Module: parse_text / read"
```

---

## Task 21: Round-trip spec

**Files:**
- Create: `spec/round_trip_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/round_trip_spec.cr
require "./spec_helper"

private def build_add : Binaryen::Module
  mod = Binaryen::Module.new
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32), mod.local_get(1_u32, i32))
  mod.add_function("add", params: Binaryen::Type[i32, i32], results: i32,
                   vars: [] of Binaryen::Type, body: body)
  mod.add_function_export("add", "add")
  mod
end

describe "round-trip" do
  it "WAT -> parse -> WAT preserves the function name" do
    original = build_add
    begin
      wat = original.to_wat
    ensure
      original.dispose
    end

    re = Binaryen::Module.parse_text(wat)
    begin
      re.validate!
      re.to_wat.should contain("add")
    ensure
      re.dispose
    end
  end

  it "WASM -> read -> WAT preserves the function name" do
    original = build_add
    bytes = original.to_wasm
    original.dispose

    re = Binaryen::Module.read(bytes)
    begin
      re.validate!
      re.to_wat.should contain("add")
    ensure
      re.dispose
    end
  end
end
```

- [ ] **Step 2: Run, expect pass.**

- [ ] **Step 3: Commit**

```bash
git add spec/round_trip_spec.cr
git commit -m "Round-trip spec: build → emit → parse"
```

---

## Task 22: Block DSL (toy)

**Files:**
- Create: `src/binaryen/dsl.cr`
- Create: `spec/dsl_spec.cr`

- [ ] **Step 1: Write the spec**

```crystal
# spec/dsl_spec.cr
require "./spec_helper"
require "../src/binaryen/dsl"

describe "Binaryen.build" do
  it "builds a simple add module" do
    mod = Binaryen.build do |b|
      b.func "add",
        params: {Binaryen::Type.i32, Binaryen::Type.i32},
        results: Binaryen::Type.i32 do |fn|
        fn.i32.add(fn.local_get(0), fn.local_get(1))
      end
      b.export_function "add"
    end
    begin
      mod.validate!
      mod.to_wat.should contain("add")
    ensure
      mod.dispose
    end
  end
end
```

- [ ] **Step 2: Run, expect failure**

- [ ] **Step 3: Implement**

```crystal
# src/binaryen/dsl.cr
require "./../binaryen"

module Binaryen
  def self.build(& : Builder ->) : Module
    mod = Module.new
    b = Builder.new(mod)
    yield b
    mod
  rescue ex
    mod.try(&.dispose)
    raise ex
  end

  class Builder
    def initialize(@module : Module)
    end

    def module : Module
      @module
    end

    def func(name : String, *,
             params : Tuple, results : Type,
             vars : Array(Type) = [] of Type,
             & : FnBuilder ->) : Function
      param_types = params.to_a.map { |t| t.as(Type) }
      params_t = case param_types.size
                 when 0 then Type.none
                 when 1 then param_types.first
                 else        Type[*param_types]
                 end
      fn = FnBuilder.new(@module, param_types)
      body = yield fn
      @module.add_function(name, params: params_t, results: results,
                           vars: vars, body: body)
    end

    def export_function(name : String, external : String = name) : Export
      @module.add_function_export(name, external)
    end
  end

  class FnBuilder
    def initialize(@module : Module, @param_types : Array(Type))
    end

    def local_get(index : Int) : Expression
      @module.local_get(index.to_u32, @param_types[index])
    end

    def i32 : OpProxy; OpProxy.new(@module, :i32) end
    def i64 : OpProxy; OpProxy.new(@module, :i64) end
    def f32 : OpProxy; OpProxy.new(@module, :f32) end
    def f64 : OpProxy; OpProxy.new(@module, :f64) end
  end

  class OpProxy
    OPS = {
      i32: {add: Op::AddI32, sub: Op::SubI32, mul: Op::MulI32},
      i64: {add: Op::AddI64, sub: Op::SubI64, mul: Op::MulI64},
      f32: {add: Op::AddF32, sub: Op::SubF32, mul: Op::MulF32, div: Op::DivF32},
      f64: {add: Op::AddF64, sub: Op::SubF64, mul: Op::MulF64, div: Op::DivF64},
    }

    def initialize(@module : Module, @ty : Symbol)
    end

    {% for name in %w(add sub mul) %}
      def {{name.id}}(lhs : Expression, rhs : Expression) : Expression
        op = OPS[@ty][:{{name.id}}]
        @module.binary(op, lhs, rhs)
      end
    {% end %}
  end
end
```

The DSL covers exactly the surface the spec exercises. Add more methods only when an example needs them; this is not the coverage layer.

- [ ] **Step 4: Run, expect pass.**

- [ ] **Step 5: Commit**

```bash
git add src/binaryen/dsl.cr spec/dsl_spec.cr
git commit -m "Block DSL for examples"
```

---

## Task 23: Examples + README

**Files:**
- Create: `examples/add_mirror.cr`
- Create: `examples/add_dsl.cr`
- Create: `examples/double_and_log.cr`
- Modify: `README.md`

- [ ] **Step 1: Write `examples/add_mirror.cr`** (copy from design doc Example A — same code as the spec, sans assertions, with `puts` and a `File.write` to demonstrate output).

- [ ] **Step 2: Write `examples/add_dsl.cr`** (design doc Example B).

- [ ] **Step 3: Write `examples/double_and_log.cr`** (design doc Example C).

- [ ] **Step 4: Run them**

```bash
crystal run examples/add_mirror.cr
crystal run examples/add_dsl.cr
crystal run examples/double_and_log.cr
```

Each should print WAT and exit 0.

- [ ] **Step 5: Replace README.md**

```markdown
# crystal-binaryen

Crystal bindings for [binaryen](https://github.com/WebAssembly/binaryen).
Two layers: a generated raw `LibBinaryen` FFI and an idiomatic `Binaryen::*`
wrapper around it.

## Installation

```yaml
dependencies:
  binaryen:
    github: bcardiff/crystal-binaryen
```

You also need `libbinaryen` available at link time. On macOS via Homebrew:
`brew install binaryen`. On Linux distros: package name varies; or build from
source. With nix/devenv, see this repo's `devenv.nix`.

## Usage

See `examples/`. The shortest one:

```crystal
require "binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32),
    mod.local_get(1_u32, i32))
  mod.add_function("add",
    params: Binaryen::Type[i32, i32], results: i32,
    vars: [] of Binaryen::Type, body: body)
  mod.add_function_export("add", "add")
  mod.validate!
  puts mod.to_wat
end
```

A small block DSL is available via `require "binaryen/dsl"` for hand-writing
toy modules (see `examples/add_dsl.cr`).

## Regenerating bindings

The raw layer in `src/binaryen/lib_binaryen.cr` is generated.
Re-run after bumping binaryen:

```sh
shards install
BINARYEN_INCLUDE=/path/to/binaryen/include scripts/generate.sh
```

`crystal_lib` is a development dependency; it isn't required at install time.

## Status

Tier-1 coverage: module create/dispose, value types, MVP expressions, function
add/export/import, memory, validate, optimize, write/read text+binary.
Tier-2 (atomics, SIMD, multivalue, ref types, exceptions, tail calls) and
Tier-3 (GC, type builder, relooper, expression runner) are exposed via
`require "binaryen/raw"` (`LibBinaryen.*`) ahead of friendly wrappers.

## License

MIT — see `LICENSE`.
```

- [ ] **Step 6: Commit**

```bash
git add examples/ README.md
git commit -m "Examples + README"
```

---

## Acceptance — full suite

- [ ] Run: `crystal spec`
  Expected: all examples passing, no failures.
- [ ] Run: `crystal tool format --check src/ spec/ examples/`
  Expected: no diffs.
- [ ] Run each example file with `crystal run`; each prints WAT and exits 0.

If any step fails, do not paper over it — open a follow-up task and fix the underlying issue.

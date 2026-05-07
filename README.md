# crystal-binaryen

Crystal bindings for [binaryen](https://github.com/WebAssembly/binaryen).
Two layers: a hand-curated `LibBinaryen` FFI and an idiomatic `Binaryen::*`
wrapper around it.

## Installation

```yaml
dependencies:
  binaryen:
    github: bcardiff/crystal-binaryen
```

You also need `libbinaryen` available at link time. Suggestions:

- macOS via Homebrew: `brew install binaryen`
- nix / devenv: see this repo's `devenv.nix`
- Linux distros: package name varies; or build from source

## Usage

The shortest example:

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

See `examples/` for a few more, including a memory + import example
(`double_and_log.cr`) and a small block DSL form (`add_dsl.cr`).

## Architecture

- `src/binaryen/lib_binaryen.cr` — hand-curated raw FFI for tier-1
  surface (~80 functions). Everything has correct return types.
- `src/binaryen/*.cr` — idiomatic wrappers (`Module`, `Type`, `Literal`,
  `Op`, `Expression`, `Function`, `Export`, `Import`, `Global`, `Memory`,
  errors, `Disposable` mixin).
- `src/binaryen/dsl.cr` — optional block DSL (`require "binaryen/dsl"`),
  used in examples.
- `src/binaryen/raw.cr` — re-exports `LibBinaryen` for power users
  (`require "binaryen/raw"`).

## Status

**Tier-1** (current): module create/dispose, value types, MVP expressions,
function add/export/import, memory, validate, optimize, write/read text+binary.

**Tier-2 / Tier-3** (future): atomics, SIMD, multivalue, ref types,
exceptions, tail calls, GC types, type builder, relooper, expression runner.
The plan is to wrap these once the `crystal_lib`-driven generator
(`scripts/generate.sh`) produces output with correct return types — at
present it loses return types for ~1290 of binaryen-c's 1381 functions, so
v0.1 is hand-curated.

## Known limitations

- `Binaryen::Module.parse_text` does not catch invalid WAT cleanly: the
  underlying `BinaryenModuleParse` aborts the process on parse errors
  rather than returning null. Pass only WAT you trust.
- The shard does not run wasm. It only emits, optimizes, parses, and
  prints modules. Use a runtime (wasmtime, wasmer, browser) to execute.

## Regenerating bindings (future)

The generator scripts in `scripts/` are kept as scaffolding for future
work. To regenerate when the underlying tooling is reliable:

```sh
shards install
BINARYEN_INCLUDE=/path/to/binaryen/include scripts/generate.sh
```

`crystal_lib` is a development dependency and is not required at install
time.

## License

MIT — see `LICENSE`.

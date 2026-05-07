# A module with a function import + a memory + a small body that calls
# the import.
require "../src/binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32

  mod.add_function_import("log", "env", "log",
    params: i32, results: Binaryen::Type.none)

  body = mod.block(nil, [
    mod.call("log", [mod.local_get(0_u32, i32)], Binaryen::Type.none),
    mod.binary(Binaryen::Op::MulI32,
      mod.local_get(0_u32, i32),
      mod.const(Binaryen::Literal.i32(2))),
  ], type: i32)

  mod.add_function("double_and_log", params: i32, results: i32,
    vars: [] of Binaryen::Type, body: body)
  mod.add_function_export("double_and_log", "double_and_log")
  mod.add_memory(initial: 1_u32, maximum: nil, export_name: "memory")
  mod.validate!
  puts mod.to_wat
end

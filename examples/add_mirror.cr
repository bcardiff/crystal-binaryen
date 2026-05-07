# Build the smallest interesting wasm module via the mirror API:
# a function `add(i32, i32) → i32` exported as "add".
require "../src/binaryen"

Binaryen::Module.open do |mod|
  i32 = Binaryen::Type.i32
  body = mod.binary(Binaryen::Op::AddI32,
    mod.local_get(0_u32, i32),
    mod.local_get(1_u32, i32))
  mod.add_function("add",
    params: Binaryen::Type[i32, i32], results: i32,
    vars: [] of Binaryen::Type,
    body: body)
  mod.add_function_export("add", "add")
  mod.validate!
  puts mod.to_wat
  File.write("/tmp/add.wasm", mod.to_wasm)
  puts "wasm bytes written: /tmp/add.wasm"
end

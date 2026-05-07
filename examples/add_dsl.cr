# Same `add` module, written using the optional block DSL.
require "../src/binaryen"
require "../src/binaryen/dsl"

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

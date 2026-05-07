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

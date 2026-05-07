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
      bad = mod.const(Binaryen::Literal.i32(0))
      mod.add_function("bad", params: i32, results: Binaryen::Type.f64,
                       vars: [] of Binaryen::Type, body: bad)
      mod.validate?.should be_false
      expect_raises(Binaryen::ValidationError) { mod.validate! }
    end
  end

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
      bytes[0..3].should eq(Bytes[0x00, 0x61, 0x73, 0x6d])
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

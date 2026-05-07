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
end

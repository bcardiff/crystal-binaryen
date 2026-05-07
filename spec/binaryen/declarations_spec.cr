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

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

  it "creates binary / unary / select expressions" do
    Binaryen::Module.open do |mod|
      lhs = mod.const(Binaryen::Literal.i32(1))
      rhs = mod.const(Binaryen::Literal.i32(2))
      mod.binary(Binaryen::Op::AddI32, lhs, rhs).should be_a(Binaryen::Expression)
      mod.unary(Binaryen::Op::EqzI32, lhs).should be_a(Binaryen::Expression)
      # NOTE: select has no type param
      mod.select(lhs, rhs, lhs).should be_a(Binaryen::Expression)
    end
  end
end

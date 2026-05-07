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

  it "creates blocks, ifs, loops, br, br_table, return_, nop, unreachable" do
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
end

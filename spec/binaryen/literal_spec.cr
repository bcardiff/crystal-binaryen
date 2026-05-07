require "../spec_helper"

describe Binaryen::Literal do
  it "constructs i32 literals" do
    lit = Binaryen::Literal.i32(7)
    lit.type.should eq(Binaryen::Type.i32)
  end

  it "constructs i64 / f32 / f64 literals" do
    Binaryen::Literal.i64(99_i64).type.should eq(Binaryen::Type.i64)
    Binaryen::Literal.f32(1.5_f32).type.should eq(Binaryen::Type.f32)
    Binaryen::Literal.f64(2.5).type.should eq(Binaryen::Type.f64)
  end
end

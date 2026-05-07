require "../spec_helper"

describe Binaryen::Type do
  it "exposes value-type singletons" do
    Binaryen::Type.i32.should eq(Binaryen::Type.i32)
    Binaryen::Type.i64.should_not eq(Binaryen::Type.i32)
    Binaryen::Type.none.should eq(Binaryen::Type.none)
    Binaryen::Type.auto.should eq(Binaryen::Type.auto)
  end

  it "builds tuple types via Type[...]" do
    t = Binaryen::Type[Binaryen::Type.i32, Binaryen::Type.f64]
    t.should_not eq(Binaryen::Type.i32)
    t.arity.should eq(2)
  end

  it "knows the arity of singletons" do
    Binaryen::Type.i32.arity.should eq(1)
    Binaryen::Type.none.arity.should eq(0)
  end

  it "round-trips through to_unsafe" do
    raw = Binaryen::Type.i32.to_unsafe
    Binaryen::Type.new(raw).should eq(Binaryen::Type.i32)
  end
end

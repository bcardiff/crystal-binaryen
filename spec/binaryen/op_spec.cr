require "../spec_helper"

describe Binaryen::Op do
  it "wraps the binaryen-c op constructor for AddI32" do
    Binaryen::Op::AddI32.to_unsafe.should eq(LibBinaryen.add_int32)
  end

  it "knows distinct ops are distinct" do
    Binaryen::Op::AddI32.should_not eq(Binaryen::Op::SubI32)
  end
end

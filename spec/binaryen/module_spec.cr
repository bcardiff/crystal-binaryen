require "../spec_helper"

describe Binaryen::Module do
  it "creates and disposes via .new" do
    mod = Binaryen::Module.new
    mod.closed?.should be_false
    mod.dispose
    mod.closed?.should be_true
  end

  it "disposes via the block form" do
    captured : Binaryen::Module? = nil
    Binaryen::Module.open do |mod|
      captured = mod
      mod.closed?.should be_false
    end
    captured.not_nil!.closed?.should be_true
  end

  it "raises DisposedError on to_unsafe after close" do
    mod = Binaryen::Module.new
    mod.close
    expect_raises(Binaryen::DisposedError) { mod.to_unsafe }
  end
end

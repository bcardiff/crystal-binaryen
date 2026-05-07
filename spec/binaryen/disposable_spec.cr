require "../spec_helper"

private class Sentinel
  include Binaryen::Disposable
  getter close_count = 0

  protected def do_close : Nil
    @close_count += 1
  end
end

describe Binaryen::Disposable do
  it "starts open" do
    Sentinel.new.closed?.should be_false
  end

  it "calls do_close on close" do
    s = Sentinel.new
    s.close
    s.closed?.should be_true
    s.close_count.should eq(1)
  end

  it "is idempotent" do
    s = Sentinel.new
    s.close
    s.close
    s.close_count.should eq(1)
  end

  it "exposes #dispose as an alias of #close" do
    s = Sentinel.new
    s.dispose
    s.closed?.should be_true
  end
end

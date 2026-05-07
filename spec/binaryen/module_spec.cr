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

  it "parses WAT" do
    src = <<-WAT
    (module
      (func (export "id") (param i32) (result i32) (local.get 0)))
    WAT
    mod = Binaryen::Module.parse_text(src)
    begin
      mod.validate!
      mod.to_wat.should contain("id")
    ensure
      mod.dispose
    end
  end

  # pending: binaryen aborts on invalid WAT - known binaryen-c limitation
  # it "raises ParseError on bad WAT" do
  #   expect_raises(Binaryen::ParseError) do
  #     Binaryen::Module.parse_text("(module BROKEN")
  #   end
  # end

  it "reads WASM bytes" do
    bytes = Binaryen::Module.open do |mod|
      i32 = Binaryen::Type.i32
      mod.add_function("id", params: i32, results: i32,
                       vars: [] of Binaryen::Type,
                       body: mod.local_get(0_u32, i32))
      mod.add_function_export("id", "id")
      mod.to_wasm
    end

    mod = Binaryen::Module.read(bytes)
    begin
      mod.validate!
    ensure
      mod.dispose
    end
  end
end

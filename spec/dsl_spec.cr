require "./spec_helper"
require "../src/binaryen/dsl"

describe "Binaryen.build" do
  it "builds a simple add module" do
    mod = Binaryen.build do |b|
      b.func "add",
        params: {Binaryen::Type.i32, Binaryen::Type.i32},
        results: Binaryen::Type.i32 do |fn|
        fn.i32.add(fn.local_get(0), fn.local_get(1))
      end
      b.export_function "add"
    end
    begin
      mod.validate!
      mod.to_wat.should contain("add")
    ensure
      mod.dispose
    end
  end
end

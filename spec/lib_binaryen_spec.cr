require "./spec_helper"

describe "LibBinaryen" do
  it "creates and disposes a module without crashing" do
    ref = LibBinaryen.module_create
    (ref != Pointer(Void).null).should be_true
    LibBinaryen.module_dispose(ref)
  end

  it "returns a stable singleton for type_int32" do
    LibBinaryen.type_int32.should eq(LibBinaryen.type_int32)
  end
end

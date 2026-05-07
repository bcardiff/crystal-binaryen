require "../spec_helper"

describe Binaryen::Error do
  it "has the documented hierarchy" do
    Binaryen::ValidationError.new("x").should be_a(Binaryen::Error)
    Binaryen::ParseError.new("x").should be_a(Binaryen::Error)
    Binaryen::UnsupportedFeatureError.new("x").should be_a(Binaryen::Error)
    Binaryen::DisposedError.new("x").should be_a(Binaryen::Error)
    Binaryen::Error.new("x").should be_a(Exception)
  end
end

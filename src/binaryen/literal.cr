module Binaryen
  struct Literal
    def initialize(@raw : LibBinaryen::Literal)
    end

    def self.i32(value : Int32) : Literal
      new(LibBinaryen.literal_int32(value))
    end

    def self.i64(value : Int64) : Literal
      new(LibBinaryen.literal_int64(value))
    end

    def self.f32(value : Float32) : Literal
      new(LibBinaryen.literal_float32(value))
    end

    def self.f64(value : Float64) : Literal
      new(LibBinaryen.literal_float64(value))
    end

    def type : Type
      Type.new(@raw.type)
    end

    def to_unsafe : LibBinaryen::Literal
      @raw
    end
  end
end

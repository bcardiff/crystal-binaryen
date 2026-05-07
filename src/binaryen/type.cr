module Binaryen
  struct Type
    def initialize(@raw : LibBinaryen::Type)
    end

    def self.none : Type
      new(LibBinaryen.type_none)
    end

    def self.i32 : Type
      new(LibBinaryen.type_int32)
    end

    def self.i64 : Type
      new(LibBinaryen.type_int64)
    end

    def self.f32 : Type
      new(LibBinaryen.type_float32)
    end

    def self.f64 : Type
      new(LibBinaryen.type_float64)
    end

    def self.funcref : Type
      new(LibBinaryen.type_funcref)
    end

    def self.externref : Type
      new(LibBinaryen.type_externref)
    end

    def self.anyref : Type
      new(LibBinaryen.type_anyref)
    end

    def self.unreachable : Type
      new(LibBinaryen.type_unreachable)
    end

    def self.auto : Type
      new(LibBinaryen.type_auto)
    end

    def self.[](*types : Type) : Type
      arr = types.to_a.map(&.to_unsafe)
      new(LibBinaryen.type_create(arr.to_unsafe, arr.size.to_u32))
    end

    def arity : UInt32
      LibBinaryen.type_arity(@raw)
    end

    def to_unsafe : LibBinaryen::Type
      @raw
    end

    def ==(other : Type) : Bool
      @raw == other.@raw
    end

    def hash(hasher)
      @raw.hash(hasher)
    end
  end
end

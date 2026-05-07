module Binaryen
  struct Expression
    def initialize(@raw : Pointer(LibBinaryen::Expression))
    end

    def to_unsafe : Pointer(LibBinaryen::Expression)
      @raw
    end

    def ==(other : Expression) : Bool
      @raw == other.@raw
    end
  end
end

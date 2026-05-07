module Binaryen
  struct Function
    def initialize(@raw : Pointer(LibBinaryen::Function))
    end

    def to_unsafe
      @raw
    end

    def ==(other : Function)
      @raw == other.@raw
    end
  end

  struct Export
    def initialize(@raw : Pointer(LibBinaryen::Export))
    end

    def to_unsafe
      @raw
    end

    def ==(other : Export)
      @raw == other.@raw
    end
  end

  struct Import
    getter kind : ExternalKind
    getter ext_module : String
    getter base : String
    getter internal : String

    def initialize(@kind, @ext_module, @base, @internal)
    end
  end

  struct Global
    def initialize(@raw : Pointer(LibBinaryen::Global))
    end

    def to_unsafe
      @raw
    end

    def ==(other : Global)
      @raw == other.@raw
    end
  end

  struct Memory
    def initialize(@name : String)
    end

    getter name : String
  end

  # Mirrors the integer values returned by BinaryenExternalFunction()/
  # BinaryenExternalTable()/etc.  These accessors are not yet wrapped in
  # the tier-1 lib so we hardcode the values from binaryen-c.h:
  #   BinaryenExternalFunction = 0
  #   BinaryenExternalTable    = 1
  #   BinaryenExternalMemory   = 2
  #   BinaryenExternalGlobal   = 3
  #   BinaryenExternalTag      = 4
  enum ExternalKind : UInt32
    Function = 0
    Table    = 1
    Memory   = 2
    Global   = 3
    Tag      = 4
  end
end

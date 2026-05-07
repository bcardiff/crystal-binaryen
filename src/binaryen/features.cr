module Binaryen
  @[Flags]
  enum Features : UInt32
    Atomics             = 1 << 0
    BulkMemory          = 1 << 1
    MutableGlobals      = 1 << 2
    NontrappingFPToInt  = 1 << 3
    SignExt             = 1 << 4
    SIMD128             = 1 << 5
    ExceptionHandling   = 1 << 6
    TailCall            = 1 << 7
    ReferenceTypes      = 1 << 8
    Multivalue          = 1 << 9
    GC                  = 1 << 10
    Memory64            = 1 << 11
    RelaxedSIMD         = 1 << 12
    ExtendedConst       = 1 << 13
    Strings             = 1 << 14
    MultiMemory         = 1 << 15
  end
end

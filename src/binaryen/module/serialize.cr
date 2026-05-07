require "c/stdlib"

class Binaryen::Module
  def validate? : Bool
    LibBinaryen.module_validate(self) != 0
  end

  def validate! : self
    LibBinaryen.set_colors_enabled(0)
    raise ValidationError.new("module failed validation") unless validate?
    self
  end

  def optimize : Nil
    LibBinaryen.module_optimize(self)
  end

  def run_passes(passes : Enumerable(String)) : Nil
    raw = passes.to_a
    cstrs = raw.map(&.to_unsafe)
    LibBinaryen.module_run_passes(self, cstrs.to_unsafe, cstrs.size.to_u32)
  end

  def to_wat : String
    ptr = LibBinaryen.module_allocate_and_write_text(self)
    String.new(ptr).tap { LibC.free(ptr.as(Pointer(Void))) }
  end

  def to_wat(io : IO) : Int64
    str = to_wat
    bytes = str.to_slice
    io.write(bytes)
    bytes.size.to_i64
  end

  def to_wasm : Bytes
    result = LibBinaryen.module_allocate_and_write(self, Pointer(LibC::Char).null)
    src = Slice(UInt8).new(result.binary.as(UInt8*), result.binary_bytes.to_i32)
    out = Bytes.new(src.size)
    out.copy_from(src)
    LibC.free(result.binary)
    # source_map is null because we passed null source_map_url
    out
  end

  def to_wasm(io : IO) : Int64
    bytes = to_wasm
    io.write(bytes)
    bytes.size.to_i64
  end
end

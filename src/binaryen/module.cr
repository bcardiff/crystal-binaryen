module Binaryen
  # A WebAssembly module under construction or being read.
  #
  # Not thread-safe; binaryen-c is not thread-safe, and this wrapper
  # holds no internal lock. Coordinate access externally.
  class Module
    include Disposable

    def self.new : Module
      new(LibBinaryen.module_create)
    end

    def self.open(& : Module ->)
      mod = new
      begin
        yield mod
      ensure
        mod.close
      end
    end

    def self.parse_text(wat : String) : Module
      ref = LibBinaryen.module_parse(wat)
      raise ParseError.new("invalid wat") if ref.null?
      new(ref)
    end

    def self.read(bytes : Bytes) : Module
      ref = LibBinaryen.module_read(bytes.to_unsafe.as(LibC::Char*), bytes.size.to_u64)
      raise ParseError.new("invalid wasm binary") if ref.null?
      new(ref)
    end

    private def initialize(@ref : Pointer(LibBinaryen::Module))
    end

    protected def do_close : Nil
      LibBinaryen.module_dispose(@ref)
    end

    def to_unsafe : Pointer(LibBinaryen::Module)
      raise DisposedError.new("module already disposed") if closed?
      @ref
    end
  end
end

require "./module/expressions"
require "./module/declarations"
require "./module/serialize"

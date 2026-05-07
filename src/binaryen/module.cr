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

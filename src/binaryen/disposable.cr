module Binaryen
  module Disposable
    @closed = false

    def closed? : Bool
      @closed
    end

    def close : Nil
      return if @closed
      @closed = true
      do_close
    end

    def dispose : Nil
      close
    end

    def finalize
      close
    end

    protected abstract def do_close : Nil
  end
end

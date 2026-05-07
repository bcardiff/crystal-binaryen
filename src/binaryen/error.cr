module Binaryen
  class Error < Exception
  end

  class ValidationError < Error
  end

  class ParseError < Error
  end

  class UnsupportedFeatureError < Error
  end

  class DisposedError < Error
  end
end

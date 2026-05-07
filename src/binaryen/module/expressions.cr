class Binaryen::Module
  def const(literal : Literal) : Expression
    Expression.new(LibBinaryen.const(self, literal.to_unsafe))
  end

  def local_get(index : UInt32, type : Type) : Expression
    Expression.new(LibBinaryen.local_get(self, index, type.to_unsafe))
  end

  def local_set(index : UInt32, value : Expression) : Expression
    Expression.new(LibBinaryen.local_set(self, index, value.to_unsafe))
  end

  def local_tee(index : UInt32, value : Expression, type : Type) : Expression
    Expression.new(LibBinaryen.local_tee(self, index, value.to_unsafe, type.to_unsafe))
  end

  def global_get(name : String, type : Type) : Expression
    Expression.new(LibBinaryen.global_get(self, name, type.to_unsafe))
  end

  def global_set(name : String, value : Expression) : Expression
    Expression.new(LibBinaryen.global_set(self, name, value.to_unsafe))
  end

  def binary(op : Op, lhs : Expression, rhs : Expression) : Expression
    Expression.new(LibBinaryen.binary(self, op.to_unsafe, lhs.to_unsafe, rhs.to_unsafe))
  end

  def unary(op : Op, value : Expression) : Expression
    Expression.new(LibBinaryen.unary(self, op.to_unsafe, value.to_unsafe))
  end

  # No `type` parameter — binaryen-c's BinaryenSelect infers the type from the branches.
  def select(cond : Expression, a : Expression, b : Expression) : Expression
    Expression.new(LibBinaryen.select(self, cond.to_unsafe, a.to_unsafe, b.to_unsafe))
  end
end

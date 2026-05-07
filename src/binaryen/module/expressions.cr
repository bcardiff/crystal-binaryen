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

  def block(name : String?, children : Array(Expression),
            type : Type = Type.auto) : Expression
    raw_children = children.map(&.to_unsafe)
    Expression.new(
      LibBinaryen.block(
        self,
        name,
        raw_children.to_unsafe,
        raw_children.size.to_u32,
        type.to_unsafe
      )
    )
  end

  def if(cond : Expression, then_ : Expression, else_ : Expression? = nil) : Expression
    Expression.new(
      LibBinaryen.if_(
        self,
        cond.to_unsafe,
        then_.to_unsafe,
        else_.try(&.to_unsafe) || Pointer(LibBinaryen::Expression).null
      )
    )
  end

  def loop(name : String, body : Expression) : Expression
    Expression.new(LibBinaryen.loop_(self, name, body.to_unsafe))
  end

  def br(name : String, cond : Expression? = nil, value : Expression? = nil) : Expression
    Expression.new(
      LibBinaryen.break_(
        self,
        name,
        cond.try(&.to_unsafe) || Pointer(LibBinaryen::Expression).null,
        value.try(&.to_unsafe) || Pointer(LibBinaryen::Expression).null
      )
    )
  end

  def br_table(names : Array(String), default : String,
               cond : Expression, value : Expression? = nil) : Expression
    raw_names = names.map(&.to_unsafe)
    Expression.new(
      LibBinaryen.switch_(
        self,
        raw_names.to_unsafe,
        raw_names.size.to_u32,
        default,
        cond.to_unsafe,
        value.try(&.to_unsafe) || Pointer(LibBinaryen::Expression).null
      )
    )
  end

  def call(target : String, args : Array(Expression), result_type : Type) : Expression
    raw_args = args.map(&.to_unsafe)
    Expression.new(
      LibBinaryen.call(
        self,
        target,
        raw_args.to_unsafe,
        raw_args.size.to_u32,
        result_type.to_unsafe
      )
    )
  end

  def return_(value : Expression? = nil) : Expression
    Expression.new(
      LibBinaryen.return_(
        self,
        value.try(&.to_unsafe) || Pointer(LibBinaryen::Expression).null
      )
    )
  end

  def nop : Expression
    Expression.new(LibBinaryen.nop(self))
  end

  def unreachable : Expression
    Expression.new(LibBinaryen.unreachable(self))
  end
end

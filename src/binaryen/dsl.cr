require "../binaryen"

module Binaryen
  def self.build(& : Builder ->) : Module
    mod = Module.new
    begin
      b = Builder.new(mod)
      yield b
      mod
    rescue ex
      mod.dispose
      raise ex
    end
  end

  class Builder
    def initialize(@mod : Module)
    end

    def module : Module
      @mod
    end

    def func(name : String, *,
             params : Tuple,
             results : Type,
             vars : Array(Type) = [] of Type,
             & : FnBuilder ->) : Function
      param_types = params.to_a.map { |t| t.as(Type) }
      params_t = make_tuple_type(param_types)
      fn_builder = FnBuilder.new(@mod, param_types)
      body = yield fn_builder
      @mod.add_function(name, params: params_t, results: results,
        vars: vars, body: body)
    end

    private def make_tuple_type(types : Array(Type)) : Type
      case types.size
      when 0
        Type.none
      when 1
        types.first
      when 2
        Type[types[0], types[1]]
      when 3
        Type[types[0], types[1], types[2]]
      when 4
        Type[types[0], types[1], types[2], types[3]]
      when 5
        Type[types[0], types[1], types[2], types[3], types[4]]
      else
        raise "too many params for DSL"
      end
    end

    def export_function(name : String, external : String = name) : Export
      @mod.add_function_export(name, external)
    end
  end

  class FnBuilder
    def initialize(@mod : Module, @param_types : Array(Type))
    end

    def local_get(index : Int) : Expression
      @mod.local_get(index.to_u32, @param_types[index])
    end

    def i32 : OpProxy
      OpProxy.new(@mod, :i32)
    end

    def i64 : OpProxy
      OpProxy.new(@mod, :i64)
    end

    def f32 : OpProxy
      OpProxy.new(@mod, :f32)
    end

    def f64 : OpProxy
      OpProxy.new(@mod, :f64)
    end
  end

  class OpProxy
    def initialize(@mod : Module, @ty : Symbol)
    end

    def add(lhs : Expression, rhs : Expression) : Expression
      op = case @ty
           when :i32 then Op::AddI32
           when :i64 then Op::AddI64
           when :f32 then Op::AddF32
           when :f64 then Op::AddF64
           else           raise "unsupported op type: #{@ty}"
           end
      @mod.binary(op, lhs, rhs)
    end

    def sub(lhs : Expression, rhs : Expression) : Expression
      op = case @ty
           when :i32 then Op::SubI32
           when :i64 then Op::SubI64
           when :f32 then Op::SubF32
           when :f64 then Op::SubF64
           else           raise "unsupported op type: #{@ty}"
           end
      @mod.binary(op, lhs, rhs)
    end

    def mul(lhs : Expression, rhs : Expression) : Expression
      op = case @ty
           when :i32 then Op::MulI32
           when :i64 then Op::MulI64
           when :f32 then Op::MulF32
           when :f64 then Op::MulF64
           else           raise "unsupported op type: #{@ty}"
           end
      @mod.binary(op, lhs, rhs)
    end
  end
end

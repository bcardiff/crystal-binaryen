module Binaryen
  # Tier-1 operator codes. Wraps the BinaryenOp values returned by
  # `BinaryenAdd*`, `BinaryenSub*`, etc.
  struct Op
    {% for name, fun_name in {
                               AddI32:  :add_int32,
                               SubI32:  :sub_int32,
                               MulI32:  :mul_int32,
                               DivSI32: :div_s_int32,
                               DivUI32: :div_u_int32,
                               EqI32:   :eq_int32,
                               NeI32:   :ne_int32,
                               LtSI32:  :lt_s_int32,
                               LtUI32:  :lt_u_int32,
                               GtSI32:  :gt_s_int32,
                               GtUI32:  :gt_u_int32,
                               LeSI32:  :le_s_int32,
                               GeSI32:  :ge_s_int32,
                               EqzI32:  :eq_z_int32,
                               AddI64:  :add_int64,
                               SubI64:  :sub_int64,
                               MulI64:  :mul_int64,
                               AddF32:  :add_float32,
                               SubF32:  :sub_float32,
                               MulF32:  :mul_float32,
                               DivF32:  :div_float32,
                               AddF64:  :add_float64,
                               SubF64:  :sub_float64,
                               MulF64:  :mul_float64,
                               DivF64:  :div_float64,
                               NegF32:  :neg_float32,
                               NegF64:  :neg_float64,
                               AbsF32:  :abs_float32,
                               AbsF64:  :abs_float64,
                             } %}
      {{name.id}} = new(LibBinaryen.{{fun_name.id}})
    {% end %}

    def initialize(@raw : LibBinaryen::Op)
    end

    def to_unsafe : LibBinaryen::Op
      @raw
    end

    def ==(other : Op) : Bool
      @raw == other.@raw
    end
  end
end

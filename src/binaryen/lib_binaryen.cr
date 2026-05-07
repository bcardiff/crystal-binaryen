# Hand-curated tier-1 LibBinaryen declarations.
#
# What "tier-1" means:
#   A minimal, correct lib block covering the ~80 C functions needed by the
#   first layer of the Crystal wrapper.  Every function has the exact return
#   type read from binaryen-c.h; no generated placeholder returns Void.
#
# Why hand-curated:
#   The crystal_lib generator (scripts/generate.sh / scripts/lib_binaryen.cr)
#   silently dropped return types for ~1290 of 1381 functions — every
#   BinaryenXxxRef-returning function became Void.  Until the generator's
#   output is reliable the authoritative source is this file.
#
# Source of truth:
#   /nix/store/rwaqjljq8myxpbnpgcf39j07f3l4n87m-binaryen-124/include/binaryen-c.h
#
# Adding new declarations:
#   1. Look up the exact C signature in binaryen-c.h.
#   2. Add a `fun snake_case_name = BinaryenCName(...)` line in the appropriate
#      section, mapping C types to Crystal (BinaryenModuleRef → Module*,
#      BinaryenExpressionRef → Expression*, bool → LibC::Int, etc.).
#   3. Run `crystal build --no-codegen src/binaryen/lib_binaryen.cr` to verify.

@[Link("binaryen")]
lib LibBinaryen
  # ── Opaque pointer types ───────────────────────────────────────────────────
  type Module     = Void
  type Expression = Void
  type Function   = Void
  type Export     = Void
  type Global     = Void

  # ── Numeric typedefs ───────────────────────────────────────────────────────
  # BinaryenType    = uintptr_t
  alias Type     = UInt64
  # BinaryenOp      = int32_t
  alias Op       = Int32
  # BinaryenIndex   = uint32_t
  alias Index    = UInt32
  # BinaryenFeatures = uint32_t
  alias Features = UInt32

  # ── BinaryenLiteral struct ─────────────────────────────────────────────────
  # C layout: uintptr_t type + anonymous union (int32/int64/float/double/v128/func)
  union LiteralValue
    i32  : Int32
    i64  : Int64
    f32  : Float32
    f64  : Float64
    v128 : StaticArray(UInt8, 16)
    func : Pointer(LibC::Char)
  end

  struct Literal
    type  : Type
    value : LiteralValue
  end

  # ── Type system ────────────────────────────────────────────────────────────
  fun type_none        = BinaryenTypeNone        : Type
  fun type_int32       = BinaryenTypeInt32       : Type
  fun type_int64       = BinaryenTypeInt64       : Type
  fun type_float32     = BinaryenTypeFloat32     : Type
  fun type_float64     = BinaryenTypeFloat64     : Type
  fun type_funcref     = BinaryenTypeFuncref     : Type
  fun type_externref   = BinaryenTypeExternref   : Type
  fun type_anyref      = BinaryenTypeAnyref      : Type
  fun type_unreachable = BinaryenTypeUnreachable : Type
  fun type_auto        = BinaryenTypeAuto        : Type

  fun type_create = BinaryenTypeCreate(value_types : Pointer(Type), num_types : Index) : Type
  fun type_arity  = BinaryenTypeArity(t : Type) : Index

  # ── Literal constructors ───────────────────────────────────────────────────
  fun literal_int32  = BinaryenLiteralInt32(x : Int32)   : Literal
  fun literal_int64  = BinaryenLiteralInt64(x : Int64)   : Literal
  fun literal_float32 = BinaryenLiteralFloat32(x : Float32) : Literal
  fun literal_float64 = BinaryenLiteralFloat64(x : Float64) : Literal

  # ── Op accessors ───────────────────────────────────────────────────────────
  fun add_int32    = BinaryenAddInt32    : Op
  fun sub_int32    = BinaryenSubInt32    : Op
  fun mul_int32    = BinaryenMulInt32    : Op
  fun div_s_int32  = BinaryenDivSInt32   : Op
  fun div_u_int32  = BinaryenDivUInt32   : Op
  fun eq_int32     = BinaryenEqInt32     : Op
  fun ne_int32     = BinaryenNeInt32     : Op
  fun lt_s_int32   = BinaryenLtSInt32    : Op
  fun lt_u_int32   = BinaryenLtUInt32    : Op
  fun gt_s_int32   = BinaryenGtSInt32    : Op
  fun gt_u_int32   = BinaryenGtUInt32    : Op
  fun le_s_int32   = BinaryenLeSInt32    : Op
  fun ge_s_int32   = BinaryenGeSInt32    : Op
  fun eq_z_int32   = BinaryenEqZInt32    : Op
  fun add_int64    = BinaryenAddInt64    : Op
  fun sub_int64    = BinaryenSubInt64    : Op
  fun mul_int64    = BinaryenMulInt64    : Op
  fun add_float32  = BinaryenAddFloat32  : Op
  fun sub_float32  = BinaryenSubFloat32  : Op
  fun mul_float32  = BinaryenMulFloat32  : Op
  fun div_float32  = BinaryenDivFloat32  : Op
  fun add_float64  = BinaryenAddFloat64  : Op
  fun sub_float64  = BinaryenSubFloat64  : Op
  fun mul_float64  = BinaryenMulFloat64  : Op
  fun div_float64  = BinaryenDivFloat64  : Op
  fun neg_float32  = BinaryenNegFloat32  : Op
  fun neg_float64  = BinaryenNegFloat64  : Op
  fun abs_float32  = BinaryenAbsFloat32  : Op
  fun abs_float64  = BinaryenAbsFloat64  : Op

  # ── Feature flag accessors ─────────────────────────────────────────────────
  fun feature_mvp                  = BinaryenFeatureMVP                  : Features
  fun feature_atomics              = BinaryenFeatureAtomics              : Features
  fun feature_bulk_memory          = BinaryenFeatureBulkMemory           : Features
  fun feature_mutable_globals      = BinaryenFeatureMutableGlobals       : Features
  fun feature_nontrapping_fp_to_int = BinaryenFeatureNontrappingFPToInt  : Features
  fun feature_sign_ext             = BinaryenFeatureSignExt              : Features
  fun feature_simd128              = BinaryenFeatureSIMD128              : Features
  fun feature_exception_handling   = BinaryenFeatureExceptionHandling    : Features
  fun feature_tail_call            = BinaryenFeatureTailCall             : Features
  fun feature_reference_types      = BinaryenFeatureReferenceTypes       : Features
  fun feature_multivalue           = BinaryenFeatureMultivalue           : Features
  fun feature_gc                   = BinaryenFeatureGC                   : Features
  fun feature_memory64             = BinaryenFeatureMemory64             : Features
  fun feature_relaxed_simd         = BinaryenFeatureRelaxedSIMD          : Features
  fun feature_extended_const       = BinaryenFeatureExtendedConst        : Features
  fun feature_strings              = BinaryenFeatureStrings              : Features
  fun feature_multi_memory         = BinaryenFeatureMultiMemory          : Features
  fun feature_all                  = BinaryenFeatureAll                  : Features

  # ── Module lifecycle ───────────────────────────────────────────────────────
  fun module_create  = BinaryenModuleCreate               : Module*
  fun module_dispose = BinaryenModuleDispose(module : Module*)
  fun module_parse   = BinaryenModuleParse(text : LibC::Char*) : Module*
  fun module_read    = BinaryenModuleRead(input : LibC::Char*, input_size : LibC::SizeT) : Module*

  # ── Module operations ──────────────────────────────────────────────────────
  fun module_validate     = BinaryenModuleValidate(module : Module*) : LibC::Int
  fun module_optimize     = BinaryenModuleOptimize(module : Module*)
  fun module_run_passes   = BinaryenModuleRunPasses(module : Module*, passes : Pointer(LibC::Char*), num_passes : Index)
  fun module_allocate_and_write_text = BinaryenModuleAllocateAndWriteText(module : Module*) : LibC::Char*
  fun module_get_features = BinaryenModuleGetFeatures(module : Module*) : Features
  fun module_set_features = BinaryenModuleSetFeatures(module : Module*, features : Features)

  # BinaryenModuleAllocateAndWriteResult layout (from header):
  #   void*   binary
  #   size_t  binaryBytes
  #   char*   sourceMap
  struct ModuleAllocateAndWriteResult
    binary       : Pointer(Void)
    binary_bytes : LibC::SizeT
    source_map   : Pointer(LibC::Char)
  end

  fun module_allocate_and_write = BinaryenModuleAllocateAndWrite(module : Module*, source_map_url : LibC::Char*) : ModuleAllocateAndWriteResult

  # ── Memory ─────────────────────────────────────────────────────────────────
  # void BinaryenSetMemory(module, initial, maximum, exportName,
  #   segmentNames, segmentDatas, segmentPassives, segmentOffsets,
  #   segmentSizes, numSegments, shared, memory64, name)
  fun set_memory = BinaryenSetMemory(
    module          : Module*,
    initial         : Index,
    maximum         : Index,
    export_name     : LibC::Char*,
    segment_names   : Pointer(LibC::Char*),
    segment_datas   : Pointer(LibC::Char*),
    segment_passives : Pointer(LibC::Int),
    segment_offsets : Pointer(Expression*),
    segment_sizes   : Pointer(Index),
    num_segments    : Index,
    shared          : LibC::Int,
    memory64        : LibC::Int,
    name            : LibC::Char*
  )

  # ── Expressions ────────────────────────────────────────────────────────────
  fun const      = BinaryenConst(module : Module*, value : Literal)                             : Expression*
  fun local_get  = BinaryenLocalGet(module : Module*, index : Index, type : Type)               : Expression*
  fun local_set  = BinaryenLocalSet(module : Module*, index : Index, value : Expression*)       : Expression*
  fun local_tee  = BinaryenLocalTee(module : Module*, index : Index, value : Expression*, type : Type) : Expression*
  fun global_get = BinaryenGlobalGet(module : Module*, name : LibC::Char*, type : Type)         : Expression*
  fun global_set = BinaryenGlobalSet(module : Module*, name : LibC::Char*, value : Expression*) : Expression*
  fun binary     = BinaryenBinary(module : Module*, op : Op, left : Expression*, right : Expression*) : Expression*
  fun unary      = BinaryenUnary(module : Module*, op : Op, value : Expression*)                : Expression*
  # BinaryenSelect(module, condition, ifTrue, ifFalse) — no type param in header
  fun select     = BinaryenSelect(module : Module*, condition : Expression*, if_true : Expression*, if_false : Expression*) : Expression*
  fun block      = BinaryenBlock(module : Module*, name : LibC::Char*, children : Pointer(Expression*), num_children : Index, type : Type) : Expression*
  fun if_        = BinaryenIf(module : Module*, condition : Expression*, if_true : Expression*, if_false : Expression*) : Expression*
  fun loop_      = BinaryenLoop(module : Module*, in_ : LibC::Char*, body : Expression*)        : Expression*
  fun break_     = BinaryenBreak(module : Module*, name : LibC::Char*, condition : Expression*, value : Expression*) : Expression*
  fun switch_    = BinaryenSwitch(module : Module*, names : Pointer(LibC::Char*), num_names : Index, default_name : LibC::Char*, condition : Expression*, value : Expression*) : Expression*
  fun call       = BinaryenCall(module : Module*, target : LibC::Char*, operands : Pointer(Expression*), num_operands : Index, return_type : Type) : Expression*
  fun return_    = BinaryenReturn(module : Module*, value : Expression*)                        : Expression*
  fun nop        = BinaryenNop(module : Module*)                                                : Expression*
  fun unreachable = BinaryenUnreachable(module : Module*)                                       : Expression*

  # ── Module declarations ────────────────────────────────────────────────────
  fun add_function = BinaryenAddFunction(
    module        : Module*,
    name          : LibC::Char*,
    params        : Type,
    results       : Type,
    var_types     : Pointer(Type),
    num_var_types : Index,
    body          : Expression*
  ) : Function*

  fun add_function_export = BinaryenAddFunctionExport(
    module        : Module*,
    internal_name : LibC::Char*,
    external_name : LibC::Char*
  ) : Export*

  fun add_function_import = BinaryenAddFunctionImport(
    module               : Module*,
    internal_name        : LibC::Char*,
    external_module_name : LibC::Char*,
    external_base_name   : LibC::Char*,
    params               : Type,
    results              : Type
  )

  fun add_global = BinaryenAddGlobal(
    module   : Module*,
    name     : LibC::Char*,
    type     : Type,
    mutable_ : LibC::Int,
    init     : Expression*
  ) : Global*

  # ── Misc ───────────────────────────────────────────────────────────────────
  # bool in C ABI is typically an int-sized value; header says bool enabled
  fun set_colors_enabled = BinaryenSetColorsEnabled(enabled : LibC::Int)
end

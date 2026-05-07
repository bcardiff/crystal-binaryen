class Binaryen::Module
  def add_function(name : String, params : Type, results : Type,
                   vars : Array(Type), body : Expression) : Function
    raw_vars = vars.map(&.to_unsafe)
    Function.new(
      LibBinaryen.add_function(
        self, name,
        params.to_unsafe, results.to_unsafe,
        raw_vars.to_unsafe, raw_vars.size.to_u32,
        body.to_unsafe
      )
    )
  end

  def add_function_export(internal : String, external : String) : Export
    Export.new(LibBinaryen.add_function_export(self, internal, external))
  end

  # Wrapper-side: returns a Crystal Import record (binaryen-c's
  # AddFunctionImport is void; we synthesize the record from the inputs
  # for symmetry with the rest of the API).
  def add_function_import(internal : String, ext_module : String, ext_base : String,
                          params : Type, results : Type) : Import
    LibBinaryen.add_function_import(
      self, internal, ext_module, ext_base,
      params.to_unsafe, results.to_unsafe
    )
    Import.new(ExternalKind::Function, ext_module, ext_base, internal)
  end

  def add_global(name : String, type : Type, mutable : Bool, init : Expression) : Global
    Global.new(
      LibBinaryen.add_global(
        self, name, type.to_unsafe,
        mutable ? 1 : 0,
        init.to_unsafe
      )
    )
  end

  def add_memory(initial : UInt32, maximum : UInt32?, export_name : String? = nil,
                 shared : Bool = false) : Memory
    empty_names = [] of Pointer(LibC::Char)
    empty_datas = [] of Pointer(LibC::Char)
    empty_passives = [] of Int32
    empty_offsets = [] of Pointer(LibBinaryen::Expression)
    empty_sizes = [] of LibBinaryen::Index

    LibBinaryen.set_memory(
      self,
      initial,
      maximum || initial,                                   # match initial when no max
      export_name,
      empty_names.to_unsafe,                                # segment_names
      empty_datas.to_unsafe,                                # segment_datas
      empty_passives.to_unsafe,                             # segment_passives
      empty_offsets.to_unsafe,                              # segment_offsets
      empty_sizes.to_unsafe,                                # segment_sizes
      0_u32,                                                # num_segments
      shared ? 1 : 0,
      0,                                                    # memory64 = false (tier-1)
      "0"                                                   # internal name
    )
    Memory.new("0")
  end

  def set_features(features : Features) : Nil
    LibBinaryen.module_set_features(self, features.to_u32)
  end

  def features : Features
    Features.new(LibBinaryen.module_get_features(self))
  end
end

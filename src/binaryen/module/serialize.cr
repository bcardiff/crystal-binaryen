class Binaryen::Module
  def validate? : Bool
    LibBinaryen.module_validate(self) != 0
  end

  def validate! : self
    LibBinaryen.set_colors_enabled(0)
    raise ValidationError.new("module failed validation") unless validate?
    self
  end

  def optimize : Nil
    LibBinaryen.module_optimize(self)
  end

  def run_passes(passes : Enumerable(String)) : Nil
    raw = passes.to_a
    cstrs = raw.map(&.to_unsafe)
    LibBinaryen.module_run_passes(self, cstrs.to_unsafe, cstrs.size.to_u32)
  end
end

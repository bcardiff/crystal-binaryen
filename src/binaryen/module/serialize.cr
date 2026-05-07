class Binaryen::Module
  def validate? : Bool
    LibBinaryen.module_validate(self) != 0
  end

  def validate! : self
    LibBinaryen.set_colors_enabled(0)
    raise ValidationError.new("module failed validation") unless validate?
    self
  end
end

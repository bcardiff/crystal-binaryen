# scripts/lib_binaryen.cr — input to crystal_lib.
# generate.sh resolves BINARYEN_INCLUDE and templates the @[Include] path
# at run time before passing this file to crystal_lib.
@[Include(
  "__BINARYEN_HEADER__",
  prefix: %w(Binaryen binaryen))]
@[Link("binaryen")]
lib LibBinaryen
end

{ pkgs, lib, config, inputs, ... }:

{
  packages = [
    pkgs.binaryen
  ];

  languages.crystal.enable = true;
}

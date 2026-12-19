{ ... }:
{
  projectRootFile = "flake.nix";
  programs = {
    nixfmt.enable = true;
    ormolu.enable = true;
    cabal-gild.enable = true;
    just.enable = true;
  };
}

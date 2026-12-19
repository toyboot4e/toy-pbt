{
  description = "toy-pbt";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tynix = {
      url = "github:ubugeeei-prod/tynix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    {
      self,
      nixpkgs,
      treefmt-nix,
      tynix,
    }:
    let
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed (
          system:
          let
            pkgs = nixpkgs.legacyPackages.${system};
          in
          f {
            inherit pkgs system;
            treefmt = (treefmt-nix.lib.evalModule pkgs ./treefmt.nix).config.build;
          }
        );
    in
    {
      packages = forAllSystems (
        { pkgs, ... }: {
          default = pkgs.haskellPackages.callCabal2nix "toy-pbt" self { };
        }
      );
      devShells = forAllSystems (
        {
          pkgs,
          system,
          treefmt,
        }:
        {
          default = pkgs.mkShell {
            packages = with pkgs.haskellPackages; [
              ghc
              cabal-install
              haskell-language-server
              treefmt.wrapper
              pkgs.hk
              tynix.packages.${system}.default
            ];
            shellHook = ''
              ln -sfn ${tynix}/registry .tynix-registry
            '';
          };
        }
      );
      formatter = forAllSystems ({ treefmt, ... }: treefmt.wrapper);
      checks = forAllSystems (
        { treefmt, ... }: {
          formatting = treefmt.check self;
        }
      );
    };
}

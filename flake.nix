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
            treefmt = (treefmt-nix.lib.evalModule pkgs ./treefmt.nix).config.build;
            tynixPkg = tynix.packages.${system}.default;
          in
          f {
            inherit
              pkgs
              system
              treefmt
              tynixPkg
              ;
            tynixCheck = pkgs.writeShellApplication {
              name = "tynix-check";
              runtimeInputs = [
                tynixPkg
                treefmt.wrapper
                pkgs.diffutils
              ];
              text = ''
                ln -sfn ${tynix}/registry .tynix-registry
                tynix check-project . >/dev/null
                tynix compile flake.tynix | treefmt --no-cache --stdin flake.nix | diff -u flake.nix -
              '';
            };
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
          treefmt,
          tynixPkg,
          tynixCheck,
          ...
        }:
        {
          default = pkgs.mkShell {
            packages = with pkgs.haskellPackages; [
              ghc
              cabal-install
              haskell-language-server
              treefmt.wrapper
              pkgs.hk
              tynixPkg
              tynixCheck
            ];
            shellHook = ''
              ln -sfn ${tynix}/registry .tynix-registry
            '';
          };
        }
      );
      formatter = forAllSystems ({ treefmt, ... }: treefmt.wrapper);
      checks = forAllSystems (
        {
          pkgs,
          treefmt,
          tynixCheck,
          ...
        }:
        {
          formatting = treefmt.check self;
          tynix = pkgs.runCommand "tynix-check" { } ''
            cp -r ${self} src
            chmod -R u+w src
            cd src
            ${pkgs.lib.getExe tynixCheck}
            touch $out
          '';
        }
      );
    };
}

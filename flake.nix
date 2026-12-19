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
            doctestCabal = pkgs.writeShellApplication {
              name = "doctest-cabal";
              runtimeInputs = [
                pkgs.haskellPackages.doctest
                pkgs.gnused
              ];
              text = ''
                args=()
                for a in "$@"; do
                  if [[ $a == @* ]]; then
                    mapfile -t rsp < <(sed 's/\\\(.\)/\1/g' "''${a#@}")
                    args+=("''${rsp[@]}")
                  else
                    args+=("$a")
                  fi
                done
                exec doctest "''${args[@]}"
              '';
            };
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
          doctestCabal,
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
              pkgs.just
              pkgs.watchexec
              pkgs.gh-actions-lock
              pkgs.zizmor
              tynixPkg
              tynixCheck
              doctestCabal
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

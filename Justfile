alias b := build
alias t := test
alias i := repl
alias d := doc
alias r := run
alias f := fmt
alias c := check

[private]
default:
    @just --list

build:
    cabal build all

test *args:
    cabal test --test-show-details=direct {{ args }}

repl target="toy-pbt":
    cabal repl {{ target }}

run *args:
    cabal run {{ args }}

doc *args:
    cabal haddock --haddock-hyperlink-source --haddock-quickjump {{ args }}

doctest:
    cabal repl --with-compiler=doctest-cabal toy-pbt

watch-doc:
    watchexec -e hs,cabal -r -- just doc

flake:
    tynix compile flake.tynix -o flake.nix
    treefmt flake.nix

fmt:
    hk fix --all

check:
    hk check --all

nix-check:
    nix flake check

clean:
    cabal clean

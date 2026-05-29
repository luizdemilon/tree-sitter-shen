{
  description = "Tree-sitter grammar for the Shen programming language";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The official Shen sources, pinned, as the hermetic input for the corpus
    # regression check (so `nix flake check` needs no network clone).
    shen-sources = {
      url = "github:Shen-Language/shen-sources";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, shen-sources }:
    let
      version = "0.1.0";

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      # Apply `f system pkgs` for every supported system.
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems
          (system: f system nixpkgs.legacyPackages.${system});
    in
    {
      # The compiled grammar, as a derivation consumable by Neovim
      # (nvim-treesitter), Emacs, Helix, etc.
      #   nix build .#tree-sitter-shen
      packages = forAllSystems (system: pkgs: rec {
        default = tree-sitter-shen;
        tree-sitter-shen = pkgs.tree-sitter.buildGrammar {
          language = "shen";
          inherit version;
          src = self;
          # The tree-sitter project lives in ./grammar.
          location = "grammar";
          # Regenerate src/parser.c from grammar.js at build time so the build
          # is driven by the single source of truth rather than the committed C.
          generate = true;
          meta = {
            description = "Tree-sitter grammar for the Shen programming language";
            homepage = "https://github.com/luizdemilon/tree-sitter-shen";
            license = pkgs.lib.licenses.mit;
            platforms = pkgs.lib.platforms.all;
          };
        };

        # The exact, pinned shen-sources corpus the regression validates against
        # (revision in flake.lock). `nix build .#shen-corpus` materializes it, so
        # the corpus is a codified flake artifact rather than an ad-hoc clone of a
        # moving master.
        shen-corpus = pkgs.runCommand "shen-sources-corpus" { } ''
          cp -r ${shen-sources} "$out"
        '';
      });

      # Reproducible development environment:
      #   nix develop      # then: tree-sitter generate && tree-sitter test
      devShells = forAllSystems (system: pkgs: {
        default = pkgs.mkShell {
          name = "tree-sitter-shen";
          # mkShell provides the stdenv C compiler (cc), which tree-sitter needs
          # to compile the parser. nodejs + the tree-sitter CLI cover generate/
          # test/parse without an `npm install`.
          packages = [
            pkgs.nodejs
            pkgs.tree-sitter
            pkgs.git
          ];
          # Print a short banner for `nix develop`, but stay quiet under direnv
          # (which re-enters the shell on every cd).
          shellHook = ''
            if [ -z "''${DIRENV_DIR:-}" ]; then
              echo "tree-sitter-shen dev shell — tree-sitter $(tree-sitter --version 2>/dev/null | awk '{print $2}'), node $(node --version)"
              echo "  make help                 conventional tasks (build/test/check/regress/...)"
              echo "  cd grammar && tree-sitter test | generate | parse <f>   raw workflow"
            fi
          '';
        };
      });

      # `nix flake check` builds the grammar and runs every test layer
      # declaratively and hermetically — the end-to-end run:
      #   - corpus-tests : tree-sitter `npm test` (structure)
      #   - regression   : parse the pinned shen-sources corpus (robustness)
      #   - queries      : editor-facing queries compile + match (grammar + queries)
      checks = forAllSystems (system: pkgs: {
        grammar = self.packages.${system}.tree-sitter-shen;

        corpus-tests = pkgs.runCommand "tree-sitter-shen-corpus-tests"
          {
            nativeBuildInputs = [ pkgs.tree-sitter pkgs.nodejs pkgs.stdenv.cc ];
          }
          ''
            cp -r ${self} work && chmod -R u+w work && cd work/grammar
            export HOME="$TMPDIR"
            tree-sitter generate
            tree-sitter test
            touch "$out"
          '';

        regression = pkgs.runCommand "tree-sitter-shen-regression"
          {
            nativeBuildInputs = [ pkgs.tree-sitter pkgs.nodejs pkgs.stdenv.cc ];
          }
          ''
            cp -r ${self} work && chmod -R u+w work && cd work/grammar
            export HOME="$TMPDIR"
            tree-sitter generate
            # Reuse grammar/scripts/regress.sh against the pinned input (no clone).
            SHEN_SOURCES=${shen-sources} TS=tree-sitter sh scripts/regress.sh
            touch "$out"
          '';

        # End-to-end: the editor-facing queries must compile against the grammar
        # and match real Shen. This ties grammar + queries together (what an editor
        # actually loads), beyond parsing alone.
        queries = pkgs.runCommand "tree-sitter-shen-queries"
          {
            nativeBuildInputs = [ pkgs.tree-sitter pkgs.nodejs pkgs.stdenv.cc ];
          }
          ''
            cp -r ${self} work && chmod -R u+w work && cd work/grammar
            export HOME="$TMPDIR"
            tree-sitter generate
            for q in queries/*.scm; do
              echo "checking $q"
              tree-sitter query "$q" examples/sample.shen > /dev/null
            done
            touch "$out"
          '';
      });

      # `nix run .#scaffold-bindings` — regenerate the gitignored language bindings
      # and registry build files with a pinned tree-sitter CLI (reproducible). Runs
      # against the current working tree.
      apps = forAllSystems (system: pkgs: {
        scaffold-bindings = {
          type = "app";
          program = toString (pkgs.writeShellScript "scaffold-bindings" ''
            export PATH="${pkgs.lib.makeBinPath [ pkgs.tree-sitter pkgs.nodejs ]}:$PATH"
            exec sh "$PWD/grammar/scripts/scaffold-bindings.sh"
          '');
        };
      });

      formatter = forAllSystems (system: pkgs: pkgs.nixpkgs-fmt);
    };
}

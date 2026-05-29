# tree-sitter-shen — conventional entry points. Everything delegates to Nix, so
# the flake (flake.nix) stays the single source of truth. The tree-sitter project
# itself lives in ./grammar.
#
# Run `make` or `make help` for the list of targets.

SYSTEM := $(shell nix eval --raw --impure --expr builtins.currentSystem 2>/dev/null)

.DEFAULT_GOAL := help

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN{FS=":.*## "}{printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

.PHONY: all
all: check ## Build the grammar and run every check

.PHONY: build
build: ## Build the grammar (nix build -> ./result)
	nix build .#tree-sitter-shen

.PHONY: develop
develop: ## Enter the dev shell (tree-sitter, node, cc)
	nix develop

.PHONY: generate
generate: ## Regenerate grammar/src/parser.c from grammar.js
	nix develop --command sh -c 'cd grammar && tree-sitter generate'

.PHONY: test
test: ## Run the tree-sitter corpus tests (nix)
	nix build --no-link --print-build-logs '.#checks.$(SYSTEM).corpus-tests'

.PHONY: regress
regress: ## Parse the full pinned shen-sources corpus (nix)
	nix build --no-link --print-build-logs '.#checks.$(SYSTEM).regression'

.PHONY: check
check: ## End-to-end: build + corpus tests + regression + queries (nix flake check)
	@echo '==> nix flake check builds the checks for THIS platform only; the'
	@echo '    "incompatible systems" warning (other OS/arch) is expected, and CI'
	@echo '    runs the Linux checks. No "error:" below means everything passed.'
	@echo
	nix flake check --print-build-logs

.PHONY: doctor
doctor: ## Check the local toolchain (node, cc, git, tree-sitter, nix)
	cd grammar && sh scripts/check-requirements.sh

.PHONY: scaffold-bindings
scaffold-bindings: ## Regenerate the gitignored language bindings (nix)
	nix run .#scaffold-bindings

.PHONY: fmt
fmt: ## Format the Nix files
	nix fmt

.PHONY: install
install: ## Install the grammar into your Nix profile
	nix profile install .#tree-sitter-shen

.PHONY: clean
clean: ## Remove this project's build outputs (result/, node_modules, bindings)
	rm -rf result result-*
	rm -rf grammar/node_modules grammar/bindings \
		grammar/Cargo.toml grammar/go.mod grammar/Package.swift \
		grammar/pyproject.toml grammar/setup.py grammar/CMakeLists.txt \
		grammar/binding.gyp grammar/Makefile

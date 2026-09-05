NVIM ?= nvim
PARSER_DIR ?= $(if $(HMTS_TEST_PARSER_DIR),$(HMTS_TEST_PARSER_DIR),$(CURDIR)/tests/.deps/parser)

# make test-parsers && make test
# make test NVIM=/path/to/nvim PARSER_DIR=/path/to/site/parser
# HMTS_TEST_FILTER='capture array' make test
.PHONY: test test-parsers test-parsers-all lint
test:
	HMTS_TEST_PARSER_DIR="$(PARSER_DIR)" "$(NVIM)" --clean --headless -u NONE -c "lua local ok, err = pcall(dofile, 'tests/run.lua'); if not ok then print(err); vim.cmd('cquit 1') end" -c "qa!"

# Requires curl, tar, and a C compiler; always installs into tests/.deps/parser.
test-parsers:
	CC="$(CC)" sh tests/install-parsers.sh

test-parsers-all:
	CC="$(CC)" sh tests/install-parsers.sh all

lint:
	stylua --check plugin lua tests/*.lua
	shellcheck tests/install-parsers.sh
	prettier --check README.md docs/*.md .markdownlint.json
	markdownlint-cli2 README.md docs/*.md

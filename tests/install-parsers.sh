#!/bin/sh
set -eu

# Generated sources are pinned to ABI 13/14 for Neovim 0.9 and newer.
# This task only writes tests/.deps, never PARSER_DIR or the installed site.
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
deps="$root/tests/.deps"
mkdir -p "$deps/parser"
build=$(mktemp -d "$deps/.build.XXXXXX")
trap 'rm -rf "$build"' EXIT HUP INT TERM

install_parser() {
	language=$1
	repository=$2
	revision=$3
	source="$build/$language"
	mkdir -p "$source"
	curl --fail --location --silent --show-error --retry 3 \
		"https://codeload.github.com/$repository/tar.gz/$revision" -o "$build/$language.tar.gz"
	tar -xzf "$build/$language.tar.gz" --strip-components=1 -C "$source"
	"${CC:-cc}" -O2 -fPIC -shared -I"$source/src" \
		"$source/src/parser.c" "$source/src/scanner.c" -o "$build/$language.so"
	mv "$build/$language.so" "$deps/parser/$language.so"
}

install_parser nix cstrahan/tree-sitter-nix 763168fa916a333a459434f1424b5d30645f015d
install_parser lua tree-sitter-grammars/tree-sitter-lua 99fc677e6971c425e8d407f59c77ab897e585c92
install_parser bash tree-sitter/tree-sitter-bash d1a1a3fe7189fdab5bd29a54d1df4a5873db5cb1
install_parser css tree-sitter/tree-sitter-css 98c7b3dceb24f1ee17f1322f3947e55638251c37

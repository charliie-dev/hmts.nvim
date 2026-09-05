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
	src="$source/${4:-src}"
	set -- "$src/parser.c"
	if [ -f "$src/scanner.c" ]; then
		set -- "$@" "$src/scanner.c"
	fi
	"${CC:-cc}" -O2 -fPIC -shared -I"$src" "$@" -o "$build/$language.so"
	mv "$build/$language.so" "$deps/parser/$language.so"
}

install_parser nix cstrahan/tree-sitter-nix 763168fa916a333a459434f1424b5d30645f015d
install_parser lua tree-sitter-grammars/tree-sitter-lua 99fc677e6971c425e8d407f59c77ab897e585c92
install_parser bash tree-sitter/tree-sitter-bash d1a1a3fe7189fdab5bd29a54d1df4a5873db5cb1
install_parser css tree-sitter/tree-sitter-css 98c7b3dceb24f1ee17f1322f3947e55638251c37

if [ "${1:-}" = all ]; then
	install_parser fish ram02z/tree-sitter-fish b7f1d682941e0c62dfcd6bf9ef481638351bab16
	install_parser nginx opa-oz/tree-sitter-nginx 281d184b8240b2b22670b8907b57b6d6842db6f3
	install_parser xml tree-sitter-grammars/tree-sitter-xml 5000ae8f22d11fbe93939b05c1e37cf21117162d xml/src
	install_parser javascript tree-sitter/tree-sitter-javascript 108b2d4d17a04356a340aea809e4dd5b801eb40d
	install_parser ssh_config tree-sitter-grammars/tree-sitter-ssh-config 0dd3c7e9f301758f6c69a6efde43d3048deb4d8a
fi

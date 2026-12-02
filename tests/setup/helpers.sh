#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
TMP_DIR=$(mktemp -d)

cleanup() {
	rm -rf "$TMP_DIR"
}

trap cleanup EXIT

create_fixture() {
	local name="$1"
	local fake_home="$TMP_DIR/$name/home"
	local fake_dotfiles="${2:-$fake_home/.dotfiles}"

	mkdir -p "$fake_dotfiles/link" "$fake_dotfiles/config"
	cp "$ROOT_DIR/setup" "$fake_dotfiles/setup"
	cp -R "$ROOT_DIR/lib" "$fake_dotfiles/lib"
	chmod +x "$fake_dotfiles/setup"

	printf 'command_timeout = 500\n' > "$fake_dotfiles/config/starship.toml"
	mkdir -p "$fake_dotfiles/config/nvim"
	printf 'set number\n' > "$fake_dotfiles/config/nvim/init.vim"
	printf 'set-option -g mouse on\n' > "$fake_dotfiles/link/.testrc"
	mkdir -p "$fake_dotfiles/link/.testdir"
	printf 'nested content\n' > "$fake_dotfiles/link/.testdir/nested.txt"

	printf '%s\n' "$fake_home"
}

strip_ansi() {
	perl -pe 's/\e\[[0-9;]*m//g'
}

assert_file_contains() {
	local file="$1"
	local expected="$2"

	if ! grep -F -- "$expected" "$file" >/dev/null; then
		printf 'FAIL %s: expected %s in %s\n' "${FUNCNAME[1]}" "$expected" "$file" >&2
		sed -n '1,80p' "$file" >&2
		return 1
	fi
}

assert_file_not_contains() {
	local file="$1"
	local unexpected="$2"

	if grep -F -- "$unexpected" "$file" >/dev/null; then
		printf 'FAIL %s: unexpected %s in %s\n' "${FUNCNAME[1]}" "$unexpected" "$file" >&2
		return 1
	fi
}

assert_line_contains_both() {
	local file="$1"
	local first="$2"
	local second="$3"

	awk -v first="$first" -v second="$second" 'index($0, first) && index($0, second) { found = 1 } END { exit(found ? 0 : 1) }' "$file"
}

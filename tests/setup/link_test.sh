#!/usr/bin/env bash

assert_normal_run_links_files_and_directories() {
	local fake_home
	local fake_dotfiles

	fake_home=$(create_fixture normal)
	fake_dotfiles="$fake_home/.dotfiles"

	HOME="$fake_home" bash "$fake_dotfiles/setup" --config >/dev/null

	test -L "$fake_home/.config/starship.toml"
	test "$(readlink "$fake_home/.config/starship.toml")" = "$fake_dotfiles/config/starship.toml"
	test -L "$fake_home/.config/nvim"
	test "$(readlink "$fake_home/.config/nvim")" = "$fake_dotfiles/config/nvim"
	test -f "$fake_home/.config/nvim/init.vim"
	test -L "$fake_home/.testrc"
	test "$(readlink "$fake_home/.testrc")" = "$fake_dotfiles/link/.testrc"
	test -L "$fake_home/.testdir"
	test "$(readlink "$fake_home/.testdir")" = "$fake_dotfiles/link/.testdir"
	test -f "$fake_home/.testdir/nested.txt"
}

assert_dry_run_reports_without_creating_links() {
	local fake_home
	local fake_dotfiles
	local output_file
	local stripped_output

	fake_home=$(create_fixture dry-run)
	fake_dotfiles="$fake_home/.dotfiles"
	output_file="$TMP_DIR/dry-run-output.txt"
	stripped_output="$TMP_DIR/dry-run-output-stripped.txt"

	HOME="$fake_home" bash "$fake_dotfiles/setup" --config --dry-run > "$output_file"
	strip_ansi < "$output_file" > "$stripped_output"

	assert_file_contains "$stripped_output" "Would symlink 2 item(s) from $fake_dotfiles/config to $fake_home/.config"
	assert_file_contains "$stripped_output" "Would symlink 2 item(s) from $fake_dotfiles/link to $fake_home"
	assert_file_contains "$stripped_output" "$fake_home/.hushlogin"
	assert_file_contains "$stripped_output" "$fake_home/.ssh/config"
	assert_file_contains "$stripped_output" "fc-cache"
	assert_file_not_contains "$stripped_output" "fc-cache -f -v"
	test ! -d "$fake_home/.config"
	test ! -e "$fake_home/.config/starship.toml"
	test ! -e "$fake_home/.config/nvim"
	test ! -e "$fake_home/.testrc"
	test ! -e "$fake_home/.testdir"
	test ! -e "$fake_home/.hushlogin"
	test ! -L "$fake_home/.config/starship.toml"
	test ! -L "$fake_home/.config/nvim"
	test ! -L "$fake_home/.testrc"
	test ! -L "$fake_home/.testdir"
	test ! -d "$fake_home/.ssh"
}

assert_dry_run_verbose_config_reports_individual_links() {
	local fake_home
	local fake_dotfiles
	local output_file
	local stripped_output

	fake_home=$(create_fixture config-dry-run-verbose)
	fake_dotfiles="$fake_home/.dotfiles"
	output_file="$TMP_DIR/config-dry-run-verbose-output.txt"
	stripped_output="$TMP_DIR/config-dry-run-verbose-output-stripped.txt"

	HOME="$fake_home" bash "$fake_dotfiles/setup" --config --dry-run --verbose > "$output_file"
	strip_ansi < "$output_file" > "$stripped_output"

	assert_line_contains_both "$stripped_output" "$fake_dotfiles/config/starship.toml" "$fake_home/.config/starship.toml"
	assert_line_contains_both "$stripped_output" "$fake_dotfiles/config/nvim" "$fake_home/.config/nvim"
	assert_line_contains_both "$stripped_output" "$fake_dotfiles/link/.testrc" "$fake_home/.testrc"
	assert_line_contains_both "$stripped_output" "$fake_dotfiles/link/.testdir" "$fake_home/.testdir"
}

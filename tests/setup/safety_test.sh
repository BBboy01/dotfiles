#!/usr/bin/env bash

assert_setup_supports_arbitrary_repository_path() {
	local fixture_repo="$TMP_DIR/custom location/my configs"
	local fixture_home
	local output_file="$TMP_DIR/custom-location.log"
	fixture_home=$(create_fixture custom-location "$fixture_repo")
	mkdir -p "$fixture_repo/link/.codex"
	printf 'brew "git"\n' > "$fixture_repo/Brewfile"

	(cd / && HOME="$fixture_home" bash "$fixture_repo/setup" --config --brew --dry-run --verbose) > "$output_file"
	assert_file_contains "$output_file" "$fixture_repo/config"
	assert_file_contains "$output_file" "$fixture_repo/Brewfile"
	test ! -e "$fixture_home/.testrc"

	(cd / && HOME="$fixture_home" bash "$fixture_repo/setup" --config) > "$output_file"
	test "$(readlink "$fixture_home/.config/nvim")" = "$fixture_repo/config/nvim"
	test "$(readlink "$fixture_home/.testrc")" = "$fixture_repo/link/.testrc"
	test "$(readlink "$fixture_home/.codex")" = "$fixture_repo/link/.codex"
	HOME="$fixture_home" bash -c '
		source "$1/setup"
		rtk() { printf "rtk-called\n"; }
		agent-browser() { printf "browser-called\n"; }
		initialize_rtk_for_codex
		install_agent_browser
	' bash "$fixture_repo" > "$output_file"
	assert_file_contains "$output_file" 'rtk-called'
	assert_file_contains "$output_file" 'browser-called'
	test ! -e "$fixture_home/.dotfiles"
}

assert_config_is_repeatable_and_preserves_conflicts() {
	local fixture_home
	fixture_home=$(create_fixture repeatable)
	mkdir -p "$fixture_home/.config/nvim" "$fixture_home/.ssh"
	printf 'private config\n' > "$fixture_home/.config/nvim/private.lua"
	printf 'Host example\n  HostName example.org\n' > "$fixture_home/.ssh/config"
	HOME="$fixture_home" bash "$fixture_home/.dotfiles/setup" --config > "$TMP_DIR/repeat-first.log"
	local backup
	backup=$(find "$fixture_home/.config" -maxdepth 1 -name 'nvim.backup.*')
	test -f "$backup/private.lua"
	cp "$fixture_home/.ssh/config" "$TMP_DIR/ssh-once"
	HOME="$fixture_home" bash "$fixture_home/.dotfiles/setup" --config > "$TMP_DIR/repeat-second.log"
	cmp "$fixture_home/.ssh/config" "$TMP_DIR/ssh-once"
	test "$(find "$fixture_home/.config" -maxdepth 1 -name 'nvim.backup.*' | wc -l | tr -d ' ')" = 1
	assert_file_contains "$TMP_DIR/repeat-second.log" 'Config: 0 linked, 2 already linked, 0 backed up'
	assert_file_contains "$fixture_home/.ssh/config" 'HostName example.org'
	assert_file_contains "$fixture_home/.ssh/config.d/dotfiles.conf" 'ServerAliveInterval 30'
}

assert_backup_preserves_files_and_broken_links() {
	local fixture_home
	fixture_home=$(create_fixture backup-types)
	printf 'local file\n' > "$fixture_home/.testrc"
	ln -s /nonexistent-dotfiles-test-target "$fixture_home/.testdir"
	HOME="$fixture_home" bash "$fixture_home/.dotfiles/setup" --config > "$TMP_DIR/backup-types.log"
	local saved_file
	local saved_link
	saved_file=$(find "$fixture_home" -maxdepth 1 -name '.testrc.backup.*')
	saved_link=$(find "$fixture_home" -maxdepth 1 -name '.testdir.backup.*')
	assert_file_contains "$saved_file" 'local file'
	test -L "$saved_link"
	test "$(readlink "$saved_link")" = /nonexistent-dotfiles-test-target
}

assert_preview_reports_conflicts_without_mutating() {
	local fixture_home
	fixture_home=$(create_fixture preview-conflict)
	mkdir -p "$fixture_home/.config/nvim"
	printf 'keep\n' > "$fixture_home/.config/nvim/private.lua"
	HOME="$fixture_home" bash "$fixture_home/.dotfiles/setup" --config --dry-run > "$TMP_DIR/conflict-preview.log"
	assert_file_contains "$TMP_DIR/conflict-preview.log" 'Would execute:'
	assert_file_contains "$TMP_DIR/conflict-preview.log" 'nvim.backup.'
	assert_file_contains "$TMP_DIR/conflict-preview.log" 'Setup preview completed; no changes were made.'
	assert_file_not_contains "$TMP_DIR/conflict-preview.log" 'Please sign out'
	test -f "$fixture_home/.config/nvim/private.lua"
	test ! -L "$fixture_home/.config/nvim"
	test "$(find "$fixture_home/.config" -maxdepth 1 -name 'nvim.backup.*' | wc -l | tr -d ' ')" = 0
}

assert_missing_dependency_fails_before_linking() {
	local fixture_home
	fixture_home=$(create_fixture missing-dependency)
	if HOME="$fixture_home" bash -c "
		source '$fixture_home/.dotfiles/setup'
		require_command() { log_error 'Required command missing: corepack'; }
		main --config --tools
	" > "$TMP_DIR/preflight.log" 2>&1; then
		printf 'Expected missing dependency to fail\n' >&2
		return 1
	fi
	assert_file_contains "$TMP_DIR/preflight.log" 'Required command missing: corepack'
	test ! -e "$fixture_home/.testrc"
}

assert_module_failure_is_reported() {
	if bash -c "
		source '$ROOT_DIR/setup'
		preflight_setup() { :; }
		authenticate_for_system_operations() { :; }
		run_system_module() { false; }
		main --system
	" > "$TMP_DIR/module-failure.log" 2>&1; then
		return 1
	fi
	assert_file_contains "$TMP_DIR/module-failure.log" 'macOS System Defaults: failed'
}

assert_partial_tools_summary() {
	HOME="$TMP_DIR/unlinked-home" bash -c "
		source '$ROOT_DIR/setup'
		disable_all_modules
		MODULE_TOOLS=true
		initialize_rtk_for_codex
		finalize_setup
	" > "$TMP_DIR/partial-tools.log"
	assert_file_contains "$TMP_DIR/partial-tools.log" 'Developer Tooling: partial'
	assert_file_not_contains "$TMP_DIR/partial-tools.log" 'Please sign out'
}

assert_command_wrapper_preserves_arguments() {
	bash -c "
		source '$ROOT_DIR/setup'
		verify_args() { [[ \$# == 2 && \$1 == 'a b' && -z \$2 ]]; }
		execute_with_log true
		execute_with_log verify_args 'a b' ''
	" > "$TMP_DIR/wrapper.log"
}

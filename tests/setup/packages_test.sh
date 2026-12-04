#!/usr/bin/env bash

assert_dry_run_post_install_modules_preview_brew_shell_and_git() {
	local fake_home
	local fake_bin
	local output_file
	local stripped_output
	local git_config_count
	local brew_counts
	local brew_formula_count
	local brew_cask_count

	fake_home="$TMP_DIR/post-install-dry-run/home"
	fake_bin="$TMP_DIR/post-install-dry-run/bin"
	output_file="$TMP_DIR/post-install-dry-run.log"
	stripped_output="$TMP_DIR/post-install-dry-run-stripped.log"
	mkdir -p "$fake_home" "$fake_bin" "$fake_home/.dotfiles"
	cp "$ROOT_DIR/Brewfile" "$fake_home/.dotfiles/Brewfile"
	brew_counts="$(HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s %s\n' \"\$(count_brewfile_entries '$ROOT_DIR/Brewfile' brew)\" \"\$(count_brewfile_entries '$ROOT_DIR/Brewfile' cask)\"
	")"
	read -r brew_formula_count brew_cask_count <<<"$brew_counts"
	git_config_count="$(HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s\n' \"\${#GIT_CONFIG_SETTINGS[@]}\"
	")"

	cat >"$fake_bin/fish" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
	chmod +x "$fake_bin/fish"

	HOME="$fake_home" PATH="$fake_bin:/usr/bin:/bin" SHELL=/bin/zsh bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		grep() {
			return 1
		}
		MODULE_BREW=true
		MODULE_SHELL=true
		MODULE_GIT=true
		MODULE_TOOLS=false
		DRY_RUN=true
		SETUP_STAGE_TOTAL=3
		run_post_install_modules
	" >"$output_file"

	strip_ansi <"$output_file" >"$stripped_output"

	assert_file_contains "$stripped_output" "[1/3] Homebrew & Apps"
	assert_file_contains "$stripped_output" "[2/3] Shell Configuration"
	assert_file_contains "$stripped_output" "[3/3] Git Configuration"
	assert_file_contains "$stripped_output" "Would update environment to include Homebrew in PATH"
	assert_file_contains "$stripped_output" "Would install $brew_formula_count Homebrew formulae and $brew_cask_count casks from $ROOT_DIR/Brewfile"
	assert_file_contains "$stripped_output" "Use --dry-run --verbose to expand Brewfile entries"
	assert_file_contains "$stripped_output" "Would execute: brew cleanup"
	assert_file_contains "$stripped_output" "Would execute: brew doctor"
	assert_file_not_contains "$stripped_output" "Would execute: brew bundle install --file $fake_home/.dotfiles/Brewfile"
	assert_file_contains "$stripped_output" "Would add fish to /etc/shells if needed"
	assert_file_contains "$stripped_output" "Would execute: sudo chsh -s $fake_bin/fish $(id -un)"
	assert_file_contains "$stripped_output" "Would apply $git_config_count global Git config entries"
	assert_file_contains "$stripped_output" "Use --dry-run --verbose to expand every Git config command"
	assert_file_not_contains "$stripped_output" "Would execute: git config --global core.editor nvim"
}

assert_dry_run_verbose_brew_preview_expands_brewfile_entries() {
	local fake_home
	local output_file
	local stripped_output

	fake_home="$TMP_DIR/brew-dry-run-verbose/home"
	output_file="$TMP_DIR/brew-dry-run-verbose.log"
	stripped_output="$TMP_DIR/brew-dry-run-verbose-stripped.log"
	mkdir -p "$fake_home/.dotfiles"
	cp "$ROOT_DIR/Brewfile" "$fake_home/.dotfiles/Brewfile"

	HOME="$fake_home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		MODULE_BREW=true
		DRY_RUN=true
		VERBOSE=true
		install_homebrew_packages
	" >"$output_file"

	strip_ansi <"$output_file" >"$stripped_output"

	assert_file_contains "$stripped_output" "Would install formula: git"
	assert_file_contains "$stripped_output" "Would install cask: ghostty"
	assert_file_contains "$stripped_output" "Would execute: brew cleanup"
	assert_file_contains "$stripped_output" "Would execute: brew doctor"
	assert_file_not_contains "$stripped_output" "Would execute: brew bundle install --file $ROOT_DIR/Brewfile"
}

assert_dry_run_verbose_git_preview_expands_commands() {
	local output_file
	local stripped_output

	output_file="$TMP_DIR/git-dry-run-verbose.log"
	stripped_output="$TMP_DIR/git-dry-run-verbose-stripped.log"

	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		MODULE_GIT=true
		DRY_RUN=true
		VERBOSE=true
		configure_git_module
	" >"$output_file"

	strip_ansi <"$output_file" >"$stripped_output"

	assert_file_contains "$stripped_output" "Would execute: git config --global core.editor nvim"
	assert_file_contains "$stripped_output" "Would execute: git config --global diff.tool difftastic"
}

assert_eval_homebrew_shellenv_allows_brew_exports() {
	if [[ ! -x /opt/homebrew/bin/brew ]]; then
		return
	fi

	HOME="$TMP_DIR/home" SHELL=/bin/bash bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		eval_homebrew_shellenv
		test \"\${HOMEBREW_PREFIX}\" = '/opt/homebrew'
		test \"\${HOMEBREW_CELLAR}\" = '/opt/homebrew/Cellar'
	"
}

assert_install_homebrew_packages_continues_when_brew_doctor_fails() {
	local log_file

	log_file="$TMP_DIR/homebrew-doctor.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		eval_homebrew_shellenv() {
			:
		}
		log_task() {
			printf 'task %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		brew() {
			if [[ \"\$1 \$2 \$3\" == 'bundle install --file' ]]; then
				printf 'brew %s\n' \"\$*\" >> \"\$LOG_FILE\"
				return 0
			fi
			printf 'brew %s\n' \"\$*\" >> \"\$LOG_FILE\"
			return 0
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
			if [[ \"\$1 \$2\" == 'brew doctor' ]]; then
				return 1
			fi
			return 0
		}
		MODULE_BREW=true
		DRY_RUN=false
		install_homebrew_packages
		printf 'after install_homebrew_packages\n' >> \"\$LOG_FILE\"
	"

	assert_file_contains "$log_file" "exec brew bundle install --file $ROOT_DIR/Brewfile"
	assert_file_contains "$log_file" "exec brew cleanup"
	assert_file_contains "$log_file" "exec brew doctor"
	assert_file_contains "$log_file" "warn Homebrew doctor reported issues; continuing setup."
	assert_file_contains "$log_file" "after install_homebrew_packages"
}

assert_configure_shell_module_skips_chsh_when_shell_matches() {
	local log_file
	local stripped_log_file

	log_file="$TMP_DIR/shell-module.log"
	stripped_log_file="$TMP_DIR/shell-module-stripped.log"

	HOME="$TMP_DIR/home" SHELL=/opt/homebrew/bin/fish LOG_FILE="$log_file" bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		grep() {
			return 0
		}
		dscl() {
			printf 'UserShell: /opt/homebrew/bin/fish\n'
		}
		log_task() {
			printf 'task %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		MODULE_SHELL=true
		configure_shell_module
	"

	strip_ansi <"$log_file" >"$stripped_log_file"

	assert_file_contains "$stripped_log_file" "subtask Fish shell already in "
	assert_file_contains "$stripped_log_file" "/etc/shells"
	assert_file_contains "$stripped_log_file" "subtask Default shell already set to "
	assert_file_contains "$stripped_log_file" "/opt/homebrew/bin/fish"
	assert_file_not_contains "$stripped_log_file" "exec sudo chsh -s /opt/homebrew/bin/fish"
}

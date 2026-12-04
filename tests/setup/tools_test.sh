#!/usr/bin/env bash

assert_dry_run_tools_module_reports_preview_steps() {
	local fake_home
	local fake_dotfiles
	local output_file
	local stripped_output

	fake_home=$(create_fixture tools-dry-run)
	fake_dotfiles="$fake_home/.dotfiles"
	output_file="$TMP_DIR/tools-dry-run-output.txt"
	stripped_output="$TMP_DIR/tools-dry-run-output-stripped.txt"
	mkdir -p "$fake_dotfiles/link/.codex"
	ln -s "$fake_dotfiles/link/.codex" "$fake_home/.codex"

	HOME="$fake_home" PATH="/usr/bin:/bin" bash "$fake_dotfiles/setup" --tools --dry-run > "$output_file"
	strip_ansi < "$output_file" > "$stripped_output"

	assert_file_contains "$stripped_output" "Previewing post-install package configuration..."
	assert_file_contains "$stripped_output" "Downloading neovim config..."
	assert_file_contains "$stripped_output" "Installing Tmux Plugin Manager..."
	assert_file_contains "$stripped_output" "Installing tmux plugins from "
	assert_file_contains "$stripped_output" "$fake_home/.tmux/plugins/tpm/bin/install_plugins"
	assert_file_contains "$stripped_output" "Would execute: $fake_home/.tmux/plugins/tpm/bin/install_plugins"
	assert_file_contains "$stripped_output" "Installing Rust..."
	assert_file_contains "$stripped_output" "Installing rustup via the official installer..."
	assert_file_contains "$stripped_output" "Would execute: curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path"
	assert_file_contains "$stripped_output" "Assuming rustup would be available at $fake_home/.cargo/bin/rustup after bootstrap"
	assert_file_contains "$stripped_output" "Would execute: $fake_home/.cargo/bin/rustup default stable"
	assert_file_contains "$stripped_output" "Would execute: rtk init -g --codex"
	assert_file_contains "$stripped_output" "Would execute: agent-browser install"
	assert_file_not_contains "$stripped_output" "yabai"
	assert_file_not_contains "$stripped_output" "skhd"
	assert_file_not_contains "$stripped_output" "Installing and configuring packages..."
}

assert_should_not_authenticate_for_sudo_when_only_tools_enabled() {
	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		MODULE_SYSTEM=false
		MODULE_CONFIG=false
		MODULE_BREW=false
		MODULE_SHELL=false
		MODULE_GIT=false
		MODULE_TOOLS=true
		DRY_RUN=false
		if should_authenticate_for_sudo; then
			exit 1
		fi
	"
}

assert_setup_javascript_tooling_skips_global_pnpm_packages() {
	local log_file

	log_file="$TMP_DIR/pnpm-home.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -c "
		set -euo pipefail
		unset PNPM_HOME
		source '$ROOT_DIR/setup'
		log_task() {
			:
		}
		log_subtask() {
			:
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		setup_javascript_tooling
		printf 'pnpm_home=%s\n' \"\${PNPM_HOME-unset}\" >> \"\$LOG_FILE\"
	"

	assert_file_contains "$log_file" "exec corepack enable"
	assert_file_contains "$log_file" "exec corepack install -g pnpm@latest"
	assert_file_not_contains "$log_file" "exec pnpm i -g vite @angular/cli prettier"
	assert_file_contains "$log_file" "pnpm_home=unset"
}

assert_install_neovim_config_skips_existing_target() {
	local fake_home
	local log_file
	local stripped_log_file

	fake_home="$TMP_DIR/home"
	log_file="$TMP_DIR/neovim-config.log"
	stripped_log_file="$TMP_DIR/neovim-config-stripped.log"
	mkdir -p "$fake_home/.config/nvim"
	printf 'existing config\n' > "$fake_home/.config/nvim/init.lua"

	HOME="$fake_home" LOG_FILE="$log_file" bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_task() {
			printf 'task %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		git() {
			printf 'git %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		install_neovim_config
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "warn Neovim config already exists at "
	assert_file_contains "$stripped_log_file" "$fake_home/.config/nvim"
	assert_file_contains "$stripped_log_file" "skipping clone."
	assert_file_not_contains "$stripped_log_file" "git clone"
}

assert_install_neovim_config_does_not_require_ssh() {
	local fake_home
	fake_home=$(create_fixture neovim-public-clone)
	HOME="$fake_home" bash -c '
		source "$1/setup"
		git() {
			[[ "$#" == 4 && "$1" == clone && "$2" == --recurse-submodules ]] || return 1
			[[ "$3" == https://github.com/BBboy01/nvim.git ]] || return 1
			mkdir -p "$4"
			printf "public config\n" > "$4/init.lua"
		}
		install_neovim_config
		[[ -f "$HOME/.config/nvim/init.lua" ]]
	' bash "$fake_home/.dotfiles" >"$TMP_DIR/neovim-public-clone.log"
}

assert_install_tmux_plugin_manager_skips_existing_target() {
	local fake_home
	local log_file
	local stripped_log_file

	fake_home="$TMP_DIR/home"
	log_file="$TMP_DIR/tmux-plugin-manager.log"
	stripped_log_file="$TMP_DIR/tmux-plugin-manager-stripped.log"
	mkdir -p "$fake_home/.tmux/plugins/tpm"
	printf 'existing plugin manager\n' > "$fake_home/.tmux/plugins/tpm/README.md"

	HOME="$fake_home" LOG_FILE="$log_file" bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_task() {
			printf 'task %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		git() {
			printf 'git %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		install_tmux_plugin_manager
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "warn Tmux Plugin Manager already exists at "
	assert_file_contains "$stripped_log_file" "$fake_home/.tmux/plugins/tpm"
	assert_file_contains "$stripped_log_file" "skipping clone."
	assert_file_not_contains "$stripped_log_file" "git clone https://github.com/tmux-plugins/tpm $fake_home/.tmux/plugins/tpm"
}

assert_install_tmux_plugins_runs_install_script_when_present() {
	local fake_home
	local log_file
	local call_log_file
	local stripped_log_file

	fake_home="$TMP_DIR/tmux-plugins-run/home"
	log_file="$TMP_DIR/tmux-plugins-run.log"
	call_log_file="$TMP_DIR/tmux-plugins-run-calls.log"
	stripped_log_file="$TMP_DIR/tmux-plugins-run-stripped.log"
	mkdir -p "$fake_home/.tmux/plugins/tpm/bin"

	cat > "$fake_home/.tmux/plugins/tpm/bin/install_plugins" <<'EOF'
#!/usr/bin/env bash
printf 'install_plugins %s\n' "$*" >> "$LOG_FILE"
EOF
	chmod +x "$fake_home/.tmux/plugins/tpm/bin/install_plugins"

	HOME="$fake_home" LOG_FILE="$call_log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		install_tmux_plugins
	" > "$log_file"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "Installing tmux plugins from "
	assert_file_contains "$stripped_log_file" "$fake_home/.tmux/plugins/tpm/bin/install_plugins"
	assert_file_contains "$stripped_log_file" "EXECUTING: $fake_home/.tmux/plugins/tpm/bin/install_plugins"
	assert_file_contains "$call_log_file" "install_plugins "
}

assert_install_rust_toolchain_skips_bootstrap_when_rustup_exists() {
	local fake_home
	local fake_bin
	local log_file
	local call_log_file
	local stripped_log_file

	fake_home="$TMP_DIR/rust-existing/home"
	fake_bin="$TMP_DIR/rust-existing/bin"
	log_file="$TMP_DIR/rust-existing.log"
	call_log_file="$TMP_DIR/rust-existing-calls.log"
	stripped_log_file="$TMP_DIR/rust-existing-stripped.log"
	mkdir -p "$fake_home" "$fake_bin"

	cat > "$fake_bin/rustup" <<'EOF'
#!/usr/bin/env bash
printf 'rustup %s\n' "$*" >> "$LOG_FILE"
EOF
	chmod +x "$fake_bin/rustup"

	cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf 'curl-called\n' >> "$LOG_FILE"
EOF
	chmod +x "$fake_bin/curl"

	cat > "$fake_bin/sh" <<'EOF'
#!/usr/bin/env bash
printf 'sh-called\n' >> "$LOG_FILE"
EOF
	chmod +x "$fake_bin/sh"

	HOME="$fake_home" PATH="$fake_bin:/usr/bin:/bin" LOG_FILE="$call_log_file" bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		install_rust_toolchain
	" > "$log_file"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "rustup already available at "
	assert_file_contains "$stripped_log_file" "$fake_bin/rustup"
	assert_file_contains "$stripped_log_file" "EXECUTING: $fake_bin/rustup default stable"
	assert_file_contains "$call_log_file" "rustup default stable"
	assert_file_not_contains "$call_log_file" "curl-called"
	assert_file_not_contains "$call_log_file" "sh-called"
}

assert_install_rust_toolchain_bootstraps_rustup_when_missing() {
	local fake_home
	local fake_bin
	local log_file
	local call_log_file
	local stripped_log_file

	fake_home="$TMP_DIR/rust-bootstrap/home"
	fake_bin="$TMP_DIR/rust-bootstrap/bin"
	log_file="$TMP_DIR/rust-bootstrap.log"
	call_log_file="$TMP_DIR/rust-bootstrap-calls.log"
	stripped_log_file="$TMP_DIR/rust-bootstrap-stripped.log"
	mkdir -p "$fake_home" "$fake_bin"

	cat > "$fake_bin/curl" <<'EOF'
#!/usr/bin/env bash
printf 'curl %s\n' "$*" >> "$LOG_FILE"
printf 'installer payload\n'
EOF
	chmod +x "$fake_bin/curl"

	cat > "$fake_bin/sh" <<'EOF'
#!/usr/bin/env bash
printf 'sh %s\n' "$*" >> "$LOG_FILE"
cat > /dev/null
mkdir -p "$FAKE_HOME/.cargo/bin"
printf '%s\n' '#!/usr/bin/env bash' 'printf '\''rustup %s\n'\'' "$*" >> "$LOG_FILE"' > "$FAKE_HOME/.cargo/bin/rustup"
chmod +x "$FAKE_HOME/.cargo/bin/rustup"
EOF
	chmod +x "$fake_bin/sh"

	FAKE_HOME="$fake_home" HOME="$fake_home" PATH="$fake_bin:/usr/bin:/bin" LOG_FILE="$call_log_file" bash -c "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		install_rust_toolchain
	" > "$log_file"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "Installing rustup via the official installer..."
	assert_file_contains "$stripped_log_file" "Using rustup at $fake_home/.cargo/bin/rustup"
	assert_file_contains "$stripped_log_file" "EXECUTING: $fake_home/.cargo/bin/rustup default stable"
	assert_file_contains "$call_log_file" "curl --proto =https --tlsv1.2 -sSf https://sh.rustup.rs"
	assert_file_contains "$call_log_file" "sh -s -- -y --no-modify-path"
	assert_file_contains "$call_log_file" "rustup default stable"
}

assert_configure_tools_module_runs_current_developer_tooling_steps() {
	local log_file
	local fake_home

	log_file="$TMP_DIR/tools-module.log"
	fake_home=$(create_fixture tools-module)
	mkdir -p "$fake_home/.dotfiles/link/.codex"

	HOME="$fake_home" LOG_FILE="$log_file" bash -c "
		set -euo pipefail
		source '$fake_home/.dotfiles/setup'
		install_neovim_config() {
			printf 'step neovim\n' >> \"\$LOG_FILE\"
		}
		install_tmux_plugin_manager() {
			printf 'step tmux\n' >> \"\$LOG_FILE\"
		}
		install_tmux_plugins() {
			printf 'step tmux-plugins\n' >> \"\$LOG_FILE\"
		}
		install_rust_toolchain() {
			printf 'step rust\n' >> \"\$LOG_FILE\"
		}
		setup_javascript_tooling() {
			printf 'step javascript\n' >> \"\$LOG_FILE\"
		}
		rtk() {
			[[ \"\${RTK_TELEMETRY_DISABLED:-}\" == 1 ]] || return 1
			test -L \"\$HOME/.codex\"
			test \"\$HOME/.codex\" -ef \"\$DOTFILES_DIR/link/.codex\"
			printf 'rtk %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		agent-browser() {
			test -L \"\$HOME/.codex\"
			test \"\$HOME/.codex\" -ef \"\$DOTFILES_DIR/link/.codex\"
			printf 'agent-browser %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		luarocks() {
			printf 'luarocks %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		run_system_module() { :; }
		run_homebrew_module() { :; }
		authenticate_for_system_operations() { :; }
		preflight_setup() { :; }
		check_selected_commands() { :; }
		configure_login_settings() { :; }
		main --config --tools
	"

	assert_file_contains "$log_file" "step neovim"
	assert_file_contains "$log_file" "step tmux"
	assert_file_contains "$log_file" "step tmux-plugins"
	assert_file_contains "$log_file" "step rust"
	assert_file_contains "$log_file" "step javascript"
	assert_file_contains "$log_file" "rtk init -g --codex"
	assert_file_contains "$log_file" "agent-browser install"
	assert_file_not_contains "$log_file" "luarocks --lua-version=5.1 install vusted"
}

assert_rtk_initialization_requires_codex_link() {
	local fake_home
	local log_file="$TMP_DIR/rtk-link-check.log"
	fake_home=$(create_fixture rtk-link-check)
	mkdir -p "$fake_home/.dotfiles/link/.codex" "$fake_home/.codex"

	HOME="$fake_home" bash -c "
		set -euo pipefail
		source '$fake_home/.dotfiles/setup'
		rtk() { printf 'rtk-called\n'; }
		MODULE_CONFIG=false
		initialize_rtk_for_codex
		DRY_RUN=true
		initialize_rtk_for_codex
		MODULE_CONFIG=true
		initialize_rtk_for_codex
	" > "$log_file"

	assert_file_contains "$log_file" "Skipping RTK initialization: link/.codex must be linked"
	assert_file_not_contains "$log_file" "rtk-called"
	assert_file_contains "$log_file" "Would execute:"
	assert_file_contains "$log_file" "rtk init -g --codex"
}

assert_agent_browser_installation_requires_codex_link() {
	local fake_home
	local log_file="$TMP_DIR/agent-browser-link-check.log"
	fake_home=$(create_fixture agent-browser-link-check)
	mkdir -p "$fake_home/.dotfiles/link/.codex" "$fake_home/.codex"

	HOME="$fake_home" PREVIEW_LOG="$log_file.preview" bash -c "
		set -euo pipefail
		source '$fake_home/.dotfiles/setup'
		agent-browser() { printf 'agent-browser-called\n'; }
		MODULE_CONFIG=false
		install_agent_browser
		DRY_RUN=true
		install_agent_browser
		MODULE_CONFIG=true
		install_agent_browser > \"\$PREVIEW_LOG\"
	" > "$log_file"

	assert_file_contains "$log_file" "Skipping agent-browser installation: link/.codex must be linked"
	assert_file_not_contains "$log_file" "agent-browser-called"
	assert_file_not_contains "$log_file" "Would execute:"
	assert_file_contains "$log_file.preview" "Would execute:"
	assert_file_contains "$log_file.preview" "agent-browser install"
	assert_file_not_contains "$log_file.preview" "agent-browser-called"
	test ! -L "$fake_home/.codex"
}

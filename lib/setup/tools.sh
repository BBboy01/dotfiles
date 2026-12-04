#!/usr/bin/env bash

install_neovim_config() {
	log_task "Downloading neovim config..."
	log_subtask "Destination: ${COLOR_PATH}$CONFIG_PATH/nvim${COLOR_RESET}"

	if [[ -e "$CONFIG_PATH/nvim" ]]; then
		log_warn "Neovim config already exists at ${COLOR_PATH}$CONFIG_PATH/nvim${COLOR_RESET}, skipping clone."
		return
	fi

	execute_with_log git clone --recurse-submodules https://github.com/BBboy01/nvim.git "$CONFIG_PATH/nvim"
}

install_tmux_plugin_manager() {
	log_task "Installing Tmux Plugin Manager..."
	log_subtask "Destination: ${COLOR_PATH}$HOME/.tmux/plugins/tpm${COLOR_RESET}"

	if [[ -e "$HOME/.tmux/plugins/tpm" ]]; then
		log_warn "Tmux Plugin Manager already exists at ${COLOR_PATH}$HOME/.tmux/plugins/tpm${COLOR_RESET}, skipping clone."
		return
	fi

	execute_with_log git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
}

resolve_tpm_install_plugins_bin() {
	if [[ -x "$HOME/.tmux/plugins/tpm/bin/install_plugins" ]]; then
		printf '%s\n' "$HOME/.tmux/plugins/tpm/bin/install_plugins"
		return
	fi

	return 1
}

install_tmux_plugins() {
	local install_plugins_bin=""

	if install_plugins_bin="$(resolve_tpm_install_plugins_bin)"; then
		log_task "Installing tmux plugins from ${COLOR_PATH}${install_plugins_bin}${COLOR_RESET}..."
		execute_with_log "$install_plugins_bin"
		return
	fi

	if [[ "$DRY_RUN" == "true" ]]; then
		install_plugins_bin="$HOME/.tmux/plugins/tpm/bin/install_plugins"
		log_task "Installing tmux plugins from ${COLOR_PATH}${install_plugins_bin}${COLOR_RESET}..."
		execute_with_log "$install_plugins_bin"
		return
	fi

	log_warn "Tmux plugin installer not found at ${COLOR_PATH}$HOME/.tmux/plugins/tpm/bin/install_plugins${COLOR_RESET}, skipping plugin installation."
	set_module_state tools partial
}

resolve_rustup_bin() {
	if command -v rustup >/dev/null 2>&1; then
		command -v rustup
		return
	fi

	if [[ -x "$HOME/.cargo/bin/rustup" ]]; then
		printf '%s\n' "$HOME/.cargo/bin/rustup"
		return
	fi

	return 1
}

install_rustup() {
	local rustup_bin=""

	if rustup_bin="$(resolve_rustup_bin)"; then
		log_subtask "rustup already available at ${COLOR_PATH}${rustup_bin}${COLOR_RESET}, skipping bootstrap."
		return
	fi

	log_subtask "Installing rustup via the official installer..."
	log_subtask \
		"Running: ${COLOR_CMD}curl${COLOR_RESET} ${COLOR_ARG}--proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs${COLOR_RESET} | ${COLOR_CMD}sh${COLOR_RESET} ${COLOR_ARG}-s -- -y --no-modify-path${COLOR_RESET}"

	if [[ "$DRY_RUN" != "true" ]]; then
		curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
	else
		log_preview \
			"Would execute: ${COLOR_CMD}curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path${COLOR_RESET}"
	fi
}

install_rust_toolchain() {
	local rustup_bin=""

	log_task "Installing Rust..."
	install_rustup

	if rustup_bin="$(resolve_rustup_bin)"; then
		log_subtask "Using rustup at ${COLOR_PATH}${rustup_bin}${COLOR_RESET}"
		execute_with_log "$rustup_bin" default stable
		return
	fi

	if [[ "$DRY_RUN" == "true" ]]; then
		rustup_bin="$HOME/.cargo/bin/rustup"
		log_preview \
			"Assuming rustup would be available at ${COLOR_PATH}${rustup_bin}${COLOR_RESET} after bootstrap"
		log_subtask "Using rustup at ${COLOR_PATH}${rustup_bin}${COLOR_RESET}"
		execute_with_log "$rustup_bin" default stable
		return
	fi

	if ! rustup_bin="$(resolve_rustup_bin)"; then
		log_error "rustup was not found after installation."
	fi
}

setup_javascript_tooling() {
	log_task "Setting up JavaScript package management..."
	log_subtask "Enabling mise..."
	execute_with_log mise reshim
	log_subtask "Enabling corepack..."
	execute_with_log corepack enable
	log_subtask "Installing pnpm via corepack..."
	execute_with_log corepack install -g pnpm@latest
}

initialize_rtk_for_codex() {
	if [[ ! -L "$HOME/.codex" || ! "$HOME/.codex" -ef "$DOTFILES_DIR/link/.codex" ]]; then
		if [[ "$DRY_RUN" != "true" || "$MODULE_CONFIG" != "true" || ! -d "$DOTFILES_DIR/link/.codex" ]]; then
			log_warn "Skipping RTK initialization: link/.codex must be linked to ~/.codex first. Run ./setup --config before ./setup --tools."
			set_module_state tools partial
			return
		fi
	fi

	log_task "Initializing RTK for Codex with telemetry disabled..."
	RTK_TELEMETRY_DISABLED=1 execute_with_log rtk init -g --codex
}

install_agent_browser() {
	if [[ ! -L "$HOME/.codex" || ! "$HOME/.codex" -ef "$DOTFILES_DIR/link/.codex" ]]; then
		if [[ "$DRY_RUN" != "true" || "$MODULE_CONFIG" != "true" || ! -d "$DOTFILES_DIR/link/.codex" ]]; then
			log_warn "Skipping agent-browser installation: link/.codex must be linked to ~/.codex first. Run ./setup --config before ./setup --tools."
			set_module_state tools partial
			return
		fi
	fi

	log_task "Installing browser for agent-browser..."
	execute_with_log agent-browser install
}

configure_tools_module() {
	if [[ "$MODULE_TOOLS" != "true" ]]; then
		log_task "Skipping developer tooling initialization (module disabled)"
		return
	fi

	install_neovim_config
	install_tmux_plugin_manager
	install_tmux_plugins
	install_rust_toolchain
	setup_javascript_tooling
	initialize_rtk_for_codex
	install_agent_browser
}

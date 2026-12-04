#!/usr/bin/env bash

apply_git_config_entries() {
	local entry=""
	local key=""
	local value=""

	for entry in "$@"; do
		IFS="${GIT_CONFIG_FIELD_SEPARATOR}" read -r key value <<<"${entry}"
		execute_with_log git config --global "${key}" "${value}"
	done
}

run_homebrew_module() {
	local install_script=""
	local HOMEBREW_SUDO_CHECKED="${HOMEBREW_SUDO_CHECKED:-}"
	if [[ "$SUDO_AUTHENTICATED" == "true" ]]; then
		export HOMEBREW_SUDO_CHECKED=1
	fi

	if [[ "$MODULE_BREW" != "true" ]]; then
		log_detail "Skipping Homebrew installation (module disabled)"
		return
	fi

	log_task "Preparing Homebrew..."
	if [[ "$DRY_RUN" == "true" ]]; then
		if command -v brew >/dev/null 2>&1; then
			log_info "Homebrew already installed"
		else
			log_preview "Would install Homebrew"
			log_preview \
				"Would execute: ${COLOR_CMD}NONINTERACTIVE=1 /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"${COLOR_RESET}"
		fi
		log_detail "Homebrew PATH configuration handled via Fish configuration in config/fish/conf.d/path.fish"
		return
	fi

	if ! command -v brew >/dev/null 2>&1; then
		log_task "Installing Homebrew"
		if ! install_script="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
			log_error "Unable to download Homebrew installer, script abort!"
		fi
		if ! NONINTERACTIVE=1 /bin/bash -c "$install_script"; then
			log_error "Unable to install Homebrew, script abort!"
		fi
	else
		log_info "Homebrew already installed"
	fi

	log_detail "Homebrew PATH configuration handled via Fish configuration in config/fish/conf.d/path.fish"
}

eval_homebrew_shellenv() {
	eval "$("${BREW_PREFIX}/bin/brew" shellenv)"
}

install_homebrew_packages() {
	local brewfile_path="$DOTFILES_DIR/Brewfile"
	local formula_count=""
	local cask_count=""
	local HOMEBREW_SUDO_CHECKED="${HOMEBREW_SUDO_CHECKED:-}"

	# Homebrew's internal check otherwise invalidates the sudo session prepared by setup.
	if [[ "$SUDO_AUTHENTICATED" == "true" ]]; then
		export HOMEBREW_SUDO_CHECKED=1
	fi

	if [[ "$MODULE_BREW" != "true" ]]; then
		log_detail "Skipping Homebrew packages installation (module disabled)"
		return
	fi

	if [[ "$DRY_RUN" != "true" ]]; then
		log_detail "Updating environment to include Homebrew in PATH..."
		eval_homebrew_shellenv
	else
		log_preview "Would update environment to include Homebrew in PATH"
	fi

	log_task "Installing Homebrew packages..."
	log_detail "Using Brewfile: ${COLOR_PATH}${brewfile_path}${COLOR_RESET}"
	if [[ "$DRY_RUN" == "true" ]]; then
		if [[ "$VERBOSE" == "true" ]]; then
			preview_brewfile_entries "$brewfile_path"
		else
			formula_count="$(count_brewfile_entries "$brewfile_path" brew)"
			cask_count="$(count_brewfile_entries "$brewfile_path" cask)"
			log_preview \
				"Would install ${formula_count} Homebrew formulae and ${cask_count} casks from ${COLOR_PATH}${brewfile_path}${COLOR_RESET}"
			log_preview "Use --dry-run --verbose to expand Brewfile entries"
		fi
	else
		execute_with_log brew bundle install --file "$brewfile_path"
	fi

	log_task "Cleaning up Homebrew..."
	execute_with_log brew cleanup
	log_task "Checking Homebrew..."
	if ! execute_with_log brew doctor; then
		log_warn "Homebrew doctor reported issues; continuing setup."
	fi
}

configure_shell_module() {
	local fish_bin=""
	local current_shell=""
	local user_name=""

	if [[ "$MODULE_SHELL" != "true" ]]; then
		log_detail "Skipping fish shell configuration (module disabled)"
		return
	fi

	fish_bin="$(command -v fish || true)"
	if [[ -z "$fish_bin" ]]; then
		if [[ "$DRY_RUN" == "true" ]]; then
			fish_bin="${BREW_PREFIX}/bin/fish"
			log_preview \
				"fish not found in PATH; assuming ${COLOR_PATH}${fish_bin}${COLOR_RESET} after installation"
		else
			log_error "fish is not installed. Enable --brew first or install fish manually."
		fi
	fi

	log_task "Setting fish as default shell..."
	if ! grep -qs "${fish_bin}" "/etc/shells"; then
		if [[ "$DRY_RUN" == "true" ]]; then
			log_preview "Would add fish to ${COLOR_PATH}/etc/shells${COLOR_RESET} if needed"
		else
			log_task "Adding fish to ${COLOR_PATH}/etc/shells${COLOR_RESET}..."
			printf '%s\n' "$fish_bin" | sudo tee -a /etc/shells >/dev/null
			log_subtask "Added fish to ${COLOR_PATH}/etc/shells${COLOR_RESET}"
		fi
	else
		log_subtask "Fish shell already in ${COLOR_PATH}/etc/shells${COLOR_RESET}"
	fi

	user_name="$(id -un)"
	current_shell="$(dscl . -read "/Users/$user_name" UserShell | awk '{print $2}')"
	if [[ "$current_shell" == "$fish_bin" ]]; then
		log_subtask "Default shell already set to ${COLOR_PATH}${fish_bin}${COLOR_RESET}"
		return
	fi

	log_subtask "Changing default shell to fish..."
	execute_with_log sudo chsh -s "$fish_bin" "$user_name"
}

configure_git_module() {
	if [[ "$MODULE_GIT" != "true" ]]; then
		log_detail "Skipping Git configuration (module disabled)"
		return
	fi

	log_task "Configuring Git..."

	if [[ "$DRY_RUN" == "true" && "$VERBOSE" != "true" ]]; then
		log_preview "Would apply ${#GIT_CONFIG_SETTINGS[@]} global Git config entries"
		log_preview "Use --dry-run --verbose to expand every Git config command"
		return
	fi

	apply_git_config_entries "${GIT_CONFIG_SETTINGS[@]}"
}

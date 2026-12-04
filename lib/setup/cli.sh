#!/usr/bin/env bash

show_help() {
	cat <<EOF
Usage: ${SCRIPT_NAME} [OPTIONS]

Initialize macOS development environment with configurable modules.

Options:
  --dry-run                    Run without making changes (for testing)
  --verbose                    Enable verbose output
  --modules                    List available modules
  --system                     Configure macOS system defaults
  --config                     Link configuration files
  --brew                       Install applications via Homebrew
  --shell                      Configure shell (fish)
  --git                        Configure Git
  --tools                      Initialize developer tooling (Neovim, tmux, Rust, JS)
  --help                       Show this help message

Examples:
  ${SCRIPT_NAME}                          # Run all modules (default)
  ${SCRIPT_NAME} --brew --shell          # Run only Homebrew and shell modules
  ${SCRIPT_NAME} --dry-run --git         # Dry run for Git configuration only
EOF
}

list_modules() {
	cat <<'EOF'
Available modules:
  --system   : macOS system defaults
  --config   : Config linking
  --brew     : Homebrew and applications
  --shell    : Shell configuration (fish)
  --git      : Git configuration
  --tools    : Developer tooling (Neovim, tmux, Rust, JS)
EOF
}

disable_all_modules() {
	MODULE_SYSTEM=false
	MODULE_CONFIG=false
	MODULE_BREW=false
	MODULE_SHELL=false
	MODULE_GIT=false
	MODULE_TOOLS=false
}

mark_explicit_module_selection() {
	if [[ "$EXPLICIT_MODULES_SELECTED" == "true" ]]; then
		return
	fi

	EXPLICIT_MODULES_SELECTED=true
	disable_all_modules
}

enable_module() {
	local module_name="$1"

	mark_explicit_module_selection

	case "$module_name" in
	system) MODULE_SYSTEM=true ;;
	config) MODULE_CONFIG=true ;;
	brew) MODULE_BREW=true ;;
	shell) MODULE_SHELL=true ;;
	git) MODULE_GIT=true ;;
	tools) MODULE_TOOLS=true ;;
	*)
		log_error "Unknown module: ${module_name}"
		;;
	esac
}

parse_args() {
	local arg

	while [[ $# -gt 0 ]]; do
		arg="$1"
		case "$arg" in
		--help)
			show_help
			exit 0
			;;
		--modules)
			list_modules
			exit 0
			;;
		--dry-run)
			DRY_RUN=true
			;;
		--verbose)
			VERBOSE=true
			;;
		--system)
			enable_module system
			;;
		--config)
			enable_module config
			;;
		--brew)
			enable_module brew
			;;
		--shell)
			enable_module shell
			;;
		--git)
			enable_module git
			;;
		--tools)
			enable_module tools
			;;
		*)
			printf 'Unknown option: %s\n' "$arg"
			printf 'Use --help for usage information.\n'
			exit 1
			;;
		esac
		shift
	done
}

log_execution_mode() {
	if [[ "$DRY_RUN" == "true" && "$VERBOSE" == "true" ]]; then
		log_info "Execution mode: DRY RUN with VERBOSE output - no changes will be made"
	elif [[ "$DRY_RUN" == "true" ]]; then
		log_info "Execution mode: DRY RUN - no changes will be made"
	elif [[ "$VERBOSE" == "true" ]]; then
		log_info "Execution mode: VERBOSE - detailed output will be shown"
	fi
}

log_enabled_modules() {
	local module="" enabled_var="" label="" selected=""
	for module in system brew config shell git tools; do
		enabled_var="MODULE_$(printf '%s' "$module" | tr '[:lower:]' '[:upper:]')"
		if [[ "${!enabled_var}" == "true" ]]; then
			label="$(module_label "$module")"
			selected+="${selected:+, }$label"
			SETUP_STAGE_TOTAL=$((SETUP_STAGE_TOTAL + 1))
		fi
	done
	log_info "Selected modules: $selected"
}

should_authenticate_for_sudo() {
	[[ "$DRY_RUN" != "true" ]] &&
		[[ "$MODULE_SYSTEM" == "true" || "$MODULE_BREW" == "true" ||
			"$MODULE_SHELL" == "true" ]]
}

keep_sudo_alive() {
	while true; do
		sleep 60
		sudo -n -v || true
		kill -0 "$$" || exit
	done </dev/null >/dev/null 2>&1 &
	SUDO_KEEPALIVE_PID=$!
}

authenticate_for_system_operations() {
	if ! should_authenticate_for_sudo; then
		return
	fi

	ACTIVE_TASK="Administrator authentication"
	log_line AUTH "Administrator access (sudo)"
	if sudo -v; then
		SUDO_AUTHENTICATED=true
		keep_sudo_alive
		log_status "Authentication successful"
	else
		log_error "Failed to authenticate. Please run the script again and enter your password when prompted."
	fi

	if [[ "$MODULE_SYSTEM" == "true" ]]; then
		ACTIVE_MODULE=system
		log_line AUTH "Screen-lock policy (password only if a change is needed)"
		configure_screen_lock_settings
		ACTIVE_MODULE=""
	fi
}

run_post_install_modules() {
	if [[ "$MODULE_BREW" != "true" && "$MODULE_SHELL" != "true" &&
		"$MODULE_GIT" != "true" && "$MODULE_TOOLS" != "true" ]]; then
		return
	fi

	if [[ "$MODULE_BREW" == "true" && "$MODULE_STATE_BREW" == "pending" ]]; then
		run_module brew install_homebrew_packages
	fi
	check_selected_commands
	if [[ "$MODULE_SHELL" == "true" ]]; then run_module shell configure_shell_module; fi
	if [[ "$MODULE_GIT" == "true" ]]; then run_module git configure_git_module; fi
	if [[ "$MODULE_TOOLS" == "true" ]]; then run_module tools configure_tools_module; fi
}

log_summary_module() {
	local module_name="$1"
	local enabled="$2"
	local state="${3:-pending}"
	local duration="${4:-}"
	local suffix=""
	if [[ -n "$duration" ]]; then suffix=" ($duration)"; fi

	if [[ "$enabled" == "true" ]]; then
		if [[ "$DRY_RUN" == "true" ]]; then
			log_preview "${module_name} (${state})${suffix}"
		else
			case "$state" in
			completed) log_status "${module_name}: ${state}${suffix}" ;;
			partial) log_line WARN "${module_name}: ${state}${suffix}" ;;
			failed) log_line FAIL "${module_name}: ${state}${suffix}" ;;
			*) log_line SKIP "${module_name}: not run" ;;
			esac
		fi
	fi
}

print_setup_summary() {
	local module="" enabled_var="" state_var="" state=""
	local completed=0 partial=0 failed=0 pending=0 previewed=0
	log_main "Summary ($((SECONDS - SETUP_RUN_STARTED))s)"
	for module in system brew config shell git tools; do
		enabled_var="MODULE_$(printf '%s' "$module" | tr '[:lower:]' '[:upper:]')"
		if [[ "${!enabled_var}" != "true" ]]; then continue; fi
		state_var="MODULE_STATE_$(printf '%s' "$module" | tr '[:lower:]' '[:upper:]')"
		state="${!state_var}"
		log_summary_module "$(module_label "$module")" true "$state"
		case "$state" in
		completed) completed=$((completed + 1)) ;;
		partial) partial=$((partial + 1)) ;;
		failed) failed=$((failed + 1)) ;;
		previewed) previewed=$((previewed + 1)) ;;
		*) pending=$((pending + 1)) ;;
		esac
	done
	if [[ "$DRY_RUN" == "true" ]]; then
		log_info "Result: $previewed previewed, $partial partial, $failed failed, $pending not run"
	else
		log_info "Result: $completed completed, $partial partial, $failed failed, $pending not run"
	fi
	if [[ "$SETUP_NOTE_COUNT" -gt 0 ]]; then
		log_info "Notes:"
		local note=""
		for note in "${SETUP_NOTES[@]}"; do log_info "$note"; done
	fi
}

log_manual_steps() {
	if [[ "$MODULE_SYSTEM" != "true" && "$MODULE_BREW" != "true" ]]; then
		return
	fi

	if [[ "$MODULE_SYSTEM" == "true" ]]; then
		log_manual_confirmation_section "Review Menu Bar Controls:" \
			"Open ${COLOR_PATH}System Settings > Menu Bar${COLOR_RESET}." \
			"Choose which controls appear in the menu bar and customize Control Center as needed."
	fi

	if [[ "$MODULE_BREW" == "true" ]]; then
		log_manual_confirmation_section "Recommended for Homebrew Cask updates:" \
			"Open ${COLOR_PATH}System Settings > Privacy & Security > App Management${COLOR_RESET}." \
			"Enable ${COLOR_PATH}Ghostty${COLOR_RESET} if you use it to run Homebrew upgrades."
	fi
}

finalize_setup() {
	if [[ "$MODULE_SYSTEM" == "true" || "$MODULE_CONFIG" == "true" ||
		"$MODULE_BREW" == "true" || "$MODULE_SHELL" == "true" ||
		"$MODULE_GIT" == "true" || "$MODULE_TOOLS" == "true" ]]; then
		if [[ "$DRY_RUN" == "true" ]]; then
			log_main "Setup preview completed; no changes were made."
		else
			log_main "Setup finished. Review module results below."
			if [[ "$MODULE_SYSTEM" == "true" ]]; then
				log_main "Please sign out and sign in for all system configurations to take effect"
			fi
		fi

		print_setup_summary
		log_manual_steps
	else
		log_main "No modules were selected for execution. Use --help for usage information."
	fi
}

main() {
	parse_args "$@"
	SETUP_RUN_STARTED=$SECONDS
	set -E
	trap cleanup_setup EXIT
	trap 'report_setup_failure "$?"' ERR
	preflight_setup

	log_main "Starting setup script..."
	log_execution_mode
	log_enabled_modules
	authenticate_for_system_operations

	ACTIVE_MODULE=brew
	local brew_preparation_started=$SECONDS
	run_homebrew_module
	BREW_PREPARATION_SECONDS=$((SECONDS - brew_preparation_started))
	ACTIVE_MODULE=""
	if [[ "$MODULE_SYSTEM" == "true" ]]; then run_module system run_system_module; fi
	if [[ "$MODULE_BREW" == "true" ]]; then run_module brew install_homebrew_packages; fi
	check_selected_commands
	if [[ "$MODULE_CONFIG" == "true" ]]; then run_module config run_config_module; fi
	run_post_install_modules
	finalize_setup
}

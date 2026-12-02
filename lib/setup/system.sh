#!/usr/bin/env bash

write_default_setting() {
	local domain="$1"
	local key="$2"
	local flag="$3"
	local value="$4"

	execute_with_log defaults write "${domain}" "${key}" "${flag}" "${value}"
}

apply_defaults_entries() {
	local entry=""
	local domain=""
	local key=""
	local flag=""
	local value=""

	for entry in "$@"; do
		IFS="${DEFAULTS_FIELD_SEPARATOR}" read -r domain key flag value <<<"${entry}"
		write_default_setting "${domain}" "${key}" "${flag}" "${value}"
	done
}

write_current_host_default_setting() {
	local domain="$1"
	local key="$2"
	local flag="$3"
	local value="$4"

	execute_with_log defaults -currentHost write "${domain}" "${key}" "${flag}" "${value}"
}

apply_current_host_defaults_entries() {
	local entry=""
	local domain=""
	local key=""
	local flag=""
	local value=""

	for entry in "$@"; do
		IFS="${DEFAULTS_FIELD_SEPARATOR}" read -r domain key flag value <<<"${entry}"
		write_current_host_default_setting "${domain}" "${key}" "${flag}" "${value}"
	done
}

clear_dock_persistent_apps() {
	execute_with_log defaults write com.apple.dock persistent-apps -array
}

refresh_ui_process_if_running() {
	local process_name="$1"

	if pgrep -x "${process_name}" >/dev/null 2>&1; then
		execute_with_log killall "${process_name}"
	fi
}

pmset_has_internal_battery() {
	pmset -g batt | grep -Eq 'InternalBattery|Battery'
}

pmset_supports_setting() {
	local scope="$1"
	local setting="$2"

	if pmset -g cap | grep -Eq "(^|[[:space:]])${setting}($|[[:space:]])"; then
		return 0
	fi

	if [[ "${scope}" == "-b" ]] && pmset_has_internal_battery; then
		case "${setting}" in
		displaysleep | lessbright)
			return 0
			;;
		esac
	fi

	return 1
}

apply_pmset_entries() {
	local entry=""
	local scope=""
	local setting=""
	local value=""

	for entry in "$@"; do
		IFS="${DEFAULTS_FIELD_SEPARATOR}" read -r scope setting value <<<"${entry}"

		if pmset_supports_setting "${scope}" "${setting}"; then
			execute_with_log sudo pmset "${scope}" "${setting}" "${value}"
		else
			log_warn "Skipping unsupported power setting: ${setting}"
		fi
	done
}

screen_lock_is_immediate() {
	local screen_lock_status=""

	screen_lock_status="$(sysadminctl -screenLock status 2>&1 || true)"
	[[ "${screen_lock_status}" == *"screenLock delay is immediate"* ]]
}

configure_screen_lock_settings() {
	log_task "Configuring screen lock to require the password immediately..."

	if screen_lock_is_immediate; then
		log_subtask "Screen lock already requires the password immediately"
		return
	fi

	execute_with_log sysadminctl -screenLock immediate -password -
}

configure_first_day_of_week() {
	log_task "Configuring the first day of week to Monday..."
	execute_with_log defaults write NSGlobalDomain AppleFirstWeekday -dict gregorian 2
}

startup_sound_is_disabled() {
	local current_value=""

	current_value="$(nvram StartupMute 2>/dev/null | awk '{print $2}' || true)"
	[[ "${current_value}" == "${STARTUP_SOUND_DISABLED_VALUE}" ]]
}

configure_startup_sound() {
	log_task "Disabling startup sound..."

	if startup_sound_is_disabled; then
		log_subtask "Startup sound already disabled"
		return
	fi

	execute_with_log sudo nvram "StartupMute=${STARTUP_SOUND_DISABLED_VALUE}"
}

ensure_xcode_command_line_tools() {
	if [[ "$DRY_RUN" == "true" ]]; then
		if xcode-select --print-path &>/dev/null; then
			log_task "XCode Command Line Tools already installed"
		else
			log_preview "Would install XCode Command Line Tools"
		fi
		return
	fi

	if ! xcode-select --print-path &>/dev/null; then
		log_task "Installing XCode Command Line Tools"
		if xcode-select --install &>/dev/null; then
			log_subtask "XCode Command Line Tools install initiated. Please follow the prompts."
		else
			log_warn "XCode Command Line Tools install failed to initiate"
		fi
	else
		log_task "XCode Command Line Tools already installed"
	fi
}

apply_system_defaults() {
	if [[ "$DRY_RUN" == "true" && "$VERBOSE" != "true" ]]; then
		log_task "Previewing macOS defaults changes..."
		log_preview "Would apply ${#SYSTEM_DEFAULTS[@]} macOS defaults entries"
		log_preview "Would apply ${#CURRENT_HOST_SYSTEM_DEFAULTS[@]} current-host preferences"
		log_preview "Would clear Dock persistent apps and apply ${#PMSET_SETTINGS[@]} power settings"
		log_preview "Would configure first day of week, startup sound, and screen lock"
		log_preview "Would start the screen saver after 1 hour, turn off the display after 1 hour on battery or 2 hours on AC power, and require the password immediately"
		log_preview "Would refresh Dock, ControlCenter, SystemUIServer, and MenuBarAgent when running"
		log_preview "Use --dry-run --verbose to expand every macOS settings command"
		return
	fi

	execute_with_log defaults write com.apple.finder FXInfoPanesExpanded -dict MetaData -bool true Preview -bool false
	apply_defaults_entries "${SYSTEM_DEFAULTS[@]}"
	apply_current_host_defaults_entries "${CURRENT_HOST_SYSTEM_DEFAULTS[@]}"
	clear_dock_persistent_apps
	apply_pmset_entries "${PMSET_SETTINGS[@]}"
	configure_first_day_of_week
	configure_startup_sound
	configure_screen_lock_settings

	execute_with_log killall Dock Finder
	refresh_ui_process_if_running ControlCenter
	refresh_ui_process_if_running SystemUIServer
	refresh_ui_process_if_running MenuBarAgent
}

run_system_module() {
	if [[ "$MODULE_SYSTEM" != "true" ]]; then
		log_main "Skipping macOS system defaults configuration (module disabled)"
		return
	fi

	log_main "Installing XCode Command Line Tools if needed..."
	ensure_xcode_command_line_tools

	log_main "Configuring system settings..."
	apply_system_defaults
}

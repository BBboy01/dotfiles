#!/usr/bin/env bash

assert_finalize_setup_reports_manual_system_steps() {
	local log_file
	local stripped_log_file

	log_file="$TMP_DIR/finalize.log"
	stripped_log_file="$TMP_DIR/finalize-stripped.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_main() {
			printf 'main %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			printf 'task %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		MODULE_SYSTEM=true
		MODULE_CONFIG=false
		MODULE_BREW=false
		MODULE_SHELL=false
		MODULE_GIT=false
		MODULE_TOOLS=false
		finalize_setup
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_not_contains "$stripped_log_file" "Gatekeeper"
	assert_file_not_contains "$stripped_log_file" "ACTION REQUIRED"
	assert_file_contains "$stripped_log_file" "task Review Menu Bar Controls:"
	assert_file_contains "$stripped_log_file" "subtask 1. Open System Settings > Menu Bar."
	assert_file_contains "$stripped_log_file" "subtask 2. Choose which controls appear in the menu bar and customize Control Center as needed."
}

assert_finalize_setup_reports_ghostty_app_management_recommendation_for_brew() {
	local log_file
	local stripped_log_file

	log_file="$TMP_DIR/finalize-brew.log"
	stripped_log_file="$TMP_DIR/finalize-brew-stripped.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_main() {
			printf 'main %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			printf 'task %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		MODULE_SYSTEM=false
		MODULE_CONFIG=false
		MODULE_BREW=true
		MODULE_SHELL=false
		MODULE_GIT=false
		MODULE_TOOLS=false
		finalize_setup
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_not_contains "$stripped_log_file" "ACTION REQUIRED"
	assert_file_contains "$stripped_log_file" "task Recommended for Homebrew Cask updates:"
	assert_file_contains "$stripped_log_file" "subtask 1. Open System Settings > Privacy & Security > App Management."
	assert_file_contains "$stripped_log_file" "subtask 2. Enable Ghostty if you use it to run Homebrew upgrades."
}

assert_log_manual_confirmation_section_numbers_steps() {
	local log_file
	local stripped_log_file

	log_file="$TMP_DIR/manual-confirmation.log"
	stripped_log_file="$TMP_DIR/manual-confirmation-stripped.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_task() {
			printf 'task %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_manual_confirmation_section 'Manual Confirmation Required:' \
			'Open System Settings > Menu Bar.' \
			'Choose the controls to show.'
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_contains "$stripped_log_file" "task Manual Confirmation Required:"
	assert_file_contains "$stripped_log_file" "subtask 1. Open System Settings > Menu Bar."
	assert_file_contains "$stripped_log_file" "subtask 2. Choose the controls to show."
}

assert_finalize_setup_skips_optional_window_manager_steps() {
	local log_file
	local stripped_log_file

	log_file="$TMP_DIR/finalize-tools.log"
	stripped_log_file="$TMP_DIR/finalize-tools-stripped.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_main() {
			printf 'main %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			printf 'task %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %b\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		MODULE_SYSTEM=false
		MODULE_CONFIG=false
		MODULE_BREW=false
		MODULE_SHELL=false
		MODULE_GIT=false
		MODULE_TOOLS=true
		finalize_setup
	"

	strip_ansi < "$log_file" > "$stripped_log_file"

	assert_file_not_contains "$stripped_log_file" "ACTION REQUIRED"
	assert_file_not_contains "$stripped_log_file" "Manual Confirmation Required"
	assert_file_not_contains "$stripped_log_file" "yabai"
	assert_file_not_contains "$stripped_log_file" "skhd"
}

assert_finalize_setup_skips_manual_system_steps_when_system_module_disabled() {
	local log_file

	log_file="$TMP_DIR/finalize-no-system.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		log_main() {
			printf 'main %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			printf 'task %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		MODULE_SYSTEM=false
		MODULE_CONFIG=true
		MODULE_BREW=false
		MODULE_SHELL=false
		MODULE_GIT=false
		MODULE_TOOLS=false
		DRY_RUN=false
		finalize_setup
	"

	assert_file_not_contains "$log_file" "Gatekeeper changes"
	assert_file_not_contains "$log_file" "ACTION REQUIRED"
}

#!/usr/bin/env bash

assert_configure_screen_lock_requests_immediate_password_prompt_when_needed() {
	local log_file

	log_file="$TMP_DIR/screen-lock.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		sysadminctl() {
			if [[ \"\$1 \$2\" == '-screenLock status' ]]; then
				printf '%s\n' 'screenLock delay is off'
				return
			fi
			command sysadminctl \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		configure_screen_lock_settings
	"

	assert_file_contains "$log_file" "exec sysadminctl -screenLock immediate -password -"
}

assert_configure_screen_lock_skips_when_already_immediate() {
	local log_file

	log_file="$TMP_DIR/screen-lock-immediate.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		sysadminctl() {
			if [[ \"\$1 \$2\" == '-screenLock status' ]]; then
				printf '%s\n' 'screenLock delay is immediate'
				return
			fi
			command sysadminctl \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		configure_screen_lock_settings
	"

	assert_file_contains "$log_file" "subtask Screen lock already requires the password immediately"
	assert_file_not_contains "$log_file" "exec sysadminctl -screenLock immediate -password -"
}

assert_configure_screen_lock_handles_empty_status_output() {
	local log_file

	log_file="$TMP_DIR/screen-lock-empty-status.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		sysadminctl() {
			if [[ \"\$1 \$2\" == '-screenLock status' ]]; then
				return 0
			fi
			command sysadminctl \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		configure_screen_lock_settings
	"

	assert_file_contains "$log_file" "exec sysadminctl -screenLock immediate -password -"
}

assert_configure_screen_lock_skips_when_status_is_reported_on_stderr() {
	local log_file

	log_file="$TMP_DIR/screen-lock-stderr-status.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		sysadminctl() {
			if [[ \"\$1 \$2\" == '-screenLock status' ]]; then
				printf '%s\n' '2026-03-14 20:21:36.486 sysadminctl[19996:2556049] screenLock delay is immediate' >&2
				return 0
			fi
			command sysadminctl \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		configure_screen_lock_settings
	"

	assert_file_contains "$log_file" "subtask Screen lock already requires the password immediately"
	assert_file_not_contains "$log_file" "exec sysadminctl -screenLock immediate -password -"
}

assert_configure_first_day_of_week_sets_monday() {
	local log_file

	log_file="$TMP_DIR/first-day-of-week.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		configure_first_day_of_week
	"

	assert_file_contains "$log_file" "exec defaults write NSGlobalDomain AppleFirstWeekday -dict gregorian 2"
}

assert_configure_startup_sound_skips_when_already_disabled() {
	local log_file

	log_file="$TMP_DIR/startup-sound-disabled.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		nvram() {
			if [[ \"\$1\" == 'StartupMute' ]]; then
				printf '%s\n' 'StartupMute	%01'
				return 0
			fi
			command nvram \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		log_subtask() {
			printf 'subtask %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		configure_startup_sound
	"

	assert_file_contains "$log_file" "subtask Startup sound already disabled"
	assert_file_not_contains "$log_file" "exec sudo nvram StartupMute=%01"
}

assert_configure_startup_sound_disables_when_needed() {
	local log_file

	log_file="$TMP_DIR/startup-sound-enable.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		nvram() {
			if [[ \"\$1\" == 'StartupMute' ]]; then
				return 1
			fi
			command nvram \"\$@\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_task() {
			:
		}
		configure_startup_sound
	"

	assert_file_contains "$log_file" "exec sudo nvram StartupMute=%01"
	assert_file_not_contains "$log_file" "SystemAudioVolume"
}

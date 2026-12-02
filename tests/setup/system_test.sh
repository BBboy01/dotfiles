#!/usr/bin/env bash

assert_dry_run_system_module_reports_menu_bar_review() {
	local fake_home
	local fake_dotfiles
	local output_file
	local stripped_output

	fake_home=$(create_fixture system-dry-run)
	fake_dotfiles="$fake_home/.dotfiles"
	output_file="$TMP_DIR/system-dry-run-output.txt"
	stripped_output="$TMP_DIR/system-dry-run-output-stripped.txt"

	HOME="$fake_home" bash "$fake_dotfiles/setup" --system --dry-run > "$output_file"
	strip_ansi < "$output_file" > "$stripped_output"

	assert_file_not_contains "$stripped_output" "spctl --master-disable"
	assert_file_not_contains "$stripped_output" "Gatekeeper"
	assert_file_not_contains "$stripped_output" "ACTION REQUIRED"
	assert_file_contains "$stripped_output" "Review Menu Bar Controls:"
	assert_file_contains "$stripped_output" "1. Open System Settings > Menu Bar."
}

assert_apply_system_defaults_summarizes_preview_in_dry_run() {
	local output_file
	local stripped_output
	local counts
	local system_defaults_count
	local current_host_defaults_count
	local pmset_settings_count

	output_file="$TMP_DIR/system-dry-run-summary.log"
	stripped_output="$TMP_DIR/system-dry-run-summary-stripped.log"
	counts="$(HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s %s %s\n' \"\${#SYSTEM_DEFAULTS[@]}\" \"\${#CURRENT_HOST_SYSTEM_DEFAULTS[@]}\" \"\${#PMSET_SETTINGS[@]}\"
	")"
	read -r system_defaults_count current_host_defaults_count pmset_settings_count <<<"$counts"

	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		DRY_RUN=true
		VERBOSE=false
		apply_system_defaults
	" > "$output_file"

	strip_ansi < "$output_file" > "$stripped_output"

	assert_file_contains "$stripped_output" "Previewing macOS defaults changes..."
	assert_file_contains "$stripped_output" "Would apply $system_defaults_count macOS defaults entries"
	assert_file_contains "$stripped_output" "Would apply $current_host_defaults_count current-host preferences"
	assert_file_contains "$stripped_output" "Would clear Dock persistent apps and apply $pmset_settings_count power settings"
	assert_file_contains "$stripped_output" "Would configure first day of week, startup sound, and screen lock"
	assert_file_contains "$stripped_output" "Would start the screen saver after 1 hour, turn off the display after 1 hour on battery or 2 hours on AC power, and require the password immediately"
	assert_file_contains "$stripped_output" "Would refresh Dock, ControlCenter, SystemUIServer, and MenuBarAgent when running"
	assert_file_contains "$stripped_output" "Use --dry-run --verbose to expand every macOS settings command"
	assert_file_not_contains "$stripped_output" "Would execute: defaults write com.apple.finder FXInfoPanesExpanded"
}

assert_apply_system_defaults_reports_preview_commands_in_verbose_dry_run() {
	local output_file
	local stripped_output

	output_file="$TMP_DIR/system-dry-run-preview.log"
	stripped_output="$TMP_DIR/system-dry-run-preview-stripped.log"

	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		pgrep() {
			return 0
		}
		pmset() {
			if [[ \"\$1 \$2\" == '-g cap' ]]; then
				printf '%s\n' 'Capabilities for AC Power:' ' lowpowermode' ' displaysleep'
				return
			fi
			if [[ \"\$1 \$2\" == '-g batt' ]]; then
				printf '%s\n' 'Now drawing from \"Battery Power\"' ' -InternalBattery-0 (id=1234567)\t95%; discharging;'
				return
			fi
			return 1
		}
		sysadminctl() {
			if [[ \"\$1 \$2\" == '-screenLock status' ]]; then
				printf '%s\n' 'screenLock delay is off'
				return
			fi
			return 0
		}
		nvram() {
			printf '%s\n' 'StartupMute %00'
		}
		DRY_RUN=true
		VERBOSE=true
		apply_system_defaults
	" > "$output_file"

	strip_ansi < "$output_file" > "$stripped_output"

	assert_file_contains "$stripped_output" "Would execute: defaults write com.apple.finder FXInfoPanesExpanded -dict MetaData -bool true Preview -bool false"
	assert_file_contains "$stripped_output" "Would execute: defaults write com.apple.dock persistent-apps -array"
	assert_file_contains "$stripped_output" "Would execute: sudo pmset -b lowpowermode 0"
	assert_file_contains "$stripped_output" "Would execute: sudo pmset -b displaysleep 60"
	assert_file_contains "$stripped_output" "Would execute: sudo pmset -c displaysleep 120"
	assert_file_contains "$stripped_output" "Would execute: defaults -currentHost write com.apple.screensaver idleTime -int 3600"
	assert_file_contains "$stripped_output" "Would execute: defaults write NSGlobalDomain AppleFirstWeekday -dict gregorian 2"
	assert_file_contains "$stripped_output" "Would execute: sudo nvram StartupMute=%01"
	assert_file_contains "$stripped_output" "Would execute: defaults write com.apple.controlcenter AutoHideMenuBarOption -int 0"
	assert_file_contains "$stripped_output" "Would execute: defaults write -g _HIHideMenuBar -bool true"
	assert_file_contains "$stripped_output" "Would execute: defaults write -g AppleMenuBarVisibleInFullscreen -bool false"
	assert_file_contains "$stripped_output" "Would execute: sysadminctl -screenLock immediate -password -"
	assert_file_contains "$stripped_output" "Would execute: killall Dock Finder"
	assert_file_contains "$stripped_output" "Would execute: killall ControlCenter"
	assert_file_contains "$stripped_output" "Would execute: killall SystemUIServer"
	assert_file_contains "$stripped_output" "Would execute: killall MenuBarAgent"
	assert_file_not_contains "$stripped_output" "LSQuarantine"
	assert_file_not_contains "$stripped_output" "skip-verify"
	assert_file_not_contains "$stripped_output" "QLEnableTextSelection"
	assert_file_not_contains "$stripped_output" "forceLimitAdTracking"
	assert_file_not_contains "$stripped_output" "allowIdentifierForAdvertising"
	assert_file_not_contains "$stripped_output" "defaults -currentHost write com.apple.controlcenter"
}

assert_system_preferences_include_battery_and_trackpad_tweaks() {
	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s\n' \"\${CURRENT_HOST_SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.screensaver\tidleTime\t-int\t3600'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tAppleIconAppearanceTheme\t-string\tRegularDark'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tNSGlassDiffusionSetting\t-int\t1'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tAppleShowScrollBars\t-string\tWhenScrolling'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tAppleScrollerPagingBehavior\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tcom.apple.keyboard.fnState\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tcom.apple.swipescrolldirection\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.dock\tmru-spaces\t-bool\tfalse'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.HIToolbox\tAppleDictationAutoEnable\t-int\t0'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tcom.apple.trackpad.scaling\t-float\t1.5'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.HIToolbox\tAppleFnUsageType\t-int\t0'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.AppleMultitouchTrackpad\tTrackpadRightClick\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.AppleMultitouchTrackpad\tTrackpadThreeFingerTapGesture\t-int\t0'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.driver.AppleBluetoothMultitouch.trackpad\tTrackpadRightClick\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.driver.AppleBluetoothMultitouch.trackpad\tTrackpadThreeFingerTapGesture\t-int\t0'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tcom.apple.trackpad.forceClick\t-bool\tfalse'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'-g\tshouldShowRSVPDataDetectors\t-bool\tfalse'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tHideDesktop\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tStandardHideDesktopIcons\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tEnableStandardClickToShowDesktop\t-bool\tfalse'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tAutoHide\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tStandardHideWidgets\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.WindowManager\tStageManagerHideWidgets\t-bool\ttrue'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\" | grep -Fq -- \$'com.apple.finder\tShowRecentTags\t-bool\tfalse'
		printf '%s\n' \"\${PMSET_SETTINGS[@]}\" | grep -Fq -- \$'-b\tlowpowermode\t0'
		printf '%s\n' \"\${PMSET_SETTINGS[@]}\" | grep -Fq -- \$'-b\tlessbright\t0'
		printf '%s\n' \"\${PMSET_SETTINGS[@]}\" | grep -Fq -- \$'-b\tdisplaysleep\t60'
		printf '%s\n' \"\${PMSET_SETTINGS[@]}\" | grep -Fq -- \$'-c\tdisplaysleep\t120'
	"
}

assert_system_preferences_skip_default_battery_and_drag_settings() {
	local setup_copy
	local current_host_copy

	setup_copy="$TMP_DIR/setup-values.txt"
	current_host_copy="$TMP_DIR/current-host-values.txt"

	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s\n' \"\${SYSTEM_DEFAULTS[@]}\"
	" > "$setup_copy"

	HOME="$TMP_DIR/home" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		printf '%s\n' \"\${CURRENT_HOST_SYSTEM_DEFAULTS[@]}\"
	" > "$current_host_copy"

	assert_file_not_contains "$setup_copy" $'com.apple.AppleMultitouchTrackpad\tTrackpadThreeFingerDrag\t-bool\ttrue'
	assert_file_not_contains "$setup_copy" $'com.apple.driver.AppleBluetoothMultitouch.trackpad\tTrackpadThreeFingerDrag\t-bool\ttrue'
	assert_file_not_contains "$setup_copy" $'com.apple.controlcenter\tBatteryShowPercentage\t-bool\ttrue'
	assert_file_not_contains "$current_host_copy" $'com.apple.controlcenter\tBatteryShowPercentage\t-bool\ttrue'
}

assert_apply_current_host_defaults_writes_screensaver_timeout() {
	local log_file

	log_file="$TMP_DIR/current-host-defaults.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		defaults() {
			printf 'defaults %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		apply_current_host_defaults_entries \"\${CURRENT_HOST_SYSTEM_DEFAULTS[@]}\"
	"

	assert_file_contains "$log_file" "defaults -currentHost write com.apple.screensaver idleTime -int 3600"
	assert_file_not_contains "$log_file" "com.apple.controlcenter"
}

assert_apply_system_defaults_refreshes_menu_bar_processes() {
	local log_file

	log_file="$TMP_DIR/system-defaults.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		defaults() {
			printf 'defaults %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		pgrep() {
			return 0
		}
		log_task() {
			:
		}
		pmset() {
			if [[ \"\$1 \$2\" == '-g cap' ]]; then
				printf '%s\n' 'Capabilities for AC Power:' ' lowpowermode' ' displaysleep'
				return
			fi
			if [[ \"\$1 \$2\" == '-g batt' ]]; then
				printf '%s\n' 'Now drawing from \"AC Power\"' ' -InternalBattery-0 (id=1234567)\t95%; charging;'
				return
			fi
			return 1
		}
		DRY_RUN=false
		apply_system_defaults
	"

	assert_file_contains "$log_file" "exec killall Dock Finder"
	assert_file_contains "$log_file" "exec defaults -currentHost write com.apple.screensaver idleTime -int 3600"
	assert_file_contains "$log_file" "exec killall ControlCenter"
	assert_file_contains "$log_file" "exec killall SystemUIServer"
	assert_file_contains "$log_file" "exec killall MenuBarAgent"
	assert_file_contains "$log_file" "exec defaults write com.apple.controlcenter AutoHideMenuBarOption -int 0"
	assert_file_contains "$log_file" "exec defaults write -g AppleMenuBarVisibleInFullscreen -bool false"
	assert_file_not_contains "$log_file" "skip-verify"
	assert_file_not_contains "$log_file" "LSQuarantine"
}

assert_apply_system_defaults_clears_persistent_dock_apps() {
	local log_file

	log_file="$TMP_DIR/dock-persistent-apps.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		defaults() {
			printf 'defaults %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		pgrep() {
			return 1
		}
		log_task() {
			:
		}
		pmset() {
			if [[ \"\$1 \$2\" == '-g cap' ]]; then
				printf '%s\n' 'Capabilities for AC Power:' ' lowpowermode' ' displaysleep'
				return
			fi
			if [[ \"\$1 \$2\" == '-g batt' ]]; then
				printf '%s\n' 'Now drawing from \"AC Power\"' ' -InternalBattery-0 (id=1234567)\t95%; charging;'
				return
			fi
			return 1
		}
		DRY_RUN=false
		apply_system_defaults
	"

	assert_file_contains "$log_file" "exec defaults write com.apple.dock persistent-apps -array"
	assert_file_not_contains "$log_file" "defaults write com.apple.dock persistent-others"
}

assert_apply_pmset_entries_writes_supported_battery_settings() {
	local log_file

	log_file="$TMP_DIR/pmset.log"

	HOME="$TMP_DIR/home" LOG_FILE="$log_file" bash -lc "
		set -euo pipefail
		source '$ROOT_DIR/setup'
		execute_with_log() {
			printf 'exec %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		log_warn() {
			printf 'warn %s\n' \"\$*\" >> \"\$LOG_FILE\"
		}
		pmset() {
			if [[ \"\$1 \$2\" == '-g cap' ]]; then
				printf '%s\n' 'Capabilities for AC Power:' ' lowpowermode' ' displaysleep'
				return
			fi
			if [[ \"\$1 \$2\" == '-g batt' ]]; then
				printf '%s\n' 'Now drawing from \"AC Power\"' ' -InternalBattery-0 (id=1234567)\t95%; charging;'
				return
			fi
			return 1
		}
		apply_pmset_entries \"\${PMSET_SETTINGS[@]}\"
	"

	assert_file_contains "$log_file" "exec sudo pmset -b lowpowermode 0"
	assert_file_contains "$log_file" "exec sudo pmset -b lessbright 0"
	assert_file_contains "$log_file" "exec sudo pmset -b displaysleep 60"
	assert_file_contains "$log_file" "exec sudo pmset -c displaysleep 120"
	assert_file_not_contains "$log_file" "warn "
}

#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
export ROOT_DIR TMP_DIR
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/home"
export HOME="$TMP_DIR/home"

assert_authentication_precedes_installation() {
	bash -c '
		source "$ROOT_DIR/setup"
		preflight_setup() { :; }
		check_selected_commands() { :; }
		keep_sudo_alive() { :; }
		sudo() { [[ "$*" == -v ]] || return 1; printf "sudo\n" >> "$TMP_DIR/order"; }
		sysadminctl() {
			if [[ "$*" == "-screenLock status" ]]; then
				printf "screenLock delay is off\n"
			else
				[[ "$*" == "-screenLock immediate -password -" ]] || return 1
				printf "screen-lock\n" >> "$TMP_DIR/order"
			fi
		}
		run_system_module() { [[ "$(sed -n 3p "$TMP_DIR/order")" == bootstrap ]]; }
		run_homebrew_module() {
			[[ "$(sed -n 1p "$TMP_DIR/order")" == sudo ]]
			[[ "$(sed -n 2p "$TMP_DIR/order")" == screen-lock ]]
			printf "bootstrap\n" >> "$TMP_DIR/order"
		}
		install_homebrew_packages() { :; }
		run_config_module() { :; }
		run_post_install_modules() { :; }
		finalize_setup() { :; }
		main
	' >"$TMP_DIR/order-output"
}

assert_keepalive_survives_invalidated_credentials() {
	bash -c '
		source "$ROOT_DIR/setup"
		sleep_count=0
		sudo_count=0
		sleep() {
			sleep_count=$((sleep_count + 1))
			if [[ "$sleep_count" -gt 2 ]]; then exit 0; fi
		}
		sudo() {
			sudo_count=$((sudo_count + 1))
			printf "%s\n" "$*" >> "$TMP_DIR/keepalive"
			[[ "$sudo_count" -gt 1 ]]
		}
		keep_sudo_alive
		wait "$SUDO_KEEPALIVE_PID"
		[[ "$(wc -l < "$TMP_DIR/keepalive" | tr -d " ")" == 2 ]]
	'
}

assert_homebrew_reuses_only_validated_authorization() {
	bash -c '
		source "$ROOT_DIR/setup"
		MODULE_SYSTEM=false
		keep_sudo_alive() { :; }
		sudo() { [[ "$*" == -v ]]; }
		eval_homebrew_shellenv() { :; }
		brew() {
			[[ "${HOMEBREW_SUDO_CHECKED:-}" == 1 ]] || return 1
			printf "%s\n" "$*" >> "$TMP_DIR/brew"
		}
		unset HOMEBREW_SUDO_CHECKED
		authenticate_for_system_operations
		install_homebrew_packages
		[[ -z "${HOMEBREW_SUDO_CHECKED+x}" ]]
		[[ "$(wc -l < "$TMP_DIR/brew" | tr -d " ")" == 3 ]]
	' >"$TMP_DIR/brew-output"

	bash -c '
		source "$ROOT_DIR/setup"
		eval_homebrew_shellenv() { :; }
		brew() { [[ -z "${HOMEBREW_SUDO_CHECKED:-}" ]]; }
		unset HOMEBREW_SUDO_CHECKED
		install_homebrew_packages
	' >"$TMP_DIR/unauthenticated-output"
}

assert_homebrew_bootstrap_does_not_prompt_again() {
	bash -c '
		source "$ROOT_DIR/setup"
		MODULE_SYSTEM=false
		keep_sudo_alive() { :; }
		sudo() { [[ "$*" == -v ]]; }
		command() {
			if [[ "$*" == "-v brew" ]]; then return 1; fi
			builtin command "$@"
		}
		curl() {
			printf "test \"\${NONINTERACTIVE:-}\" = 1 && test \"\${HOMEBREW_SUDO_CHECKED:-}\" = 1\n"
		}
		authenticate_for_system_operations
		run_homebrew_module
	' >"$TMP_DIR/bootstrap-output"
}

assert_homebrew_bootstrap_stops_on_download_failure() {
	local exit_code=0
	bash -c '
		source "$ROOT_DIR/setup"
		command() {
			if [[ "$*" == "-v brew" ]]; then return 1; fi
			builtin command "$@"
		}
		curl() { return 22; }
		run_homebrew_module
		printf "unexpected continuation\n"
	' >"$TMP_DIR/download-failure-output" 2>&1 || exit_code=$?
	[[ "$exit_code" -ne 0 ]]
	grep -Fq 'Unable to download Homebrew installer' "$TMP_DIR/download-failure-output"
}

assert_failed_authentication_stops_before_installation() {
	local exit_code=0
	bash -c '
		source "$ROOT_DIR/setup"
		preflight_setup() { :; }
		sudo() { return 1; }
		keep_sudo_alive() { touch "$TMP_DIR/unexpected-keepalive"; }
		run_homebrew_module() { touch "$TMP_DIR/unexpected-installation"; }
		main --brew
	' >"$TMP_DIR/auth-failure-output" 2>&1 || exit_code=$?
	[[ "$exit_code" -ne 0 ]]
	grep -Fq 'Failed to authenticate' "$TMP_DIR/auth-failure-output"
	[[ ! -e "$TMP_DIR/unexpected-keepalive" && ! -e "$TMP_DIR/unexpected-installation" ]]
}

assert_shell_change_uses_authorization_and_real_login_shell() {
	bash -c '
		source "$ROOT_DIR/setup"
		expected_fish_bin=/opt/homebrew/bin/fish
		command() {
			if [[ "$*" == "-v fish" ]]; then printf "%s\n" "$expected_fish_bin"; return; fi
			builtin command "$@"
		}
		expected_user_name="$(id -un)"
		printf "/bin/zsh\n" > "$TMP_DIR/login-shell"
		grep() { return 0; }
		dscl() {
			[[ "$*" == ". -read /Users/$expected_user_name UserShell" ]] || return 1
			printf "UserShell: %s\n" "$(< "$TMP_DIR/login-shell")"
		}
		sudo() {
			[[ "$*" == "chsh -s $expected_fish_bin $expected_user_name" ]] || return 1
			printf "%s\n" "$expected_fish_bin" > "$TMP_DIR/login-shell"
			printf "changed\n" >> "$TMP_DIR/chsh"
		}
		chsh() { return 1; }
		SHELL="$expected_fish_bin"
		configure_shell_module
		SHELL=/bin/zsh
		configure_shell_module
		[[ "$(< "$TMP_DIR/login-shell")" == "$expected_fish_bin" ]]
		[[ "$(wc -l < "$TMP_DIR/chsh" | tr -d " ")" == 1 ]]
	' >"$TMP_DIR/shell-output"
}

assert_dry_run_does_not_authenticate() {
	bash -c '
		source "$ROOT_DIR/setup"
		sudo() { printf "unexpected sudo\n" > "$TMP_DIR/unexpected"; return 1; }
		sysadminctl() { printf "unexpected sysadminctl\n" > "$TMP_DIR/unexpected"; return 1; }
		run_system_module() { :; }
		run_homebrew_module() { :; }
		install_homebrew_packages() { :; }
		run_post_install_modules() { :; }
		finalize_setup() { :; }
		main --dry-run --system --brew
		[[ ! -e "$TMP_DIR/unexpected" ]]
	' >"$TMP_DIR/dry-run-output"
}

if [[ $# -eq 0 ]]; then
	set -- \
		assert_authentication_precedes_installation \
		assert_keepalive_survives_invalidated_credentials \
		assert_homebrew_reuses_only_validated_authorization \
		assert_homebrew_bootstrap_does_not_prompt_again \
		assert_homebrew_bootstrap_stops_on_download_failure \
		assert_failed_authentication_stops_before_installation \
		assert_shell_change_uses_authorization_and_real_login_shell \
		assert_dry_run_does_not_authenticate
fi

for test_case in "$@"; do
	"$test_case"
	printf 'PASS %s\n' "$test_case"
done

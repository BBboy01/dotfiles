#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
export ROOT_DIR TMP_DIR
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/verbose-home"

assert_commands_keep_output_and_input_without_default_echo() {
	bash -c '
		source "$ROOT_DIR/setup"
		read_value() {
			IFS= read -r value
			printf "native output: %s\n" "$value"
			printf "native warning\n" >&2
		}
		execute_with_log read_value <<<"answer"
	' >"$TMP_DIR/command-output" 2>&1
	grep -Fq 'native output: answer' "$TMP_DIR/command-output"
	grep -Fq 'native warning' "$TMP_DIR/command-output"
	! grep -Fq 'EXECUTING:' "$TMP_DIR/command-output"
}

assert_verbose_shows_commands_without_shell_trace() {
	HOME="$TMP_DIR/verbose-home" bash -c '
		source "$ROOT_DIR/setup"
		main --git --verbose
	' >"$TMP_DIR/verbose-output" 2>&1
	grep -Fq 'git config --global core.editor nvim' "$TMP_DIR/verbose-output"
	! grep -Eq '^\++ ' "$TMP_DIR/verbose-output"
}

assert_modules_are_numbered_and_report_duration() {
	HOME="$TMP_DIR/numbered-home" bash -c '
		source "$ROOT_DIR/setup"
		main --config --git --dry-run
	' >"$TMP_DIR/numbered-output" 2>&1
	grep -Fq '[1/2] Config Linking' "$TMP_DIR/numbered-output"
	grep -Fq '[2/2] Git Configuration' "$TMP_DIR/numbered-output"
	grep -Eq 'Git Configuration.*[0-9]+s' "$TMP_DIR/numbered-output"
	if grep -Fq '✅' "$TMP_DIR/numbered-output"; then return 1; fi
	[[ ! -e "$TMP_DIR/numbered-home" ]]
}

assert_failure_preserves_exit_code_and_reports_context() {
	local exit_code=0
	HOME="$TMP_DIR/failure-home" bash -c '
		source "$ROOT_DIR/setup"
		configure_git_module() {
			log_task "Writing Git configuration"
			execute_with_log bash -c "printf native-failure >&2; exit 42"
		}
		main --git
	' >"$TMP_DIR/failure-output" 2>&1 || exit_code=$?
	[[ "$exit_code" == 42 ]]
	grep -Fq 'native-failure' "$TMP_DIR/failure-output"
	grep -Fq 'Git Configuration: failed' "$TMP_DIR/failure-output"
	grep -Fq 'Writing Git configuration' "$TMP_DIR/failure-output"
	grep -Fq 'exit 42' "$TMP_DIR/failure-output"
	grep -Fq 'Command: bash -c' "$TMP_DIR/failure-output"
	! grep -Fq 'Setup finished.' "$TMP_DIR/failure-output"
}

assert_partial_summary_keeps_skip_reasons() {
	bash -c '
		source "$ROOT_DIR/setup"
		disable_all_modules
		MODULE_TOOLS=true
		ACTIVE_MODULE=tools
		log_skip "Browser installation skipped: test constraint"
		set_module_state tools partial
		ACTIVE_MODULE=""
		finalize_setup
	' >"$TMP_DIR/partial-output" 2>&1
	grep -Fq 'Developer Tooling: partial' "$TMP_DIR/partial-output"
	grep -Fq 'Notes:' "$TMP_DIR/partial-output"
	[[ "$(grep -Fc 'Browser installation skipped: test constraint' "$TMP_DIR/partial-output")" == 2 ]]
}

assert_links_are_summarized_and_verbose_expands_details() {
	HOME="$TMP_DIR/link-home" bash -c '
		source "$ROOT_DIR/setup"
		mkdir -p "$TMP_DIR/link-source" "$TMP_DIR/link-target"
		printf "source\n" > "$TMP_DIR/link-source/example"
		printf "existing\n" > "$TMP_DIR/link-target/example"
		symlink_first_level_items "$TMP_DIR/link-source" "$TMP_DIR/link-target" Config true
		symlink_first_level_items "$TMP_DIR/link-source" "$TMP_DIR/link-target" Config true
		VERBOSE=true
		symlink_first_level_items "$TMP_DIR/link-source" "$TMP_DIR/link-target" Config true >"$TMP_DIR/link-verbose-output"
	' >"$TMP_DIR/link-output" 2>&1
	grep -Fq 'Config: 1 linked, 0 already linked, 1 backed up' "$TMP_DIR/link-output"
	grep -Fq 'Config: 0 linked, 1 already linked, 0 backed up' "$TMP_DIR/link-output"
	if grep -Fq 'Creating symlink:' "$TMP_DIR/link-output"; then return 1; fi
	grep -Fq 'Already linked:' "$TMP_DIR/link-verbose-output"
}

assert_optional_probes_do_not_report_false_failures() {
	HOME="$TMP_DIR/probe-home" bash "$ROOT_DIR/setup" --tools --dry-run \
		>"$TMP_DIR/probe-output" 2>"$TMP_DIR/probe-errors"
	[[ ! -s "$TMP_DIR/probe-errors" ]]
	grep -Fq 'Developer Tooling (partial)' "$TMP_DIR/probe-output"
	grep -Fq 'Result: 0 previewed, 1 partial, 0 failed, 0 not run' "$TMP_DIR/probe-output"
}

assert_substitution_failure_is_reported_once() {
	local exit_code=0
	HOME="$TMP_DIR/substitution-home" bash -c '
		source "$ROOT_DIR/setup"
		configure_git_module() {
			log_task "Reading Git configuration"
			local value=""
			value=$(execute_with_log bash -c "exit 37")
			printf "unexpected continuation: %s\n" "$value"
		}
		main --git
	' >"$TMP_DIR/substitution-output" 2>&1 || exit_code=$?
	[[ "$exit_code" == 37 ]]
	[[ "$(grep -Fc 'Setup stopped' "$TMP_DIR/substitution-output")" == 1 ]]
	grep -Fq 'Git Configuration: failed' "$TMP_DIR/substitution-output"
	! grep -Fq 'unexpected continuation:' "$TMP_DIR/substitution-output"
}

assert_setup_only_writes_requested_configuration() {
	local mode=""
	for mode in normal verbose; do
		mkdir -p "$TMP_DIR/$mode-home"
		local -a options=(--git)
		if [[ "$mode" == verbose ]]; then options+=(--verbose); fi
		HOME="$TMP_DIR/$mode-home" XDG_STATE_HOME="$TMP_DIR/$mode-state" \
			bash "$ROOT_DIR/setup" "${options[@]}" >"$TMP_DIR/$mode-output" 2>&1
		[[ "$(HOME="$TMP_DIR/$mode-home" git config --global core.editor)" == nvim ]]
		[[ ! -e "$TMP_DIR/$mode-state" ]]
		[[ -z "$(find "$TMP_DIR/$mode-home" -mindepth 1 -maxdepth 1 ! -name .gitconfig -print)" ]]
		if grep -Fq 'Log:' "$TMP_DIR/$mode-output"; then return 1; fi
	done
}

assert_optional_command_preserves_failure_status() {
	bash -c '
		source "$ROOT_DIR/setup"
		if execute_with_log bash -c "exit 23"; then
			exit 1
		else
			[[ "$?" == 23 ]]
		fi
	'
}

assert_homebrew_duration_includes_preparation() {
	bash -c '
		source "$ROOT_DIR/setup"
		preflight_setup() { :; }
		authenticate_for_system_operations() { :; }
		check_selected_commands() { :; }
		run_homebrew_module() { SECONDS=$((SECONDS + 9)); }
		install_homebrew_packages() { SECONDS=$((SECONDS + 4)); }
		main --brew
	' >"$TMP_DIR/brew-duration-output" 2>&1
	grep -Fq 'Homebrew & Apps: completed (13s)' "$TMP_DIR/brew-duration-output"
}

if [[ $# -eq 0 ]]; then
	set -- \
		assert_commands_keep_output_and_input_without_default_echo \
		assert_verbose_shows_commands_without_shell_trace \
		assert_modules_are_numbered_and_report_duration \
		assert_failure_preserves_exit_code_and_reports_context \
		assert_partial_summary_keeps_skip_reasons \
		assert_links_are_summarized_and_verbose_expands_details \
		assert_optional_probes_do_not_report_false_failures \
		assert_substitution_failure_is_reported_once \
		assert_setup_only_writes_requested_configuration \
		assert_optional_command_preserves_failure_status \
		assert_homebrew_duration_includes_preparation
fi

for test_case in "$@"; do
	"$test_case"
	printf 'PASS %s\n' "$test_case"
done

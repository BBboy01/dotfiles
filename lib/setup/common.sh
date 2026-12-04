#!/usr/bin/env bash

log_line() {
	local level="$1"
	shift
	local label_color="$COLOR_MUTED"
	local text_color="$COLOR_RESET"
	case "$level" in
	RUN | AUTH) label_color="$COLOR_MAIN" ;;
	WARN) label_color="$COLOR_WARNING" ;;
	FAIL) label_color="$COLOR_ERROR" ;;
	INFO | CMD) text_color="$COLOR_MUTED" ;;
	esac
	if [[ "$VERBOSE" == "true" ]]; then
		printf '%b[%s]%b ' "$COLOR_MUTED" "$(date +'%H:%M:%S')" "$COLOR_RESET"
	fi
	printf '  %b%-9s%b  %b%b%b\n' "$label_color" "[$level]" "$COLOR_RESET" "$text_color" "$*" "$COLOR_RESET"
}

log_info() {
	log_line INFO "$*"
}

record_setup_note() {
	SETUP_NOTES[SETUP_NOTE_COUNT]="$*"
	SETUP_NOTE_COUNT=$((SETUP_NOTE_COUNT + 1))
}

log_warn() {
	log_line WARN "$*"
	record_setup_note "WARN $(module_label "${ACTIVE_MODULE:-setup}"): $*"
}

log_skip() {
	log_line SKIP "$*"
	record_setup_note "SKIP $(module_label "${ACTIVE_MODULE:-setup}"): $*"
}

log_error() {
	log_line FAIL "$*" >&2
	report_setup_failure 1
}

log_detail() {
	if [[ "$VERBOSE" == "true" ]]; then
		log_line CMD "$*"
	fi
}

log_main() {
	printf '\n%b\n' "${COLOR_MAIN}$*${COLOR_RESET}"
}

log_task() {
	ACTIVE_TASK="$*"
	ACTIVE_COMMAND=""
	log_line RUN "$*"
}

log_subtask() {
	log_info "$*"
}

log_status() {
	log_line OK "$*"
}

log_preview() {
	log_line PREVIEW "$*"
}

module_label() {
	case "$1" in
	system) printf 'macOS System Defaults' ;;
	brew) printf 'Homebrew & Apps' ;;
	config) printf 'Config Linking' ;;
	shell) printf 'Shell Configuration' ;;
	git) printf 'Git Configuration' ;;
	tools) printf 'Developer Tooling' ;;
	*) printf 'Setup' ;;
	esac
}

log_manual_confirmation_section() {
	local section_title="$1"
	shift
	local step=""
	local step_number=1

	log_task "$section_title"
	for step in "$@"; do
		log_subtask "${step_number}. ${step}"
		step_number=$((step_number + 1))
	done
}

count_first_level_items() {
	local source_dir="$1"

	find "$source_dir" -mindepth 1 -maxdepth 1 | wc -l | tr -d '[:space:]'
}

count_brewfile_entries() {
	local brewfile_path="$1"
	local entry_type="$2"

	awk -v entry_type="$entry_type" '
		$0 ~ "^[[:space:]]*" entry_type "[[:space:]]+\"" { count++ }
		END { print count + 0 }
	' "$brewfile_path"
}

preview_brewfile_entries() {
	local brewfile_path="$1"
	local entry_type=""
	local entry_name=""
	local entry_label=""

	while IFS=$'\t' read -r entry_type entry_name; do
		if [[ -z "$entry_type" || -z "$entry_name" ]]; then
			continue
		fi

		if [[ "$entry_type" == "brew" ]]; then
			entry_label="formula"
		else
			entry_label="cask"
		fi

		log_preview "Would install ${entry_label}: ${COLOR_PATH}${entry_name}${COLOR_RESET}"
	done < <(
		awk '
			/^[[:space:]]*(brew|cask)[[:space:]]+"/ {
				line = $0
				sub(/^[[:space:]]*/, "", line)
				entry_type = line
				sub(/[[:space:]].*$/, "", entry_type)
				sub(/^[[:space:]]*(brew|cask)[[:space:]]+"/, "", line)
				sub(/".*$/, "", line)
				printf "%s\t%s\n", entry_type, line
			}
		' "$brewfile_path"
	)
}

render_command() {
	local rendered_command=""
	local arg=""
	local escaped_arg=""

	for arg in "$@"; do
		printf -v escaped_arg '%q' "$arg"
		rendered_command+="${rendered_command:+ }${escaped_arg}"
	done

	printf '%s\n' "$rendered_command"
}

execute_with_log() {
	local cmd="$1"
	shift
	local rendered_command=""
	local exit_code=0

	rendered_command="$(render_command "$cmd" "$@")"

	if [[ "$DRY_RUN" != "true" ]]; then
		ACTIVE_COMMAND="$rendered_command"
		log_detail "$rendered_command"
		"$cmd" "$@"
		exit_code=$?
		ACTIVE_COMMAND=""
		return "$exit_code"
	else
		log_preview "Would execute: ${COLOR_CMD}${rendered_command}${COLOR_RESET}"
	fi
}

set_module_state() {
	local module_name="$1"
	local state="$2"

	case "$module_name" in
	system) MODULE_STATE_SYSTEM="$state" ;;
	config) MODULE_STATE_CONFIG="$state" ;;
	brew) MODULE_STATE_BREW="$state" ;;
	shell) MODULE_STATE_SHELL="$state" ;;
	git) MODULE_STATE_GIT="$state" ;;
	tools) MODULE_STATE_TOOLS="$state" ;;
	*) log_error "Unknown module state: ${module_name}" ;;
	esac
}

run_module() {
	local module_name="$1"
	shift
	ACTIVE_MODULE="$module_name"
	ACTIVE_TASK=""
	ACTIVE_COMMAND=""
	local module_started=$SECONDS
	if [[ "$module_name" == brew ]]; then
		module_started=$((module_started - BREW_PREPARATION_SECONDS))
	fi
	local label=""
	label="$(module_label "$module_name")"
	SETUP_STAGE_INDEX=$((SETUP_STAGE_INDEX + 1))
	log_main "[$SETUP_STAGE_INDEX/$SETUP_STAGE_TOTAL] $label"
	"$@"
	# Helpers can mark a module partial when an optional step was skipped.
	local state_var=""
	state_var="MODULE_STATE_$(printf '%s' "$module_name" | tr '[:lower:]' '[:upper:]')"
	if [[ "${!state_var}" == "pending" ]]; then
		if [[ "$DRY_RUN" == "true" ]]; then
			set_module_state "$module_name" previewed
		else
			set_module_state "$module_name" completed
		fi
	fi
	log_summary_module "$label" true "${!state_var}" "$((SECONDS - module_started))s"
	ACTIVE_MODULE=""
	ACTIVE_TASK=""
	ACTIVE_COMMAND=""
}

require_command() {
	if ! command -v "$1" >/dev/null 2>&1; then
		log_error "Required command missing: $1. Install it first or enable --brew."
	fi
}

preflight_setup() {
	if [[ -x "$BREW_PREFIX/bin/brew" && "$DRY_RUN" != "true" ]]; then
		eval_homebrew_shellenv
	fi
	if [[ "$MODULE_CONFIG" == "true" ]]; then
		[[ -d "$DOTFILES_DIR/config" && -d "$DOTFILES_DIR/link" ]] || log_error "Missing config/ or link/ in $DOTFILES_DIR"
	fi
	if [[ "$MODULE_BREW" == "true" ]]; then
		[[ -f "$DOTFILES_DIR/Brewfile" ]] || log_error "Missing Brewfile in $DOTFILES_DIR"
	fi
	if [[ "$DRY_RUN" == "true" || "$MODULE_BREW" == "true" ]]; then
		return
	fi
	check_selected_commands
}

check_selected_commands() {
	if [[ "$DRY_RUN" == "true" ]]; then return; fi
	if [[ "$MODULE_SHELL" == "true" ]]; then require_command fish; fi
	if [[ "$MODULE_GIT" == "true" ]]; then require_command git; fi
	if [[ "$MODULE_TOOLS" == "true" ]]; then
		local tool=""
		for tool in git tmux curl mise corepack rtk agent-browser; do
			require_command "$tool"
		done
	fi
}

cleanup_setup() {
	if [[ -n "$SUDO_KEEPALIVE_PID" ]]; then kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true; fi
}

report_setup_failure() {
	local exit_code="$1"
	# Bash 3.2 also inherits ERR inside optional command-substitution probes.
	if [[ "$BASH_SUBSHELL" -gt 0 ]]; then exit "$exit_code"; fi
	if [[ "$FAILURE_REPORTED" == "true" ]]; then exit "$exit_code"; fi
	FAILURE_REPORTED=true
	trap - ERR
	if [[ -n "$ACTIVE_MODULE" ]]; then
		set_module_state "$ACTIVE_MODULE" failed
	fi
	printf '\n' >&2
	log_line FAIL "Setup stopped (exit $exit_code)" >&2
	if [[ -n "$ACTIVE_TASK" ]]; then log_info "Task: $ACTIVE_TASK"; fi
	if [[ -n "$ACTIVE_COMMAND" ]]; then log_info "Command: $ACTIVE_COMMAND"; fi
	print_setup_summary
	exit "$exit_code"
}

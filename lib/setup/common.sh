#!/usr/bin/env bash

log_info() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_INFO}INFO${COLOR_RESET}    $*"
}

log_warn() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_WARNING}⚠️ ${COLOR_RESET} $*"
}

log_error() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_ERROR}❌${COLOR_RESET}   $*" \
		>&2
	if [[ -n "$ACTIVE_MODULE" ]]; then
		set_module_state "$ACTIVE_MODULE" failed
		log_warn "Module failed: $ACTIVE_MODULE"
	fi
	exit 1
}

log_main() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_MAIN}⚙️ ${COLOR_RESET}    ${INDENT_LVL0}$*"
}

log_task() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_TASK}📋${COLOR_RESET}    ${INDENT_LVL1}$*"
}

log_subtask() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_TASK}📝${COLOR_RESET}     ${INDENT_LVL2}$*"
}

log_status() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_STATUS}✅${COLOR_RESET}  ${INDENT_LVL3}$*"
}

log_preview() {
	printf '%b\n' \
		"${COLOR_TIMESTAMP}[$(date +'%Y-%m-%d %H:%M:%S')]${COLOR_RESET} ${COLOR_STATUS}PREVIEW${COLOR_RESET} ${INDENT_LVL2}$*"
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

	rendered_command="$(render_command "$cmd" "$@")"

	if [[ "$DRY_RUN" != "true" ]]; then
		log_task "EXECUTING: ${COLOR_CMD}${rendered_command}${COLOR_RESET}"
		"$cmd" "$@"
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
	ACTIVE_MODULE=""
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
	if [[ -n "$ACTIVE_MODULE" ]]; then
		set_module_state "$ACTIVE_MODULE" failed
		log_warn "Module failed: $ACTIVE_MODULE (exit $exit_code)"
	fi
	exit "$exit_code"
}

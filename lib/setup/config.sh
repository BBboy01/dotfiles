#!/usr/bin/env bash

backup_existing_target() {
	local target_item="$1"
	local backup_path=""
	backup_path="${target_item}.backup.$(date +%Y%m%d%H%M%S)"
	local suffix=0

	if [[ -e "$target_item" || -L "$target_item" ]]; then
		while [[ -e "$backup_path" || -L "$backup_path" ]]; do
			suffix=$((suffix + 1))
			backup_path="${target_item}.backup.$(date +%Y%m%d%H%M%S).${suffix}"
		done
		log_detail "Backing up ${COLOR_PATH}${target_item}${COLOR_RESET} to ${COLOR_PATH}${backup_path}${COLOR_RESET}"
		execute_with_log mv "$target_item" "$backup_path"
	fi
}

symlink_first_level_items() {
	local source_dir="$1"
	local target_dir="$2"
	local source_label="$3"
	local should_create_target_dir="$4"
	local item_count=""
	local item=""
	local item_name=""
	local target_item=""
	local linked_count=0 already_linked_count=0 backup_count=0

	if [[ "$DRY_RUN" != "true" ]]; then
		if [[ "$should_create_target_dir" == "true" ]]; then
			mkdir -p "$target_dir"
		fi
	else
		if [[ "$should_create_target_dir" == "true" ]]; then
			log_preview "Would create directory: ${COLOR_PATH}${target_dir}${COLOR_RESET}"
		fi
	fi

	if [[ "$DRY_RUN" == "true" && "$VERBOSE" != "true" ]]; then
		item_count="$(count_first_level_items "$source_dir")"
		log_preview \
			"Would symlink ${item_count} item(s) from ${COLOR_PATH}${source_dir}${COLOR_RESET} to ${COLOR_PATH}${target_dir}${COLOR_RESET}"
	fi

	while IFS= read -r -d '' item; do
		if [[ -e "$item" || -L "$item" ]]; then
			item_name="$(basename "$item")"
			target_item="${target_dir}/${item_name}"
			if [[ -L "$target_item" && "$target_item" -ef "$item" ]]; then
				log_detail "Already linked: ${COLOR_PATH}${target_item}${COLOR_RESET}"
				already_linked_count=$((already_linked_count + 1))
				continue
			fi
			if [[ -e "$target_item" || -L "$target_item" ]]; then
				backup_count=$((backup_count + 1))
			fi
			backup_existing_target "$target_item"

			if [[ "$DRY_RUN" != "true" ]]; then
				log_detail \
					"Creating symlink: ${COLOR_PATH}${item}${COLOR_RESET} ${COLOR_ARROW}->${COLOR_RESET} ${COLOR_PATH}${target_item}${COLOR_RESET}"
				execute_with_log ln -s "$item" "$target_item"
				linked_count=$((linked_count + 1))
			else
				if [[ "$VERBOSE" != "true" ]]; then continue; fi
				log_preview \
					"Would symlink: ${COLOR_PATH}${item}${COLOR_RESET} ${COLOR_ARROW}->${COLOR_RESET} ${COLOR_PATH}${target_item}${COLOR_RESET}"
			fi
		else
			log_warn "${source_label} source does not exist: ${COLOR_PATH}${item}${COLOR_RESET}"
		fi
	done < <(find "$source_dir" -mindepth 1 -maxdepth 1 -print0)
	if [[ "$DRY_RUN" != "true" ]]; then
		log_status "${source_label}: $linked_count linked, $already_linked_count already linked, $backup_count backed up"
	fi
}

configure_ssh_settings() {
	local ssh_config_path="$HOME/.ssh/config"
	local ssh_fragment_path="$HOME/.ssh/config.d/dotfiles.conf"
	local include_line='Include ~/.ssh/config.d/dotfiles.conf'

	log_task "Configuring SSH settings..."
	if [[ "$DRY_RUN" == "true" ]]; then
		log_preview "Would create SSH directory and config with proper permissions"
		log_preview "Would create SSH config: ${COLOR_PATH}${ssh_config_path}${COLOR_RESET}"
		log_preview "Would update managed SSH fragment: ${COLOR_PATH}${ssh_fragment_path}${COLOR_RESET}"
		return
	fi
	mkdir -p "$HOME/.ssh/config.d"
	chmod 700 "$HOME/.ssh"
	chmod 700 "$HOME/.ssh/config.d"

	# Keep user host rules first; the managed wildcard block supplies defaults.
	if ! grep -Fqx "$include_line" "$ssh_config_path" 2>/dev/null; then
		printf '\nHost *\n%s\n' "$include_line" >> "$ssh_config_path"
	fi
	cat >"$ssh_fragment_path" <<'EOF'
Host *
  ServerAliveInterval 30
  TCPKeepAlive yes
  Compression yes
  ServerAliveCountMax 6
  AddKeysToAgent yes
  UseKeychain yes
  IdentityFile ~/.ssh/key
EOF

	log_detail "Setting permissions for SSH config..."
	chmod 600 "$ssh_config_path"
	chmod 600 "$ssh_fragment_path"
}

refresh_font_cache() {
	log_task "Refreshing font cache..."
	execute_with_log fc-cache -f
}

configure_login_settings() {
	if [[ "$DRY_RUN" != "true" ]]; then
		log_task "Creating ${COLOR_PATH}$HOME/.hushlogin${COLOR_RESET} to disable Last Login message"
		execute_with_log touch "$HOME/.hushlogin"
		configure_ssh_settings
		refresh_font_cache
	else
		log_preview "Would touch: ${COLOR_PATH}$HOME/.hushlogin${COLOR_RESET}"
		configure_ssh_settings
		log_preview "Would execute: ${COLOR_CMD}fc-cache -f${COLOR_RESET}"
	fi
}

run_config_module() {
	if [[ "$MODULE_CONFIG" != "true" ]]; then
		log_detail "Skipping config linking (module disabled)"
		return
	fi

	log_task "Linking configuration files..."
	symlink_first_level_items "$DOTFILES_DIR/config" "$CONFIG_PATH" "Config" "true"

	log_task "Linking dotfiles..."
	symlink_first_level_items "$DOTFILES_DIR/link" "$HOME" "Link" "false"

	log_detail "Configuring login settings..."
	configure_login_settings
}

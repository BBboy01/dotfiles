# dotfiles

Personal macOS configuration for Fish, Git, developer tools, and system preferences.

## Installation

```bash
git clone https://github.com/BBboy01/dotfiles
bash dotfiles/setup
```

When `--system`, `--brew`, or `--shell` is enabled, setup validates administrator access before installing software or applying settings. A full setup can request your password twice at the beginning: once for `sudo`, and once for the screen-lock policy if it is not already set to require the password immediately. The script keeps the validated `sudo` session alive for subsequent system, Homebrew, and shell commands; it does not save your password or change `sudoers`. `--dry-run` never requests authentication.

Homebrew's installer runs without additional confirmation prompts. Reusing authentication relies on Homebrew's internal `HOMEBREW_SUDO_CHECKED` marker, scoped to its installation functions, so future Homebrew changes may require adjustments. Application-specific sign-ins, installer dialogs, and macOS privacy approvals may still need interaction.

## Usage

Select the `setup` modules to run:

| Option | Action |
| --- | --- |
| `--system` | Configure macOS system preferences |
| `--brew` | Install software through Homebrew |
| `--config` | Link configuration files and configure SSH and login messages |
| `--shell` | Configure Fish and set it as the default shell |
| `--git` | Configure Git |
| `--tools` | Initialize Neovim, tmux, Rust, JavaScript, and other developer tools |

Use `--dry-run` to preview changes without applying them. Add `--verbose` for detailed output and individual commands in the preview.

**Default:** Run all modules when none are specified.

**Example:** `./setup --git --shell` configures only Git and Fish.

## Setup Output

Each selected module has a numbered heading and reports its duration. `[RUN]` identifies the current task; `[OK]`, `[SKIP]`, `[WARN]`, and `[FAIL]` distinguish completion, expected skips, warnings, and failures. Bracketed labels are aligned with at least two spaces before their content. Headings and active tasks use blue, supporting labels and details use gray, and warning and failure labels use yellow and red. The final summary lists module results and repeats skip reasons and warnings. A `partial` module has optional steps that were not completed; an unsupported hardware setting can be skipped while the module still completes.

Normal output summarizes configuration links and hides individual commands and repetitive preparation details. Use `--verbose` to show those details and timestamps, without shell tracing. Homebrew and other tools keep their live output, and password prompts continue to read from the terminal.

Homebrew preparation runs before numbered modules so Command Line Tools are available for system settings. Its duration is included in the Homebrew module result.

Setup writes output to the terminal without creating log files. On failure, it reports the current task, command when available, and original exit code. Use `--verbose` for troubleshooting; `--dry-run` creates no configuration files.

Run `bash tests/setup_logging_test.sh` for isolated logging regression tests.

## Authentication Verification

Run `bash tests/setup_auth_test.sh` for isolated authentication regression tests.

With Homebrew already installed, run `bash tests/setup_auth_live_test.sh` in a separate interactive terminal to test real `sudo` and Homebrew authorization. It first checks that Homebrew rejects an unauthenticated command, then requests one password and runs harmless commands through Homebrew's cask installer, checking authorization again after 370 seconds. It does not install packages or change system settings. The check invalidates the terminal's cached `sudo` authorization when it finishes. A complete first-time setup needs a clean macOS VM in addition to this probe.

## Homebrew Sources

Official Homebrew formulae and casks are trusted automatically. Third-party entries in `Brewfile` declare trust individually, for example:

```ruby
brew "oven-sh/bun/bun", trusted: true
cask "anomalyco/tap/hex", trusted: true
```

This trusts the named package definition rather than every current and future entry in its tap. See [Homebrew tap trust](https://docs.brew.sh/Tap-Trust).

## Configuration

<details>
<summary><strong>System Settings</strong> (<code>--system</code>)</summary>

When Homebrew is missing and `--brew` is enabled, its installer runs first and handles Command Line Tools installation. Otherwise, use `xcode-select --install` when needed. This does not install the full Xcode application.

**Menu Bar and Appearance**

| Setting | Target Value |
| --- | --- |
| Automatically hide the desktop menu bar<br>`_HIHideMenuBar` | Enabled |
| Keep the menu bar visible in full screen<br>`AppleMenuBarVisibleInFullscreen` | Disabled |
| Menu bar auto-hide mode<br>`AutoHideMenuBarOption` | `0`: hide on the desktop and in full screen; show when the pointer reaches the top of the screen |
| Icon appearance<br>`AppleIconAppearanceTheme` | `RegularDark`: dark icons |
| Glass appearance preference<br>`NSGlassDiffusionSetting` | Integer `1` |
| Scroll bar visibility<br>`AppleShowScrollBars` | While scrolling |
| Clicking the scroll bar track<br>`AppleScrollerPagingBehavior` | Jump to the clicked position |
| Toolbar title hover delay<br>`NSToolbarTitleViewRolloverDelay` | `0` |

**Keyboard and Text Input**

| Setting | Target Value |
| --- | --- |
| Keyboard navigation mode<br>`AppleKeyboardUIMode` | Integer `2` |
| Press-and-hold character picker<br>`ApplePressAndHoldEnabled` | Disabled; use key repeat |
| Delay before key repeat<br>`InitialKeyRepeat` | Integer `10` |
| Key repeat interval<br>`KeyRepeat` | Integer `1` |
| Automatic Dictation activation preference<br>`AppleDictationAutoEnable` | Integer `0` |
| Fn key action<br>`AppleFnUsageType` | Integer `0`: no additional action |
| Use F1, F2, etc. as standard function keys<br>`com.apple.keyboard.fnState` | Enabled |
| Smart dash substitution<br>`NSAutomaticDashSubstitutionEnabled` | Disabled |
| Automatic period substitution<br>`NSAutomaticPeriodSubstitutionEnabled` | Disabled |
| Smart quote substitution<br>`NSAutomaticQuoteSubstitutionEnabled` | Disabled |
| Automatic capitalization<br>`NSAutomaticCapitalizationEnabled` | Disabled |
| Data detector preference<br>`shouldShowRSVPDataDetectors` | Disabled |

**Documents and Windows**

| Setting | Target Value |
| --- | --- |
| Expanded save dialogs<br>`NSNavPanelExpandedStateForSaveMode`<br>`NSNavPanelExpandedStateForSaveMode2` | Enabled |
| Save new documents to the cloud by default<br>`NSDocumentSaveNewDocumentsToCloud` | Disabled |
| Prefer tabs when opening documents<br>`AppleWindowTabbingMode` | Always |
| First day of the week<br>`AppleFirstWeekday` | Monday in the Gregorian calendar (`gregorian = 2`) |

**Dock and Spaces**

| Setting | Target Value |
| --- | --- |
| Icon size<br>`tilesize` | `48` |
| Position<br>`orientation` | Bottom |
| Automatically hide the Dock<br>`autohide` | Enabled |
| Rearrange Spaces by recent use<br>`mru-spaces` | Disabled |
| Show recent applications<br>`show-recents` | Disabled |
| Show indicators for running applications<br>`show-process-indicators` | Disabled |
| Pinned applications<br>`persistent-apps` | Clear the list; preserve folder stacks |

**Finder**

| Setting | Target Value |
| --- | --- |
| Show the Quit menu item<br>`QuitMenuItem` | Enabled |
| Warn when changing a file extension<br>`FXEnableExtensionChangeWarning` | Disabled |
| Show all filename extensions<br>`AppleShowAllExtensions` | Enabled |
| Show hidden files<br>`AppleShowAllFiles` | Enabled |
| Default view<br>`FXPreferredViewStyle` | Column view (`clmv`) |
| Default search scope<br>`FXDefaultSearchScope` | Current folder (`SCcf`) |
| Show hard disks on the desktop<br>`ShowHardDrivesOnDesktop` | Disabled |
| Show removable media on the desktop<br>`ShowRemovableMediaOnDesktop` | Disabled |
| Show external disks on the desktop<br>`ShowExternalHardDrivesOnDesktop` | Disabled |
| Show connected servers on the desktop<br>`ShowMountedServersOnDesktop` | Disabled |
| Show recent tags<br>`ShowRecentTags` | Disabled |
| New window location<br>`NewWindowTarget`<br>`NewWindowTargetPath` | Home folder (`PfHm`, `file://$HOME/`) |
| Expanded Get Info sections<br>`FXInfoPanesExpanded` | Expand metadata; collapse preview |

**Desktop, Widgets, and Stage Manager**

| Setting | Target Value |
| --- | --- |
| Hide desktop preference<br>`HideDesktop` | Enabled |
| Hide standard desktop icons<br>`StandardHideDesktopIcons` | Enabled |
| Click wallpaper to reveal the desktop outside Stage Manager<br>`EnableStandardClickToShowDesktop` | Disabled: Only in Stage Manager |
| Stage Manager auto-hide preference<br>`AutoHide` | Enabled |
| Hide desktop widgets<br>`StandardHideWidgets` | Enabled |
| Hide widgets in Stage Manager<br>`StageManagerHideWidgets` | Enabled |

**Trackpad and Scrolling**

Tap to click, secondary click, and three-finger tap settings apply to both built-in and Bluetooth trackpads.

| Setting | Target Value |
| --- | --- |
| Tap to click<br>`Clicking` | Enabled |
| Secondary click<br>`TrackpadRightClick` | Enabled |
| Three-finger tap gesture<br>`TrackpadThreeFingerTapGesture` | Integer `0`: disabled |
| Force click<br>`com.apple.trackpad.forceClick` | Disabled |
| Tracking speed<br>`com.apple.trackpad.scaling` | Float `1.5` |
| Natural scrolling<br>`com.apple.swipescrolldirection` | Enabled |

**Files, Privacy, and Sound**

| Setting | Target Value |
| --- | --- |
| Avoid writing `.DS_Store` on USB storage<br>`DSDontWriteUSBStores` | Enabled |
| Avoid writing `.DS_Store` on network storage<br>`DSDontWriteNetworkStores` | Enabled |
| Crash report dialog<br>`DialogType` | `none` |
| Apple personalized advertising<br>`allowApplePersonalizedAdvertising` | Disabled |
| Startup sound<br>`StartupMute` | `%01`: muted |

**Power, Screen Saver, and Lock Screen**

| Setting | Target Value |
| --- | --- |
| Low Power Mode on battery<br>`lowpowermode` | `0`: disabled |
| Dim the display when switching to battery power<br>`lessbright` | `0`: disabled |
| Turn the display off on battery<br>`-b displaysleep` | `60` minutes |
| Turn the display off on AC power<br>`-c displaysleep` | `120` minutes |
| Start the screen saver<br>Current-host `com.apple.screensaver idleTime` | `60` minutes |
| Require a password after the screen saver starts or the display turns off<br>`sysadminctl -screenLock` | Immediately |

</details>

<details>
<summary><strong>Software Installation</strong> (<code>--brew</code>)</summary>

- Install Homebrew and the software listed in [Brewfile](Brewfile).
- Run `brew cleanup` to clear caches and `brew doctor` to check the environment.

</details>

<details>
<summary><strong>Configuration Links</strong> (<code>--config</code>)</summary>

| Action | Details |
| --- | --- |
| Application configuration links | Link top-level files and directories in `config/` to `~/.config/` |
| Home directory configuration links | Link top-level files and directories in `link/` to `~/` |
| Existing targets | Preserve correct links; back up conflicts before linking |
| Login message | Create `~/.hushlogin` to hide the last-login message |
| Managed SSH configuration | Write `~/.ssh/config.d/dotfiles.conf` and include it once from `~/.ssh/config` |
| SSH keepalive | `ServerAliveInterval=30`, `TCPKeepAlive=yes`, `ServerAliveCountMax=6` |
| SSH compression and keys | `Compression=yes`, `AddKeysToAgent=yes`, `UseKeychain=yes`, `IdentityFile=~/.ssh/key` |
| SSH permissions | `700` for `~/.ssh` and `config.d`; `600` for configuration files |
| Font cache | Run `fc-cache -f` |

Conflicting targets are backed up alongside the original as `<name>.backup.<timestamp>`. To restore one, remove the new link and move the backup to its original name. Existing SSH configuration is preserved.

</details>

<details>
<summary><strong>Shell</strong> (<code>--shell</code>)</summary>

- Add the Fish path to `/etc/shells`.
- Read the account's current login shell and use `sudo chsh -s` for that user only when a change is needed.

</details>

<details>
<summary><strong>Git Configuration</strong> (<code>--git</code>)</summary>

All settings below apply to the global Git configuration.

**Basics**

| Setting | Target Value |
| --- | --- |
| Editor<br>`core.editor` | `nvim` |
| Global ignore file<br>`core.excludesFile` | `~/.gitignore_global` |
| Global attributes file<br>`core.attributesFile` | `~/.gitattributes_global` |
| Initial branch<br>`init.defaultbranch` | `main` |
| Column display<br>`column.ui` | `auto` |
| Branch sorting<br>`branch.sort` | Most recent commit first (`-committerdate`) |

**Sync and Merge**

| Setting | Target Value |
| --- | --- |
| Rebase on pull<br>`pull.rebase` | Enabled |
| Automatically set the upstream on push<br>`push.autoSetupRemote` | Enabled |
| Merge conflict style<br>`merge.conflictStyle` | `zdiff3` |
| Write the commit graph on fetch<br>`fetch.writeCommitGraph` | Enabled |
| Reuse recorded conflict resolutions<br>`rerere.enabled` | Enabled |

**Commit Signing**

| Setting | Target Value |
| --- | --- |
| Signing format<br>`gpg.format` | `ssh` |
| Signing public key<br>`user.signingKey` | `~/.ssh/key.pub` |
| Automatically sign commits<br>`commit.gpgsign` | Enabled |

**Diffs**

| Setting | Target Value |
| --- | --- |
| Moved-code coloring<br>`diff.colormoved` | `default` |
| `nodiff` driver command<br>`diff.nodiff.command` | `true` |
| `nodiff` driver binary mode<br>`diff.nodiff.binary` | Enabled |
| Diff tool<br>`diff.tool` | `difftastic` |
| External diff command<br>`diff.external` | `difft --color=always` |
| Prompt before launching the diff tool<br>`difftool.prompt` | Disabled |
| Diff tool command<br>`difftool.difftastic.cmd` | `difft "$LOCAL" "$REMOTE"` |
| Use a pager for the diff tool<br>`pager.difftool` | Enabled |

**Maintenance**

| Setting | Target Value |
| --- | --- |
| Automatic maintenance<br>`maintenance.auto` | Disabled |
| Maintenance strategy<br>`maintenance.strategy` | `incremental` |

Configure your Git username and email, and provide a signing key separately.

</details>

<details>
<summary><strong>Developer Tools</strong> (<code>--tools</code>)</summary>

| Tool | Action |
| --- | --- |
| Neovim | Clone `https://github.com/BBboy01/nvim.git` with submodules to `~/.config/nvim`; no SSH key is required |
| tmux Plugin Manager (TPM) | Clone to `~/.tmux/plugins/tpm` |
| tmux plugins | Run TPM's `bin/install_plugins` |
| Rust | Install `rustup` through the official script (`-y --no-modify-path`) and set the default toolchain to `stable` |
| mise | Run `mise reshim` to regenerate shims |
| corepack | Run `corepack enable` |
| pnpm | Run `corepack install -g pnpm@latest` |
| RTK | Run `RTK_TELEMETRY_DISABLED=1 rtk init -g --codex` to initialize Codex integration without the telemetry consent prompt |
| agent-browser | Run `agent-browser install` to install a browser |

RTK and agent-browser require `link/.codex` to be linked to `~/.codex`. For the first run, use `./setup --config --tools`. Existing Neovim configuration and TPM installations are preserved.

</details>

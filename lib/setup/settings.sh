#!/usr/bin/env bash

SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_NAME
readonly DOTFILES_DIR="$SETUP_ROOT"
readonly CONFIG_PATH="$HOME/.config"
readonly BREW_PREFIX="/opt/homebrew"

readonly COLOR_MUTED='\033[0;90m'
readonly COLOR_TIMESTAMP='\033[0;36m'
readonly COLOR_INFO='\033[0;32m'
readonly COLOR_WARNING='\033[0;33m'
readonly COLOR_ERROR='\033[0;31m'
readonly COLOR_STATUS='\033[0;35m'
readonly COLOR_MAIN='\033[1;34m'
readonly COLOR_TASK='\033[0;36m'
readonly COLOR_CMD="$COLOR_MUTED"
readonly COLOR_ARG="$COLOR_MUTED"
readonly COLOR_PATH="$COLOR_MUTED"
readonly COLOR_ARROW="$COLOR_MUTED"
readonly COLOR_GREEN='\033[1;32m'
readonly COLOR_RESET='\033[0m'

readonly INDENT_LVL0=""
readonly INDENT_LVL1="  "
readonly INDENT_LVL2="    "
readonly INDENT_LVL3="      "

readonly DEFAULTS_FIELD_SEPARATOR=$'\t'
readonly GIT_CONFIG_FIELD_SEPARATOR=$'\t'
readonly STARTUP_SOUND_DISABLED_VALUE='%01'

DRY_RUN=false
VERBOSE=false
EXPLICIT_MODULES_SELECTED=false
MODULE_SYSTEM=true
MODULE_CONFIG=true
MODULE_BREW=true
MODULE_SHELL=true
MODULE_GIT=true
MODULE_TOOLS=true

MODULE_STATE_SYSTEM="pending"
MODULE_STATE_CONFIG="pending"
MODULE_STATE_BREW="pending"
MODULE_STATE_SHELL="pending"
MODULE_STATE_GIT="pending"
MODULE_STATE_TOOLS="pending"
ACTIVE_MODULE=""
SUDO_KEEPALIVE_PID=""
SUDO_AUTHENTICATED=false
SETUP_RUN_STARTED=0
SETUP_STAGE_INDEX=0
SETUP_STAGE_TOTAL=0
BREW_PREPARATION_SECONDS=0
SETUP_NOTE_COUNT=0
SETUP_NOTES=()
ACTIVE_TASK=""
ACTIVE_COMMAND=""
FAILURE_REPORTED=false

readonly -a SYSTEM_DEFAULTS=(
	$'-g\t_HIHideMenuBar\t-bool\ttrue'
	$'-g\tAppleMenuBarVisibleInFullscreen\t-bool\tfalse'
	$'com.apple.controlcenter\tAutoHideMenuBarOption\t-int\t0'
	$'-g\tAppleKeyboardUIMode\t-int\t2'
	$'-g\tApplePressAndHoldEnabled\t-bool\tfalse'
	$'-g\tInitialKeyRepeat\t-int\t10'
	$'-g\tKeyRepeat\t-int\t1'
	$'com.apple.HIToolbox\tAppleDictationAutoEnable\t-int\t0'
	$'com.apple.HIToolbox\tAppleFnUsageType\t-int\t0'
	$'-g\tAppleIconAppearanceTheme\t-string\tRegularDark'
	$'-g\tNSGlassDiffusionSetting\t-int\t1'
	$'-g\tAppleShowScrollBars\t-string\tWhenScrolling'
	$'-g\tAppleScrollerPagingBehavior\t-bool\ttrue'
	$'-g\tcom.apple.keyboard.fnState\t-bool\ttrue'
	$'-g\tcom.apple.swipescrolldirection\t-bool\ttrue'
	$'-g\tNSAutomaticDashSubstitutionEnabled\t-bool\tfalse'
	$'-g\tNSAutomaticPeriodSubstitutionEnabled\t-bool\tfalse'
	$'-g\tNSAutomaticQuoteSubstitutionEnabled\t-bool\tfalse'
	$'-g\tNSAutomaticCapitalizationEnabled\t-bool\tfalse'
	$'-g\tNSNavPanelExpandedStateForSaveMode\t-bool\ttrue'
	$'-g\tNSNavPanelExpandedStateForSaveMode2\t-bool\ttrue'
	$'-g\tNSDocumentSaveNewDocumentsToCloud\t-bool\tfalse'
	$'-g\tAppleWindowTabbingMode\t-string\talways'
	$'-g\tNSToolbarTitleViewRolloverDelay\t-int\t0'
	$'com.apple.dock\ttilesize\t-int\t48'
	$'com.apple.dock\torientation\t-string\tbottom'
	$'com.apple.dock\tautohide\t-bool\ttrue'
	$'com.apple.dock\tmru-spaces\t-bool\tfalse'
	$'com.apple.dock\tshow-recents\t-bool\tfalse'
	$'com.apple.dock\tshow-process-indicators\t-bool\tfalse'
	$'com.apple.finder\tQuitMenuItem\t-bool\ttrue'
	$'com.apple.finder\tFXEnableExtensionChangeWarning\t-bool\tfalse'
	$'com.apple.finder\tAppleShowAllExtensions\t-bool\ttrue'
	$'com.apple.finder\tAppleShowAllFiles\t-bool\ttrue'
	$'com.apple.finder\tFXPreferredViewStyle\t-string\tclmv'
	$'com.apple.finder\tFXDefaultSearchScope\t-string\tSCcf'
	$'com.apple.finder\tShowHardDrivesOnDesktop\t-bool\tfalse'
	$'com.apple.finder\tShowRemovableMediaOnDesktop\t-bool\tfalse'
	$'com.apple.finder\tShowExternalHardDrivesOnDesktop\t-bool\tfalse'
	$'com.apple.finder\tShowMountedServersOnDesktop\t-bool\tfalse'
	$'com.apple.finder\tShowRecentTags\t-bool\tfalse'
	$'com.apple.finder\tNewWindowTarget\t-string\tPfHm'
	$'com.apple.finder\tNewWindowTargetPath\t-string\t'"file://$HOME/"
	$'com.apple.WindowManager\tHideDesktop\t-bool\ttrue'
	$'com.apple.WindowManager\tStandardHideDesktopIcons\t-bool\ttrue'
	$'com.apple.WindowManager\tEnableStandardClickToShowDesktop\t-bool\tfalse'
	$'com.apple.WindowManager\tAutoHide\t-bool\ttrue'
	$'com.apple.WindowManager\tStandardHideWidgets\t-bool\ttrue'
	$'com.apple.WindowManager\tStageManagerHideWidgets\t-bool\ttrue'
	$'com.apple.AppleMultitouchTrackpad\tClicking\t-bool\ttrue'
	$'com.apple.AppleMultitouchTrackpad\tTrackpadRightClick\t-bool\ttrue'
	$'com.apple.AppleMultitouchTrackpad\tTrackpadThreeFingerTapGesture\t-int\t0'
	$'com.apple.driver.AppleBluetoothMultitouch.trackpad\tClicking\t-bool\ttrue'
	$'com.apple.driver.AppleBluetoothMultitouch.trackpad\tTrackpadRightClick\t-bool\ttrue'
	$'com.apple.driver.AppleBluetoothMultitouch.trackpad\tTrackpadThreeFingerTapGesture\t-int\t0'
	$'-g\tcom.apple.trackpad.forceClick\t-bool\tfalse'
	$'-g\tcom.apple.trackpad.scaling\t-float\t1.5'
	$'-g\tshouldShowRSVPDataDetectors\t-bool\tfalse'
	$'com.apple.desktopservices\tDSDontWriteUSBStores\t-bool\ttrue'
	$'com.apple.desktopservices\tDSDontWriteNetworkStores\t-bool\ttrue'
	$'com.apple.CrashReporter\tDialogType\t-string\tnone'
	$'com.apple.AdLib\tallowApplePersonalizedAdvertising\t-bool\tfalse'
)

readonly -a CURRENT_HOST_SYSTEM_DEFAULTS=(
	$'com.apple.screensaver\tidleTime\t-int\t3600'
)

readonly -a PMSET_SETTINGS=(
	$'-b\tlowpowermode\t0'
	$'-b\tlessbright\t0'
	$'-b\tdisplaysleep\t60'
	$'-c\tdisplaysleep\t120'
)

readonly -a GIT_CONFIG_SETTINGS=(
	$'core.editor\tnvim'
	$'core.excludesFile\t'"$HOME/.gitignore_global"
	$'core.attributesFile\t'"$HOME/.gitattributes_global"
	$'init.defaultbranch\tmain'
	$'pull.rebase\ttrue'
	$'push.autoSetupRemote\ttrue'
	$'merge.conflictStyle\tzdiff3'
	$'fetch.writeCommitGraph\ttrue'
	$'rerere.enabled\ttrue'
	$'column.ui\tauto'
	$'branch.sort\t-committerdate'
	$'gpg.format\tssh'
	$'user.signingKey\t'"$HOME/.ssh/key.pub"
	$'commit.gpgsign\ttrue'
	$'maintenance.auto\tfalse'
	$'maintenance.strategy\tincremental'
	$'diff.colormoved\tdefault'
	$'diff.nodiff.command\ttrue'
	$'diff.nodiff.binary\ttrue'
	$'diff.tool\tdifftastic'
	$'diff.external\tdifft --color=always'
	$'difftool.prompt\tfalse'
	$'difftool.difftastic.cmd\tdifft "$LOCAL" "$REMOTE"'
	$'pager.difftool\ttrue'
)

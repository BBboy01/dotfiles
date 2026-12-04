#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

set -euo pipefail

if [[ ! -t 0 ]]; then
	printf 'Run this opt-in check in an interactive terminal.\n' >&2
	exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../setup
source "$ROOT_DIR/setup"
eval_homebrew_shellenv

cleanup_probe() {
	cleanup_setup
	/usr/bin/sudo -k
}
trap cleanup_probe EXIT

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ANALYTICS=1
unset HOMEBREW_SUDO_CHECKED SUDO_ASKPASS

probe_homebrew_installer() {
	SUDO_ASKPASS=/usr/bin/false command brew ruby -e '
require "system_command"
require "cask/cask"
require "cask/artifact/installer"

cask = Cask::Cask.new("setup-auth-probe") do
  version "1"
  sha256 :no_check
  url "https://example.invalid/setup-auth-probe"
end
artifact = Cask::Artifact::Installer.from_args(
  cask, script: { executable: "/usr/bin/true", sudo: true }
)
artifact.install_phase
result = SystemCommand.run!("/usr/bin/id", args: ["-u"], sudo: true, sudo_as_root: true)
abort "Expected root execution" unless result.stdout.strip == "0"
puts "PASS real Homebrew cask installer and SystemCommand: euid=0; askpass disabled"
'
}

printf 'Host: '
sw_vers -productVersion
command brew --version
date -u '+Captured: %Y-%m-%dT%H:%M:%SZ'
printf 'Negative control: Homebrew must fail without authentication.\n'
if negative_output=$(LC_ALL=C probe_homebrew_installer 2>&1); then
	printf 'FAIL: negative control unexpectedly had authorization.\n' >&2
	exit 1
fi
printf '%s\n' "$negative_output"
if ! grep -Eq 'sudo: .*password' <<<"$negative_output"; then
	printf 'FAIL: negative control failed before an expected sudo authentication rejection.\n' >&2
	exit 1
fi
printf 'PASS negative control: authentication was required.\n'

printf 'Authenticate once below. No software or system settings will be changed.\n'
disable_all_modules
MODULE_BREW=true
authenticate_for_system_operations

# Keep setup's real environment scoping while replacing package installation with harmless commands.
brew() {
	case "$1" in
	bundle) probe_homebrew_installer ;;
	cleanup | doctor) : ;;
	*) command brew "$@" ;;
	esac
}

install_homebrew_packages
[[ -z "${HOMEBREW_SUDO_CHECKED+x}" ]]
printf 'PASS setup restores the parent Homebrew authentication environment.\n'

printf 'Waiting 370 seconds using setup keepalive; no further input should be needed.\n'
probe_started=$SECONDS
while [[ $((SECONDS - probe_started)) -lt 370 ]]; do
	sleep 10
	printf 'Elapsed: %s seconds\n' "$((SECONDS - probe_started))"
done

kill -0 "$SUDO_KEEPALIVE_PID"
/usr/bin/sudo -n /usr/bin/true
install_homebrew_packages
printf 'PASS authorization survived at least 370 seconds and repeated Homebrew child processes.\n'

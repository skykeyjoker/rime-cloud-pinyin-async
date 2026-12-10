#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || ( "$1" != install && "$1" != uninstall ) ]]; then
  echo "Usage: bash $0 {install|uninstall} <Rime user directory>" >&2
  exit 2
fi

action=$1
directory=$(cd "$2" && pwd -P)
helper="$directory/cloud_pinyin_async_helper"
# The directory is part of the identity: Squirrel and Fcitx5 use separate helpers.
hash=$(printf '%s' "$directory" | shasum -a 256 | cut -d ' ' -f 1)
label="io.github.skykeyjoker.rime-cloud-pinyin-async.$hash"
domain="gui/$(id -u)"
agent="$HOME/Library/LaunchAgents/$label.plist"

if [[ "$action" == install && ! -x "$helper" ]]; then
  echo "Helper is missing or not executable: $helper" >&2
  exit 1
fi

if launchctl print "$domain/$label" >/dev/null 2>&1; then
  launchctl bootout "$domain/$label"
fi
if [[ "$action" == uninstall ]]; then
  rm -f "$agent"
  echo "Removed launchd agent: $label"
  exit 0
fi

mkdir -p "$(dirname "$agent")"
temporary=$(mktemp "${agent}.XXXXXX")
trap 'rm -f "$temporary"' EXIT
plutil -create xml1 -o "$temporary"
plutil -insert Label -string "$label" "$temporary"
plutil -insert ProgramArguments -json '[]' "$temporary"
plutil -insert ProgramArguments.0 -string "$helper" "$temporary"
plutil -insert ProgramArguments.1 -string "$directory" "$temporary"
plutil -insert RunAtLoad -bool true "$temporary"
plutil -insert KeepAlive -bool true "$temporary"
mv -f "$temporary" "$agent"
launchctl enable "$domain/$label"
launchctl bootstrap "$domain" "$agent"
echo "Started launchd agent: $label"

#!/bin/bash
set -euo pipefail
script_dir=$(cd "$(dirname "$0")" && pwd)
root=$(mktemp -d "${TMPDIR:-/tmp}/rime service test.XXXXXX")
cleanup() {
  bash "$script_dir/manage-helper.sh" uninstall "$root"
  rm -rf "$root"
}
trap cleanup EXIT

swiftc -O "$script_dir/helper/CloudPinyinAsyncHelper.swift" -o "$root/cloud_pinyin_async_helper"
bash "$script_dir/manage-helper.sh" install "$root"
for _ in {1..100}; do
  [[ -f "$root/cloud_pinyin_async.heartbeat" ]] && break
  sleep 0.2
done
[[ -f "$root/cloud_pinyin_async.heartbeat" ]] || { echo 'launchd helper did not start' >&2; exit 1; }
hash=$(printf '%s' "$(cd "$root" && pwd -P)" | shasum -a 256 | cut -d ' ' -f 1)
service="gui/$(id -u)/io.github.skykeyjoker.rime-cloud-pinyin-async.$hash"
pid=$(launchctl print "$service" | awk '/pid =/ { print $3; exit }')
[[ -n "$pid" ]] || { echo 'launchd helper has no running PID' >&2; exit 1; }
bash "$script_dir/manage-helper.sh" uninstall "$root"
if kill -0 "$pid" 2>/dev/null; then
  echo 'launchd helper survived uninstall' >&2
  exit 1
fi
echo 'macOS helper service regression: PASS'

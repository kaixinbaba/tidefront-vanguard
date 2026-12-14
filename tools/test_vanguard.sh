#!/usr/bin/env bash
# Run in a staged project only. Reports and all user data are isolated.
set -euo pipefail
cd "$(dirname "$0")/.."
test -f content/vanguard.json || { echo "Stage the owner-supplied pack first." >&2; exit 1; }
engine="${GODOT:-godot}"
reports="${TIDE_REPORT_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/tidefront-reports.XXXXXX")}"
mkdir -p "$reports"
reports="$(cd "$reports"; pwd -P)"
echo "Reports: $reports"
check_engine() {
    local name="$1" marker="$2" report="$reports/$1.log"
    shift 2
    if ! "$engine" "$@" >"$report" 2>&1 || grep -En 'SCRIPT ERROR|^ERROR:|^FAIL |^WARNING:|Unicode parsing error' "$report" || ! grep -Eq "$marker" "$report"; then
        tail -24 "$report"
        exit 1
    fi
    grep -E "$marker" "$report" | tail -1
}
fresh_profile() {
    local profile
    profile="$(mktemp -d "${TMPDIR:-/tmp}/tidefront-profile.XXXXXX")"
    HOME="$(cd "$profile";pwd -P)"
    export HOME XDG_DATA_HOME="$HOME/.local/share"
}
fresh_profile
check_engine import 'Godot Engine' --headless --path . --import --quit
for spec in "catalog_test:PACK OK 8 maps · 19 units" "controls_test:INPUT checks=.* failures=0" "vanguard:VANGUARD checks=.* failures=0" "vanguard_audio:VANGUARD AUDIO .* failures=0" "itinerary:ITINERARIES .* failures=0"; do
    name="${spec%%:*}"
    check_engine "$name" "${spec#*:}" --headless --fixed-fps 60 --script "tests/$name.gd" -- --qa
done
check_engine league 'LEAGUE matches=24 failures=0' --headless --script tests/league.gd
fresh_profile
for phase in write restart --resume protect; do
    check_engine "profile_${phase#--}" "^PROFILE $phase checks=.* failures=0" --headless --fixed-fps 60 --script tests/profile.gd -- "$phase"
done
fresh_profile
for phase in create continue repair; do
    check_engine "campaign_$phase" "^CAMPAIGN PROFILE $phase checks=.* failures=0" --headless --fixed-fps 60 --script tests/campaign_profile.gd -- "$phase"
done
fresh_profile
check_engine kit 'VANGUARD KIT OK' --headless --script tools/export_edition.gd -- --kit "$reports/Workshop"
if [[ "${TIDE_GALLERY:-0}" == 1 ]]; then
    check_engine campaign_input "CAMPAIGN INPUT checks=.* failures=0" --audio-driver Dummy --resolution 1280x800 --fixed-fps 60 --script tests/campaign_input.gd -- --qa "$reports/story"
    check_engine gallery 'EDITION GALLERY OK' --audio-driver Dummy --resolution 1280x800 --fixed-fps 60 --script tests/vanguard_gallery.gd -- --qa "$reports/gallery"
fi
echo "Vanguard verified"

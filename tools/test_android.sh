#!/usr/bin/env bash
# Start a temporary emulator only on the clean, hosted CI machine.
set -eu -o pipefail
test "$GITHUB_ACTIONS" = true && test "$RUNNER_ENVIRONMENT" = github-hosted || {
  echo 'Run this smoke test on a GitHub-hosted runner.' >&2
  exit 2
}
apk="$1"
scratch="$2"
pkg=io.kaixinbaba.tidefront.vanguard
target='system-images;android-35;google_apis;x86_64'
export ANDROID_AVD_HOME="$scratch/avd"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
mkdir -p "$ANDROID_AVD_HOME" reports
sdkmanager --install emulator "$target" </dev/null
printf 'no\n' | avdmanager create avd --name tidefront --package "$target" --device pixel_5
test -c /dev/kvm
sudo setfacl -m "u:$(id -un):rw" /dev/kvm || sudo chgrp "$(id -gn)" /dev/kvm
emulator -avd tidefront -port 5580 -no-window -no-boot-anim -no-audio -no-snapshot \
  -gpu swiftshader_indirect -memory 3072 -cores 2 >"$scratch/emulator.log" 2>&1 &
emulator_pid=$!
export ANDROID_SERIAL=emulator-5580
on_exit() {
  result=$?
  if [ "$result" -ne 0 ]; then
    tail -50 "$scratch/emulator.log" || true
    timeout 10 adb logcat -d -s Godot godot AndroidRuntime ActivityTaskManager | tail -70 || true
  fi
  kill "$emulator_pid" 2>/dev/null || true
}
trap on_exit EXIT
timeout 150 adb wait-for-device
timeout 180 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb install -r "$apk"
activity="$(adb shell cmd package resolve-activity --brief "$pkg" | tr -d '\r' | tail -1)"
test "$(printf '%s' "$activity" | cut -d/ -f1)" = "$pkg"
adb shell am start -W -n "$activity"
ready() {
  adb shell pidof "$pkg"
  adb shell dumpsys activity activities | grep -Ei 'mResumedActivity|topResumedActivity|ResumedActivity' | grep -F "$pkg" >/dev/null
}
grab() {
  ready
  adb exec-out screencap -p >"reports/$1.png"
  test "$(wc -c <"reports/$1.png")" -gt 50000
}
for attempt in $(seq 1 40); do
  if grab title; then break; fi
  sleep 2
done
grab title
adb shell input keyevent KEYCODE_ENTER
sleep 2
grab setup
adb shell input keyevent KEYCODE_ENTER
sleep 3
grab battle
! cmp -s reports/title.png reports/setup.png || exit 3
! cmp -s reports/setup.png reports/battle.png || exit 4
echo "Android session stayed in the foreground. Inspect the three screenshots."

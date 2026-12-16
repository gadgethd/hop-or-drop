#!/usr/bin/env bash
# Self-contained local and hosted test. No external device is selected.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_HOME:?Missing Android SDK}"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/19.0/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_SERIAL=emulator-5578
mkdir -p build
export ANDROID_AVD_HOME
ANDROID_AVD_HOME="$(mktemp -d "$PWD/build/smoke-XXXXXX")"
image="system-images;android-35;google_apis;x86_64"
phone() { adb -s emulator-5578 "$@"; }
if phone get-state &>/dev/null; then
  echo "Emulator port 5578 is already in use."
  exit 1
fi
cleanup() {
  if [[ -n "${emulator_pid:-}" ]] && kill -0 "$emulator_pid" 2>/dev/null; then
    phone emu kill >/dev/null 2>&1 || kill "$emulator_pid" || true
    wait "$emulator_pid" || true
  fi
  # Only remove the newly allocated AVD and its cache, never a user AVD.
  if [[ "$ANDROID_AVD_HOME" == "$PWD"/build/smoke-?????? ]]; then
    rm -rf -- "$ANDROID_AVD_HOME"
  fi
}
trap cleanup EXIT
avdmanager create avd -n HopDropSmoke -d pixel_7 -k "$image" <<<no
emulator -avd HopDropSmoke -port 5578 -no-window -gpu swangle -feature -Vulkan \
  -no-audio -no-boot-anim -no-snapshot -no-metrics -no-passive-gps \
  -cores 2 -memory 2304 -camera-front none -camera-back none \
  > >(sed -u -E '/adb public key|^.*_key=/Id' >build/emulator.log) 2>&1 &
emulator_pid=$!
for _ in {1..120}; do
  if ! kill -0 "$emulator_pid" 2>/dev/null; then
    grep -E 'ERROR|FATAL' build/emulator.log | tail -8 || true
    exit 1
  fi
  if [[ "$(phone shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
    break
  fi
  sleep 2
done
[[ "$(phone shell getprop sys.boot_completed | tr -d '\r')" == 1 ]]
phone shell input keyevent KEYCODE_WAKEUP
phone shell wm dismiss-keyguard
phone shell wm size 720x1280
phone shell wm density 320
phone shell settings put secure immersive_mode_confirmations confirmed
phone shell cmd connectivity airplane-mode enable
phone shell svc wifi disable
phone shell svc data disable
[[ "$(phone shell settings get global airplane_mode_on | tr -d '\r')" == 1 ]]
[[ "$(phone shell settings get global wifi_on | tr -d '\r')" == 0 ]]
phone install dist/Hop-or-Drop-test.apk
python3 tools/boot_test.py

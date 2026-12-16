#!/usr/bin/env bash
# Self-contained local and hosted test. No external device is selected.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANDROID_HOME:?Missing Android SDK}"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/19.0/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_SERIAL=emulator-5592
mkdir -p build
python3 - <<'PORT'
import socket
# Bind only to the local machine to ensure the two test ports are free.
for port in (5592,5593):
    with socket.socket() as test:
        test.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
        test.bind(("127.0.0.1",port))
PORT
# Isolate ADB from desktop clients. Never stop or reconfigure the default server.
unset ADB_SERVER_SOCKET ANDROID_ADB_SERVER_ADDRESS
export ANDROID_ADB_SERVER_PORT
ANDROID_ADB_SERVER_PORT="$(python3 -c 'import socket
with socket.socket() as s:
    s.bind(("127.0.0.1",0))
    print(s.getsockname()[1])')"
export ANDROID_AVD_HOME
ANDROID_AVD_HOME="$(mktemp -d "$PWD/build/smoke-XXXXXX")"
image="system-images;android-35;google_apis;x86_64"
phone() { adb -s emulator-5592 "$@"; }
cleanup() {
  if [[ -n "${emulator_pid:-}" ]] && kill -0 "$emulator_pid" 2>/dev/null; then
    phone emu kill >/dev/null 2>&1 || kill "$emulator_pid" || true
    wait "$emulator_pid" || true
  fi
  if [[ -n "${server_pid:-}" ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" || true
  fi
  # Only remove the newly allocated AVD and its cache, never a user AVD.
  if [[ "$ANDROID_AVD_HOME" == "$PWD"/build/smoke-?????? ]]; then
    rm -rf -- "$ANDROID_AVD_HOME"
  fi
}
trap cleanup EXIT
adb -P "$ANDROID_ADB_SERVER_PORT" --one-device emulator-5592 server nodaemon >/dev/null 2>&1 &
server_pid=$!
avdmanager create avd -n HopDropSmoke -d pixel_7 -k "$image" <<<no
kill -0 "$server_pid"
# API 35 enforces a 6 GiB data partition. No separate SD card is needed.
config="$ANDROID_AVD_HOME/HopDropSmoke.avd/config.ini"
sed -i -E '/^(hw\.lcd\.(width|height|density)|hw\.sdCard|sdcard\.size) *=/d' "$config"
cat >>"$config" <<'AVD'
hw.lcd.width=720
hw.lcd.height=1280
hw.lcd.density=320
hw.sdCard=no
AVD
emulator -avd HopDropSmoke -port 5592 -no-window -gpu swangle -feature -Vulkan \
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
phone shell wm size
phone shell wm density
phone shell df -h /data
phone shell settings put secure immersive_mode_confirmations confirmed
phone shell cmd connectivity airplane-mode enable
phone shell svc wifi disable
phone shell svc data disable
[[ "$(phone shell settings get global airplane_mode_on | tr -d '\r')" == 1 ]]
[[ "$(phone shell settings get global wifi_on | tr -d '\r')" == 0 ]]
# A factory boot completes before SystemUI finishes applying its resource
# overlays. A launch during that window can be torn down mid-initialisation.
# Give package broadcasts and the launcher time to settle on the slow renderer.
phone install --no-streaming dist/Hop-or-Drop-test.apk
sleep 24
[[ "$(phone shell getprop init.svc.bootanim | tr -d '\r')" == stopped ]]
if ! python3 tools/boot_test.py; then
  phone shell logcat -d -s 'godot:V' 'AndroidRuntime:E' | tail -35 | cut -c 1-240
  exit 1
fi

#!/usr/bin/env bash
# Dedicated, offline 1080x2400 API 35 AVD. Start at Settings, default mix.
# Record Android playback only (never microphone input). Requires scrcpy 5
# and ffmpeg, with the same ADB server available to scrcpy and adb.
set -euo pipefail
serial="${1:?Specify a dedicated test emulator serial}"
folder="${2:?Choose a new, ignored recording directory}"
mode="${3:?Choose controls, music or air}"
case "$mode" in
    controls|music|air) ;;
    *) exit 1 ;;
esac
[[ "$serial" =~ ^emulator-[0-9]+$ ]]
app="io.github.gadgethd.hopordrop"
phone() { adb -s "$serial" "$@"; }
android() { phone shell "$@"; }
tap() { android input tap "$1" "$2"; }
active() { android "dumpsys activity activities | grep topResumedActivity" | grep -Fq "$app/"; }
[[ "$(android getprop ro.kernel.qemu | tr -d '\r')" = 1 ]]
[[ "$(android wm size | tr -d '\r')" = 'Physical size: 1080x2400' ]]
[[ "$(android settings get global airplane_mode_on | tr -d '\r')" = 1 ]]
[[ "$(android settings get global wifi_on | tr -d '\r')" = 0 ]]
active
mkdir -p "$folder"
name="$folder/$mode"
[[ ! -e "$name.mka" && ! -e "$name.wav" ]]
capture() { active && phone exec-out screencap -p >"$name-$1.png"; }
record() {
    scrcpy -s "$serial" --no-playback --no-control --no-window --no-video \
      --audio-source=playback --audio-codec=flac --record="$name.mka" \
      --verbosity=error --time-limit="$1"
}
mark() { printf '%s %s\n' "$(date +%s.%N)" "$1" >>"$name-times.txt"; }
capture start
case "$mode" in
    controls)
        mark start
        record 47 &
        recorder=$!
        sleep 5
        kill -0 "$recorder"
        tap 450 474
        tap 450 920
        mark effects-only
        sleep 2
        tap 246 2007
        mark sound-check
        sleep 4
        tap 450 695
        tap 246 2007
        mark all-down
        sleep 1
        capture zero
        sleep 3
        tap 729 473
        tap 815 695
        tap 688 919
        mark restored
        sleep 3
        tap 895 1135
        tap 224 2013
        mark muted
        sleep 1
        capture mute
        sleep 3
        tap 862 1135
        mark unmuted
        sleep 4
        android input keyevent KEYCODE_HOME
        mark background
        sleep 6
        android am start -n "$app/com.godot.game.GodotAppLauncher"
        mark return
        sleep 4
        capture back
        wait "$recorder"
        ;;
    music)
        tap 450 920
        sleep .5
        capture solo
        record 60
        tap 688 920
        ;;
    air)
        tap 450 475
        sleep .5
        capture solo
        record 40
        tap 729 473
        ;;
esac
sleep .3
capture end
ffmpeg -v error -i "$name.mka" -c:a pcm_s16le "$name.wav"

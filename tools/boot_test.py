#!/usr/bin/env python3
"""Post-export acceptance on the disposable, offline API 35 CI emulator.

Only the installed launcher, external touch input, on-screen pixels and logs.
No game test API, pre-populated profile or render assets are used here.
"""

import struct
import subprocess
import time

ADB = ["adb", "-s", "emulator-5592"]
APP = "io.github.gadgethd.hopordrop"


def shell(*args):
    # Report activity manager failures even when it returns them on stdout.
    task = subprocess.run([*ADB, "shell", *args], check=False, capture_output=True, timeout=45, text=True)
    if task.returncode:
        raise RuntimeError(f"Android {args[0]} failed: {task.stderr.strip()} {task.stdout.strip()}")
    return task.stdout


def diagnose():
    logs = shell("logcat", "-d", "-s", "godot", "AndroidRuntime")
    return [
        s
        for s in logs.splitlines()
        if any(
            part in s
            for part in (
                "SCRIPT ERROR",
                "FATAL EXCEPTION",
                "ANR in",
                "ERROR:",
                "Could not load",
                "Parse Error",
            )
        )
    ]


def sample():
    # screencap emits contiguous RGBA_8888 with a short display header on API 35.
    data = subprocess.check_output([*ADB, "exec-out", "screencap"], timeout=12)
    w, h, fmt = struct.unpack_from("<III", data)
    if (w, h) != (720, 1280) or fmt not in (1, 2) or not 12 <= len(data) - 4 * w * h <= 32:
        raise ValueError(f"Unexpected screencap format {w}x{h} type {fmt} bytes {len(data)}")
    rgba = memoryview(data)[-w * h * 4 :]

    def mint(left, top, right, bottom):
        count = 0
        for y in range(top, bottom, 6):
            for x in range(left, right, 6):
                i = (y * w + x) * 4
                if rgba[i] < 165 and rgba[i + 1] > 190 and rgba[i + 2] > 145:
                    count += 1
        return count

    return (
        mint(54, 967, 665, 1089),
        mint(377, 1160, 692, 1268),
        mint(71, 192, 665, 471),
        mint(130, 443, 315, 865),
    )


def expect(stage, condition, timeout=32):
    deadline = time.monotonic() + timeout
    while True:
        try:
            readings = sample()
        except (struct.error, ValueError, subprocess.SubprocessError):
            # It is safe to re-read a truncated frame. Do not repeat the tap or
            # restart the activity. A missing screen must still fail the test.
            if time.monotonic() >= deadline:
                raise
            time.sleep(1)
            continue
        if condition(*readings):
            print("Screen verified:", stage, readings, flush=True)
            return
        if time.monotonic() >= deadline:
            raise SystemExit(f"Missing screen {stage}. Mint pixel samples {readings}. {diagnose()[:4]}")
        time.sleep(0.6)


def tap(x, y):
    shell("input", "tap", str(x), str(y))
    time.sleep(0.45)


def overlay_check():
    # Reproduce Android's CONFIG_ASSETS_PATHS change on the temporary AVD.
    # A regression can kill the Godot process while a new activity is starting.
    before = shell("pidof", APP).strip()
    prefix = "com.android.internal.systemui.navbar."
    options = shell("cmd", "overlay", "list", "--user", "0")
    if not before or prefix + "gestural" not in options or prefix + "threebutton" not in options:
        raise SystemExit("Check the API 35 AVD and navigation overlay list")
    for style in ("threebutton", "gestural"):
        shell("cmd", "overlay", "enable-exclusive", "--user", "0", "--category", prefix + style)
        time.sleep(2)
        if "[x] " + prefix + style not in shell("cmd", "overlay", "list", "--user", "0"):
            raise SystemExit("Failed to switch the test AVD navigation mode")
        if shell("pidof", APP).strip() != before:
            raise SystemExit("The game restarted after an overlay change")
    print("Live wave survived both Android navigation modes.", flush=True)


def main():
    name = subprocess.check_output([*ADB, "emu", "avd", "name"], timeout=10, text=True)
    if name.splitlines()[0].strip() != "HopDropSmoke":
        raise SystemExit("Only run on the disposable AVD created by tools/smoke.sh")
    print(shell("am", "start", "-n", f"{APP}/com.godot.game.GodotAppLauncher"), flush=True)
    expect("title", lambda play, launch, logo, link: play > 760 and logo > 410, 60)
    tap(366, 1026)
    expect("first chart", lambda play, launch, logo, link: play < 340 and launch < 230 and logo < 350)
    tap(214, 625)
    expect("Mill Bank linked", lambda play, launch, logo, link: launch > 365 and link > 19)
    tap(540, 1215)
    expect("wave running", lambda play, launch, logo, link: launch < 182 and link > 19)
    time.sleep(2)
    overlay_check()
    foreground = shell("dumpsys", "activity", "activities")
    if not any(APP in s and "topResumedActivity" in s for s in foreground.splitlines()):
        raise SystemExit("Game is no longer in foreground")
    errors = diagnose()
    if errors:
        raise SystemExit(errors[:4])
    print("Android smoke passed. Installed game cold-launched offline and dispatched a live wave.")


if __name__ == "__main__":
    main()

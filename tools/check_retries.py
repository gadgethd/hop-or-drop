#!/usr/bin/env python3
"""Play a deliberate loss and repeat a pause/retry stress test.

Start on an empty Steel & Spray board, seed 4998, on the same dedicated
1080x2400 API 35 emulator as play_campaign.py. No game test interface.
"""

import argparse
import struct
import subprocess
import time
from pathlib import Path

from PIL import Image, ImageChops
from play_campaign import APP, TALL, Handset, mint, result


def raw_frame(phone):
    data = subprocess.check_output(phone.adb + ["exec-out", "screencap"], timeout=8)
    end = time.monotonic()
    w, h, fmt = struct.unpack_from("<III", data)
    if (w, h) != (1080, 2400) or fmt not in (1, 2) or not 12 <= len(data) - w * h * 4 <= 32:
        raise ValueError("Invalid or truncated AVD frame")
    return end, Image.frombytes("RGBA", (w, h), data[-w * h * 4 :]).convert("RGB")


def controls(frame):
    return frame.crop((40, 1963, 1040, 2381))


def deploy(phone):
    phone.tap(273, 1283, "Stacks")
    time.sleep(0.15)
    phone.tap(606, 990, "Terrace")
    time.sleep(0.2)
    if not mint(raw_frame(phone)[1], 617, 2287):
        phone.screen("failed-link")
        raise RuntimeError("No launch button. Check placement.")
    phone.tap(810, 2291, "Launch")


def lose(phone):
    deploy(phone)
    time.sleep(0.8)
    phone.tap(920, 2291, "Speed")
    time.sleep(0.47)
    phone.tap(920, 2291, "Speed")
    for i in range(50):
        time.sleep(0.58)
        frame = phone.screen()
        if i in [3, 7, 11]:
            frame.save(phone.output / f"02-neglect-{i}.png")
        outcome = result(frame)
        if outcome:
            phone.record(outcome=outcome)
            if outcome != "lost":
                raise RuntimeError("Deliberate neglect should lose this mission")
            time.sleep(0.5)
            phone.screen("lost")
            return
    raise RuntimeError("No result")


def back(phone):
    phone.shell("input keyevent KEYCODE_BACK")
    time.sleep(0.3)


def check(phone, count):
    if phone.layout != TALL:
        raise ValueError("The retry stress test requires the 1080×2400 emulator")
    phone.number = 2
    pid = phone.shell("pidof " + APP).strip()
    empty = controls(phone.screen("empty"))
    lose(phone)
    # The entire shell round trip and 10 MB read are included. If necessary
    # read another frame, never send another tap.
    start = time.monotonic()
    phone.tap(543, 1630, "One-tap retry")
    time.sleep(0.085)
    while True:
        end, frame = raw_frame(phone)
        if not ImageChops.difference(controls(frame), empty).getbbox():
            break
        if end - start > 4:
            phone.screen("failed-retry")
            raise RuntimeError("Retry did not reset the board")
    latency = round((end - start) * 1000, 2)
    print("Retry upper bound including full RGBA read (ms)", latency, flush=True)
    phone.record(retry_including_read_ms=latency)
    frame.save(phone.output / "02-retry.png")
    back(phone)
    phone.screen("seed")
    back(phone)
    phone.memory()
    for i in range(count):
        deploy(phone)
        time.sleep(0.43)
        back(phone)
        if i % 10 == 0:
            phone.screen(f"paused-{i}")
        phone.tap(540, 1375, "Retry")
        time.sleep(0.19)
        if ImageChops.difference(controls(raw_frame(phone)[1]), empty).getbbox():
            phone.screen("different")
            raise RuntimeError(f"Controls did not reset after pause/retry {i + 1}")
        if phone.shell("pidof " + APP).strip() != pid:
            raise RuntimeError("Game restarted")
        if (i + 1) % 5 == 0:
            phone.check_active()
            phone.memory()
            print(i + 1, "cycles complete", flush=True)
    phone.screen("end")
    phone.check_active()
    print("Same process and matching empty controls on every cycle.")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("serial")
    cli.add_argument("output", type=Path)
    cli.add_argument("--count", type=int, default=40)
    args = cli.parse_args()
    check(Handset(args.serial, args.output), args.count)

#!/usr/bin/env python3
"""Play by touch on the controlled 1080×2400 API 35 test AVD. Run from the repo root.

Start at the first build board you select, with no relays placed. The script uses
only Android input, screenshots and activity diagnostics. It never edits saves,
forces mission outcomes, navigates unlocks via shortcuts or reads process memory.
"""

import argparse
import io
import json
import os
import re
import subprocess
import time
from pathlib import Path

from PIL import Image

APP = "io.github.gadgethd.hopordrop"
ROOT = Path(__file__).resolve().parents[1]
# Routes use the site letters printed in the level files. At 3×, respond
# to visible amber buttons. Holding back on the first threat is sometimes useful.
ROUTES = ("A", "ABC", "ABCDE", "ACD", "ABDE", "ABEC", "ABCDE", "ABCDE", "BDGE", "DCEF", "ACD", "ABDEF")
# Times are in game seconds. A visible warning is required before spending a cell.
SPEND_AFTER = (0, 0, 0, 33, 0, 0, 0, 0, 0, 0, 0, 0)


class Handset:
    def __init__(self, serial, output):
        if not re.fullmatch("emulator-[0-9]+", serial):
            raise ValueError("Use the dedicated Android emulator")
        self.adb = [os.environ.get("ADB", "adb"), "-s", serial]
        self.output = output
        self.output.mkdir(parents=True, exist_ok=True)
        self.log = output / "play.jsonl"
        self.log.touch(exist_ok=False)
        self.start = time.monotonic()
        self.number = 0
        assert "1080x2400" in self.shell("wm size")
        assert self.shell("settings get global airplane_mode_on").strip() == "1"
        assert self.shell("settings get global wifi_on").strip() == "0"
        self.check_active()

    def shell(self, cmd):
        return subprocess.check_output(self.adb + ["shell", cmd], text=True, timeout=12)

    def record(self, **data):
        stamp = {"seconds": round(time.monotonic() - self.start, 3), "mission": self.number}
        with self.log.open("a", encoding="utf-8") as sink:
            print(json.dumps({**stamp, **data}), file=sink)

    def check_active(self):
        if APP not in self.shell("dumpsys activity activities | grep topResumedActivity"):
            raise RuntimeError("The game must be in the foreground on the test AVD")

    def memory(self):
        report = self.shell("dumpsys meminfo " + APP)
        pss = re.search(r"TOTAL PSS:\s*(\d+)\s+TOTAL RSS:\s*(\d+)", report)
        if pss:
            self.record(pss_kib=int(pss[1]), rss_kib=int(pss[2]))

    def tap(self, x, y, action):
        self.record(action=action, x=x, y=y)
        self.shell(f"input tap {x} {y}")

    def screen(self, tag=None):
        # ADB can reset a transport halfway through a large PNG. A screen
        # read is safe to repeat. Never automatically repeat the last tap.
        for attempt in range(3):
            try:
                data = subprocess.check_output(self.adb + ["exec-out", "screencap", "-p"], timeout=8)
                frame = Image.open(io.BytesIO(data)).convert("RGB")
                break
            except (OSError, subprocess.SubprocessError):
                if attempt == 2:
                    raise
                self.record(retry_capture=attempt + 1)
                time.sleep(0.3)
        assert frame.size == (1080, 2400)
        if tag:
            filename = f"{self.number:02d}-{tag}.png"
            (self.output / filename).write_bytes(data)
            self.record(screen=filename)
        return frame


def mint(frame, x, y):
    r, g, b = frame.getpixel((x, y))
    return r < 145 and g > 200 and b > 145


def amber(frame, x, y):
    r, g, b = frame.getpixel((x, y))
    return r > 210 and 132 < g < 230 and b < 148


def result(frame):
    # Primary results button and the mint/red result glyph (win / loss).
    if not all(mint(frame, x, y) for x in (175, 846, 905) for y in (1599, 1650)):
        return None
    crop = frame.crop((485, 585, 595, 705))
    region = crop.get_flattened_data() if hasattr(crop, "get_flattened_data") else crop.getdata()
    good = sum(g > 170 and g > r + 60 and b > 140 for r, g, b in region)
    bad = sum(r > 173 and r > g + 50 and b < 160 for r, g, b in region)
    if good > 70:
        return "won"
    if bad > 70:
        return "lost"
    return None


def play(phone, level, route, speed):
    phone.number = n = int(level["id"])
    print(f"{n:02d} {level['title']} via {route}", flush=True)
    phone.check_active()
    phone.screen("planning")
    for k in route:
        name, x, y, _ = level["sites"][k]
        phone.tap(round(1.5 * x), round(1.5 * (790 + (y - 480) * 1018 / 968)), name)
        time.sleep(0.19)
    time.sleep(0.24)
    chart = phone.screen("linked")
    if not mint(chart, 617, 2287):
        raise RuntimeError(f"Launch disabled at {n} or unexpected screen geometry")
    start = time.monotonic()
    phone.tap(811, 2291, "Launch")
    time.sleep(0.76)
    phone.screen("air")
    for k in range(1, speed):
        phone.tap(927, 2291, "Speed")
        time.sleep(0.28)
    seen = set()
    check = 0
    while time.monotonic() < start + 220 / speed + 10:
        time.sleep(0.74)
        elapsed = round(time.monotonic() - start, 2)
        check += 1
        frame = phone.screen()
        outcome = result(frame)
        if outcome:
            phone.screen(outcome)
            phone.memory()
            phone.record(outcome=outcome, wall_time=elapsed)
            print(f"  {outcome} after {elapsed}s", flush=True)
            return outcome == "won"
        if amber(frame, 71, 2284) and elapsed * speed >= SPEND_AFTER[n - 1]:
            phone.tap(198, 2290, "Guard/filter")
            frame.save(phone.output / f"{n:02d}-threat-{check}.png")
            phone.record(threat=check)
            time.sleep(0.18)
            phone.screen(f"guarded-{check}")
        elif mint(frame, 443, 2283):
            phone.tap(583, 2290, "Resend held letter")
            frame.save(phone.output / f"{n:02d}-resend-{check}.png")
        if int(elapsed / 6) not in seen:
            seen.add(int(elapsed / 6))
            frame.save(phone.output / f"{n:02d}-play-{check}.png")
    phone.screen("timeout")
    return False


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("serial")
    cli.add_argument("output", type=Path)
    cli.add_argument("--first", type=int, default=1)
    cli.add_argument("--last", type=int, default=12)
    cli.add_argument("--speed", type=int, choices=[1, 2, 3], default=3)
    cli.add_argument("--title", action="store_true", help="Start by tapping the title Play button")
    args = cli.parse_args()
    data = ROOT / "game" / "campaign"
    levels = []
    for region in json.loads((data / "index.json").read_text()):
        levels.extend(json.loads((data / (region + ".json")).read_text())["missions"])
    assert 1 <= args.first <= args.last <= len(levels)
    phone = Handset(args.serial, args.output)
    phone.memory()
    if args.title:
        phone.screen("title")
        phone.tap(532, 2014, "Start shift")
        time.sleep(0.85)
    for i in range(args.first - 1, args.last):
        if not play(phone, levels[i], ROUTES[i], args.speed):
            raise SystemExit("Check the captured board or failure before continuing.")
        if i < args.last - 1:
            phone.tap(498, 1630, "Next mission")
            time.sleep(0.85)
    print("Played through", args.last, flush=True)


if __name__ == "__main__":
    main()

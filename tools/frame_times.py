#!/usr/bin/env python3
"""Measure actual present intervals for the game's SurfaceView on an Android 15 or 16 AVD."""

import argparse
import itertools
import json
import os
import re
import shlex
import statistics
import subprocess
import time
from pathlib import Path

APP = "io.github.gadgethd.hopordrop"
cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("serial", help="Dedicated Android test emulator")
cli.add_argument("seconds", type=float)
cli.add_argument("output", type=Path, help="New JSON file")
args = cli.parse_args()
if not re.fullmatch(r"emulator-\d+", args.serial) or not 2 <= args.seconds <= 3600:
    cli.error("Select an emulator and 2 to 3600 seconds")
if args.output.exists():
    cli.error("Choose a new output file")


def shell(command):
    adb = [os.environ.get("ADB", "adb"), "-s", args.serial]
    return subprocess.check_output(adb + ["shell", command], timeout=8, text=True)


surfaces = [
    s
    for s in shell("dumpsys SurfaceFlinger --list").splitlines()
    if f"SurfaceView[{APP}/" in s and "](BLAST)" in s
]
if not surfaces:
    raise SystemExit("Launch the game in the foreground first")
surface = surfaces[-1].split("{")[-1].split(" parentId")[0]


def presents():
    latency = shell("dumpsys SurfaceFlinger --latency " + shlex.quote(surface))
    # The three columns are desired time, actual present, frame ready. Ignore
    # pending fences, empty rows and duplicate timestamps from overlapping polls.
    rows = [row.split() for row in latency.splitlines()[1:] if row.strip()]
    return {int(row[1]) for row in rows if len(row) == 3 and 0 < int(row[1]) < 2**63 - 1}


baseline = max(presents(), default=0)
frames = set()
start = time.monotonic()
while time.monotonic() - start < args.seconds:
    time.sleep(0.85)
    frames.update(t for t in presents() if t > baseline)
data = sorted(frames)
if len(data) < 4:
    raise SystemExit("No present timestamps. Check the running surface and Android version.")
ms = [(b - a) * 1e-6 for a, b in itertools.pairwise(data)]
quantiles = statistics.quantiles(ms, n=100, method="inclusive")
stats = {
    "frames": len(data),
    "duration": round(sum(ms) / 1000, 3),
    "fps": round(1000 / statistics.mean(ms), 2),
    "median_ms": round(statistics.median(ms), 2),
    "p95_ms": round(quantiles[94], 2),
    "p99_ms": round(quantiles[98], 2),
    "max_ms": round(max(ms), 2),
    "over_50ms": sum(d > 50 for d in ms),
}
print(json.dumps(stats), flush=True)
with args.output.open("x", encoding="utf-8") as out:
    json.dump({"metrics": stats, "presents_ns": [t - data[0] for t in data]}, out)

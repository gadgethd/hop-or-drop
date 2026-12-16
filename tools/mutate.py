#!/usr/bin/env python3
"""The unchanged public assertions must reject each deliberately broken simulator."""

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# One distinct public assertion per fault. Do not rely on compilation errors.
MUTANTS = {
    "duplicates": ("if k in p.seen:", "if false:", "duplicate suppressed at merge"),
    "terrain": ('if not edge.ends_with("!"):', "if true:", "terrain blocks"),
    "relay limit": ("for hop in int(level.limit) + 1:", "for hop in 64:", "limits exclude too-long detour"),
    "priority": (
        "urgent_done + urgent_left < level.priority",
        "urgent_done + urgent_left < 0",
        "priority independently required",
    ),
    "battery": ("cells -= 1", "cells -= 0", "filter payment"),
}


def test(game):
    cmd = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(game), "--script", "tests/run.gd"]
    run = subprocess.run(cmd, text=True, capture_output=True, timeout=60, check=False)
    report = run.stdout + run.stderr
    if "ERROR:" in report or "SIM |" not in report:
        raise RuntimeError("A script failure cannot count as a killed mutant.\n" + report[-1150:])
    return run.returncode, report


def main():
    with tempfile.TemporaryDirectory(prefix="hop-spec-") as folder:
        copy = Path(folder)
        game = copy / "game"
        for part in ("campaign", "core", "tests"):
            shutil.copytree(ROOT / "game" / part, game / part)
        (copy / "docs").mkdir()
        shutil.copy2(ROOT / "docs/sample-region.json", copy / "docs")
        shutil.copy2(ROOT / "game/project.godot", game)
        path = game / "core/mesh.gd"
        source = path.read_text()
        status, log = test(game)
        if status or "0 failures" not in log:
            raise RuntimeError("Unmodified control failed.\n" + log[-900:])
        print("Control passed")
        for label, (before, after, assertion) in MUTANTS.items():
            if source.count(before) != 1:
                raise ValueError("Stale mutation target " + label)
            path.write_text(source.replace(before, after))
            status, log = test(game)
            if status != 1 or "FAIL | " + assertion not in log:
                raise RuntimeError("Expected assertion was not triggered for " + label + "\n" + log[-900:])
            print(f"Rejected broken {label} behaviour by '{assertion}'")
        print(f"Mutation check: {len(MUTANTS)}/{len(MUTANTS)} broken implementations rejected")


if __name__ == "__main__":
    main()

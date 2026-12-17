#!/usr/bin/env python3
"""Verify the actual APK zip. --match-imports is for the machine doing the export."""

import argparse
import hashlib
import json
import re
import struct
import zipfile
from pathlib import Path

GAME = Path(__file__).resolve().parents[1] / "game"


def require(yes, message):
    if not yes:
        raise SystemExit(message)


def check_native(archive, name):
    # zipalign checks archive offsets. The loader also needs the segments
    # within each ELF to be aligned, even for a compressed .so in the APK.
    data = archive.read(name)
    abi = name.split("/")[1]
    require(data.startswith(b"\x7fELF\x02\x01"), "Expected 64-bit little-endian ELF in " + name)
    machine = struct.unpack_from("<H", data, 18)[0]
    require(machine == {"arm64-v8a": 183, "x86_64": 62}.get(abi), "ABI mismatch in " + name)
    start = struct.unpack_from("<Q", data, 32)[0]
    size, count = struct.unpack_from("<HH", data, 54)
    require(size == 56 and start + count * size <= len(data), "Bad program headers in " + name)
    loads = 0
    for index in range(count):
        kind, _, offset, address, _, _, _, alignment = struct.unpack_from(
            "<IIQQQQQQ", data, start + index * size
        )
        if kind == 1:  # PT_LOAD
            require(alignment >= 16384 and (offset - address) % 16384 == 0, "16 KB alignment in " + name)
            loads += 1
    require(loads, "No loadable segment in " + name)
    return loads


def content_digest(archive):
    """Compare exports across clean machines, ignoring index order and signing."""
    digest = hashlib.sha256()
    # These files describe the other entries. Godot enumerates the sparse
    # index in filesystem order. Every referenced asset is hashed separately.
    ignore = {
        "assets/assets.sparsepck",
        "META-INF/MANIFEST.MF",
        "META-INF/HOP-TEST.SF",
        "META-INF/HOP-TEST.RSA",
    }
    for name in sorted(set(archive.namelist()) - ignore):
        digest.update(name.encode("utf-8") + b"\0")
        digest.update(hashlib.sha256(archive.read(name)).digest())
    return digest.hexdigest()


def audit(path, match):
    with zipfile.ZipFile(path) as archive:
        files = set(archive.namelist())
        require(len(files) == len(archive.infolist()), "Duplicate archive entry")
        require(
            not any(
                n.startswith("assets/tests/") or n.endswith((".keystore", ".p12", ".jks", ".blend"))
                for n in files
            ),
            "Private or test content",
        )
        for abi in ["arm64-v8a", "x86_64"]:
            require("lib/" + abi + "/libgodot_android.so" in files, "Missing Godot library " + abi)
        libraries = sorted(n for n in files if n.startswith("lib/") and n.endswith(".so"))
        segments = sum(check_native(archive, n) for n in libraries)
        print(f"16 KB ELF alignment verified on {segments} segments in {len(libraries)} native libraries")
        require("assets/project.binary" in files, "No Godot project")
        require("assets/assets.sparsepck" in files, "No Godot asset index")
        for folder, suffix in [
            ("campaign", "*.json"),
            ("fonts", "*.txt"),
            ("credits", "*.txt"),
            ("audio", "bank.json"),
        ]:
            for asset in (GAME / folder).glob(suffix):
                name = asset.relative_to(GAME).as_posix()
                require(asset.read_bytes() == archive.read("assets/" + name), "Data mismatch " + name)
        for key in ["COPYRIGHT", "LICENSE"]:
            require(f"assets/credits/Godot-{key}.txt" in files, "Missing Godot notice")
        audio = json.loads(archive.read("assets/audio/bank.json"))
        regions = json.loads(archive.read("assets/campaign/index.json"))
        levels = []
        required = {"art/title.png", "art/blackout.png", "art/tower.png"}
        for name in regions:
            pack = json.loads(archive.read("assets/campaign/" + name + ".json"))
            require(
                "score_" + pack["music"] in audio and "air_" + pack["ambience"] in audio,
                "Missing regional audio " + name,
            )
            for level in pack["missions"]:
                levels.append(level["id"])
                default = pack["art"].get("map_prefix", "map_") + level["id"]
                required.add("art/" + level.get("map_art", default) + ".png")
        require(len(set(levels)) == len(levels) >= 12, "Mission list")
        require(len(audio) >= 36 and sum(v["loop"] for v in audio.values()) >= 9, "Audio inventory")
        require("last_call" in audio, "Missing Coastwatch call sign")
        required.update(f"art/cutter{i}.png" for i in range(1, 7))
        required.update("audio/" + a["file"] for a in audio.values())
        for folder in ("art", "audio", "fonts"):
            for meta in (GAME / folder).glob("*.import"):
                src = meta.with_suffix("")
                require(
                    src.exists() and src.stat().st_size > 150, "Missing source or LFS pointer " + src.name
                )
                required.add(src.relative_to(GAME).as_posix())
        for name in sorted(required):
            metadata = archive.read("assets/" + name + ".import").decode()
            paths = re.findall(r'^path(?:\.\w+)?="res://([^"]+)"', metadata, re.MULTILINE)
            require(paths, "No import for " + name)
            for imported in paths:
                require(imported.startswith(".godot/imported/") and ".." not in imported, "Unexpected path")
                item = "assets/" + imported
                require(archive.getinfo(item).file_size > 100, "Empty import for " + name)
                if match:
                    require(
                        archive.read(item) == (GAME / imported).read_bytes(), "Payload mismatch for " + name
                    )
        print(
            f"APK verified. {len(levels)} missions, {len(audio)} sounds, {len(required)} imports"
            + (" matched byte for byte" if match else " resolved")
            + ", notices and both ABIs"
        )
        print("Content SHA-256", content_digest(archive))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("apk", type=Path)
    cli.add_argument("--match-imports", action="store_true")
    args = cli.parse_args()
    audit(args.apk, args.match_imports)

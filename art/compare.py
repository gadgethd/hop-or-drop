"""Compare a second Cycles bake with the 8-bit runtime artwork, without image editing."""

import argparse
from pathlib import Path

from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[1]


def verify(folder):
    total = 0
    different = 0
    largest = 0
    sources = sorted((ROOT / "game/art").glob("*.png"))
    for image in sources:
        with Image.open(image) as source, Image.open(folder / image.name) as proof:
            if source.size != proof.size or source.mode != proof.mode:
                raise ValueError(f"Shape mismatch in {image.name}")
            diff = ImageChops.difference(source, proof)
            delta = max(v for _, v in diff.getextrema())
            different += sum(n for i, n in enumerate(diff.histogram()) if i % 256)
            total += source.width * source.height * len(source.getbands())
            largest = max(delta, largest)
            print(image.name, source.size, "max channel change", delta)
    print(f"{len(sources)} files, {different}/{total} channel values changed, maximum {largest}/255")
    if len(sources) < 33 or largest > 1 or different / total > 0.0002:
        raise SystemExit("Inspect render differences before updating the runtime art.")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("proof", nargs="?", type=Path, default=ROOT / ".work/render")
    verify(cli.parse_args().proof)

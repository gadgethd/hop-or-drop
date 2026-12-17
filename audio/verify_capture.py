"""Check digital playback captured on a dedicated offline Android test emulator.

See docs/qa/AUDIO.md for the three recordings. Reads only operator-supplied WAVs.
Reports normalised correlation at the join, not just nominal file duration.
"""

import argparse
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import correlate, resample_poly

SOUNDS = Path(__file__).resolve().parents[1] / "game/audio"
HZ = 48000


def require(value, description):
    if not value:
        raise ValueError(description)


def capture(path, minimum):
    x, rate = sf.read(path, always_2d=True)
    require(rate == HZ and len(x) >= HZ * minimum and x.shape[1] == 2, f"Check format and length of {path}")
    require(np.max(np.abs(x)) < 1, f"Clipped recording {path}")
    return x


def source(name):
    x, rate = sf.read(SOUNDS / name)
    return resample_poly(x[:, 0], HZ, rate)


def correlations(x, template):
    # Match with positive gain only. A constant gain from the Android mixer
    # or a bus fader does not affect the score.
    size = len(template)
    require(size > 0 and len(x) >= size, "Capture is shorter than the reference")
    energy = np.insert(np.cumsum(x * x), 0, 0)
    power = np.maximum(energy[size:] - energy[:-size], 0)
    products = correlate(x, template, "valid", method="fft")
    return products / (np.sqrt(power) * np.linalg.norm(template) + 1e-12)


def match(x, template):
    scores = correlations(x, template)
    best = int(np.argmax(scores))
    return best, float(scores[best])


def check_controls(path):
    output = capture(path, 40)

    def part(first, last):
        return output[round(first * HZ) : round(last * HZ)]

    for name, start, stop, silent in [
        ("default", 1, 4, False),
        ("music and air down", 5.5, 6.4, True),
        ("effects only", 6.8, 9.5, False),
        ("all faders down", 12, 14.5, True),
        ("restored", 16, 17.5, False),
        ("mute", 19.5, 21.5, True),
        ("unmute", 24, 26, False),
        ("Home", 28, 31.5, True),
        ("return", 35, 38, False),
    ]:
        peak = np.max(abs(part(start, stop)))
        if silent:
            require(peak == 0, f"Expected digital silence in {name}")
            print(f"{name}: digital silence")
        else:
            require(peak > 0.001, f"No signal in {name}")
            print(f"{name}: {20 * np.log10(peak):.2f} dBFS peak")
    sample, score = match(part(5, 10)[:, 0], source("rescue.wav"))
    print(f"rescue: {5 + sample / HZ:.3f} s, correlation {score:.6f}")
    require(score > 0.98, "Effects button did not play the expected rescue cue")


def check_loop(path, asset):
    ref = source(asset)
    nominal = len(ref)
    x = capture(path, nominal / HZ + 7)[HZ:-HZ, 0]
    # Cross-correlate the last and first second over the actual loop seam.
    # If the start of a recording coincides with the seam, use the next one.
    join, seam_score = match(x, np.concatenate((ref[-HZ:], ref[:HZ])))
    offset, repeat_score = match(x[nominal - HZ :], x[: 3 * HZ])
    actual = nominal + offset - HZ
    print(
        f"{asset}: seam at {2 + join / HZ:.3f} s, correlation {seam_score:.6f}, "
        f"period {actual / HZ:.6f} s, repeat correlation {repeat_score:.6f}"
    )
    require(abs(actual - nominal) < HZ * 0.005, "Period drifted by more than five milliseconds")
    require(min(seam_score, repeat_score) > 0.98, "Loop join or repeated passage changed")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("controls", type=Path)
    cli.add_argument("music", type=Path)
    cli.add_argument("air", type=Path)
    args = cli.parse_args()
    check_controls(args.controls)
    check_loop(args.music, "score_tees.ogg")
    check_loop(args.air, "air_estuary.ogg")

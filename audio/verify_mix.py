"""Identify the score, ambience and individual cues in live Android playback.

The game has no instrumentation. Feed this a stereo playback recording made
during one region of an actual shift. See docs/qa/AUDIO.md for test procedure.
"""

import argparse
import json
import math
from fractions import Fraction
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.fft import irfft, rfft
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, find_peaks, resample_poly, sosfilt
from verify_capture import HZ as PLAYBACK_HZ
from verify_capture import correlations, match, require, source

GAME = Path(__file__).resolve().parents[1] / "game"
SOUNDS = GAME / "audio"
REGIONS = json.loads((GAME / "campaign/index.json").read_text())
HZ = 8000
# From the isolated 48 s music and 28 s ambience periods on the test AVD.
# This small, fixed correction applies equally to all candidate regions.
CLOCK_RATIO = 1.000010


def left(path):
    x, rate = sf.read(path, always_2d=True, dtype="float32")
    return resample_poly(x[:, 0], HZ, rate).astype(np.float64)


def texture(wave):
    # Bring out the distinctive higher frequencies. Reduce the dominance of
    # changes in volume when the game ducks the mix for an urgent message.
    edge = np.diff(wave, prepend=wave[0]) + 0.04 * wave
    power = np.maximum(uniform_filter1d(edge * edge, HZ // 10), 0)
    return edge / np.sqrt(1e-7 + power)


def circular(a, b):
    return irfft(rfft(a) * rfft(b).conj(), len(a))


def bed_match(signal, path):
    # Fold the recording over a candidate's period. For every possible start
    # phase, compare the FULL signal against that repeating candidate. Use
    # actual per-phase energy so that partial cycles are properly weighted.
    ref = texture(left(path))
    n = len(ref)
    positions = np.arange(len(signal)) % n
    summed = np.bincount(positions, weights=signal, minlength=n)
    counts = np.bincount(positions, minlength=n)
    energy = np.maximum(circular(counts, ref * ref), 0)
    scores = circular(summed, ref) / (np.linalg.norm(signal) * np.sqrt(energy) + 1e-12)
    best = int(np.argmax(scores))
    return float(scores[best]), best, n


def incident_theme(raw, hazard):
    # The antagonist's loop fades in on a mark and stops when danger clears.
    # Test a sustained warning using four seconds after the fade. Independently
    # require its own radio cue at the inferred onset, within 50 ms.
    phrase = left(SOUNDS / "score_blackout.ogg")[2 * HZ : 6 * HZ]
    sample, strength = match(raw, phrase)
    start = sample - 2 * HZ
    print(f"Blackout onset {start / HZ:.3f} s, phrase correlation {strength:.4f}")
    require(strength > 0.5 and start >= 0, "No sustained Blackout phrase")
    ref = left(SOUNDS / (hazard + ".wav"))
    offset = max(0, start - HZ // 20)
    mark, score = match(raw[offset : start + len(ref) + HZ // 20], ref)
    print(f"{hazard} onset {(offset + mark) / HZ:.3f} s, cue correlation {score:.4f}")
    require(score > 0.6, "No matching incident cue at the Blackout onset")


def weak_link(playback):
    # Keep the 48 kHz samples. A broadband noise burst needs a more precise
    # alignment than a sustained pitched note. The upper part of its band is
    # distinguishable even under a much louder, low musical note.
    band = butter(3, [2000, 5100], fs=PLAYBACK_HZ, btype="bandpass", output="sos")
    ref = source("weak.wav")
    offset, strength = match(sosfilt(band, playback), sosfilt(band, ref))
    cut = playback[offset : offset + len(ref)].astype(np.float64)
    full = np.dot(cut, ref) / (np.linalg.norm(cut) * np.linalg.norm(ref) + 1e-12)
    print(
        f"weak at {offset / PLAYBACK_HZ:.3f} s, correlation {strength:.4f} in 2–5.1 kHz, "
        f"{full:.4f} full band at same offset"
    )
    require(strength > 0.90, "No clear match for the weak-link crackle")


def rising_hops(raw):
    # A learned route with three clear links to successive repeaters at 1x.
    # Each clear link takes 10 ticks, with a 1-tick turn before the next.
    # Compare all three pitches in time order, within 80 ms of each interval.
    ref = left(SOUNDS / "hop.wav")
    scores = []
    for pitch in (1.0, 1.12246, 1.25992):
        ratio = Fraction(1 / pitch).limit_denominator(500)
        note = resample_poly(ref, ratio.numerator, ratio.denominator)
        scores.append(correlations(raw, note))
    gap, slack = round(1.1 * HZ), round(0.08 * HZ)
    best = []
    for start in find_peaks(scores[0], distance=HZ // 4, height=0.6)[0]:
        hits = [(int(start), scores[0][start])]
        for series in scores[1:]:
            centre = hits[-1][0] + gap
            lo, hi = centre - slack, centre + slack + 1
            if lo >= len(series):
                break
            offset = lo + int(np.argmax(series[lo:hi]))
            hits.append((offset, series[offset]))
        if len(hits) == 3 and min(x[1] for x in hits) > min((x[1] for x in best), default=0):
            best = hits
    for i, (offset, strength) in enumerate(best, 1):
        print(f"hop {i} at {offset / HZ:.3f} s, correlation {strength:.4f}")
    require(len(best) == 3 and min(x[1] for x in best) > 0.60, "No three ascending direct hops in sequence")


def analyse(path, region, cues, encounter, crackle=False, hops=False):
    pack = json.loads((GAME / "campaign" / (region + ".json")).read_text())
    output, rate = sf.read(path, always_2d=True, dtype="float32")
    require(rate == PLAYBACK_HZ and output.shape[1] == 2, "Expected a 48 kHz stereo Android capture")
    peak = np.max(np.abs(output))
    require(0.001 < peak < 1, "Silent or clipped playback")
    stereo_power = np.mean(output * output)
    mono_power = np.mean(np.mean(output, axis=1) ** 2)
    print(
        f"{region} {len(output) / rate:.2f} s, peak {20 * np.log10(peak):.2f} dBFS, "
        f"mono change {10 * np.log10(mono_power / stereo_power):.3f} dB"
    )
    if crackle:
        weak_link(output[:, 0])
    raw = resample_poly(output[:, 0], HZ, rate).astype(np.float64)
    del output
    samples = np.arange(0, len(raw) - 1, CLOCK_RATIO)
    x = texture(np.interp(samples, np.arange(len(raw)), raw))
    phases = []
    for key, prefix in [("music", "score_"), ("ambience", "air_")]:
        target = prefix + pack[key]
        candidates = {}
        for asset in sorted(SOUNDS.glob(prefix + "*.ogg")):
            # The antagonist fades in and out. It is never a continuous region bed.
            if asset.stem != "score_blackout":
                candidates[asset.stem] = bed_match(x, asset)
        score, shift, period = candidates.pop(target)
        require(len(x) > period + 4 * HZ, f"Capture at least one full cycle of {target} plus four seconds")
        other = max(t[0] for t in candidates.values())
        print(f"{target} {score:.4f}, highest other region {other:.4f}, phase {shift / HZ:.5f} s")
        require(score > 0.12 and score > 2 * other, f"Cannot distinguish {target} from alternatives")
        phases.append((shift, period))
    # Both players start on the same frame, but the two loops have different
    # lengths. Their playback offsets should agree modulo their common period.
    (a, p), (b, q) = phases
    residual = abs(math.remainder(a - b, math.gcd(p, q))) / HZ
    print(f"Shared start discrepancy {residual * 1000:.3f} ms")
    require(residual < 0.005, "Score and ambience do not share a start")
    if encounter:
        incident_theme(raw, encounter)
    if hops:
        rising_hops(raw)
    for cue in cues:
        # Isolated one-shots have a fixed pitch. Hops intentionally do not.
        ref = left(SOUNDS / (cue + ".wav"))
        sample, strength = match(raw, ref)
        print(f"{cue} at {sample / HZ:.3f} s, correlation {strength:.4f}")
        require(strength > 0.60, f"No clear reference match for {cue}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("region", choices=REGIONS)
    parser.add_argument("wav", type=Path)
    parser.add_argument("--encounter", choices=["cutter", "ghost", "push"])
    parser.add_argument("--crackle", action="store_true", help="Match the 2–5.1 kHz weak-link burst")
    parser.add_argument(
        "--hops", action="store_true", help="Require three rising hops spaced 1.1 s apart at 1x"
    )
    parser.add_argument("--cues", nargs="+", default=[], choices=sorted(p.stem for p in SOUNDS.glob("*.wav")))
    args = parser.parse_args()
    analyse(args.wav, args.region, args.cues, args.encounter, args.crackle, args.hops)

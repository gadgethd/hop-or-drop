"""Decode actual shipping assets. Fail on clipping, bad loops, missing
frames, mono cancellation or cues that disappear in a phone bandpass."""

import json
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

folder = Path(__file__).resolve().parents[1] / "game" / "audio"
bank = json.loads((folder / "bank.json").read_text())


def level(a):
    return np.sqrt(np.mean(a * a))


def db(ratio):
    return 20 * np.log10(max(ratio, 1e-8))


def audit():
    stats = []
    for key, desc in bank.items():
        path = folder / desc["file"]
        a, sr = sf.read(path, always_2d=True)
        assert len(a) == desc["frames"] and sr == 32000 and a.shape[1] == 2, key
        mono = a.mean(axis=1)
        phone = sosfilt(butter(3, [290, 5100], fs=sr, btype="bandpass", output="sos"), mono)
        p = np.max(abs(a))
        fold = db(level(mono) / level(a))
        band = db(level(phone) / level(mono))
        seam = np.max(abs(a[0] - a[-1])) if desc["loop"] else 0
        assert 0.05 < p < 0.89 and fold > -3.1 and np.isfinite(a).all(), key
        if desc["loop"]:
            assert abs(seam) < 0.016 and "loop=true" in Path(str(path) + ".import").read_text(), key
        else:
            assert band > -14, key
        print(
            f"{key:17s} {len(a) / sr:6.2f}s  {db(p):5.1f} peak  {db(level(a)):5.1f} RMS  {fold:+5.2f} mono  {band:+5.1f} phone  {seam:.6f} seam"
        )
        stats.append((p, fold, band, seam))
    print("Files", len(stats), "loops", sum(v["loop"] for v in bank.values()))
    print(
        f"Highest peak dBFS {db(max(row[0] for row in stats)):.2f}, "
        f"worst mono change {min(row[1] for row in stats):.3f} dB, "
        f"max boundary step {max(row[3] for row in stats):.6f}"
    )


if __name__ == "__main__":
    audit()

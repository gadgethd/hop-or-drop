"""Hop or Drop • original score and foley, synthesised from a clean buffer.
No sample pack, field recordings, model output, station audio or external loops.
Run with Python 3.13 and audio/requirements.txt from any directory.
"""

import io
import json
import struct
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SR = 32000
TAU = 2 * np.pi
R = np.random.default_rng(843921)
OUT = Path(__file__).resolve().parents[1] / "game" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
manifest = {}


def clock(d):
    return np.arange(round(d * SR), dtype=np.float64) / SR


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def wave(f, t, phase=0):
    return np.sin(TAU * f * t + phase)


def glide(start, end, t):
    return np.sin(TAU * (start * t + 0.5 * (end - start) * t * t / t[-1]))


def env(t, a=0.005, r=0.016):
    return (
        np.sin(np.minimum(t / a, 1) * np.pi / 2) ** 2
        * np.sin(np.minimum((t[-1] - t) / r, 1) * np.pi / 2) ** 2
    )


def air(t, lo=180, hi=2800):
    sos = signal.butter(3, [lo, hi], fs=SR, btype="band", output="sos")
    n = signal.sosfilt(sos, R.normal(size=t.size))
    return n / max(0.001, n.std())


def buf(seconds):
    return np.zeros((clock(seconds).size, 2))


def put(out, sec, src, gain=1, pan=0):
    i = round(sec * SR) % len(out)
    if src.ndim == 1:
        src = src[:, None]
    part = src * gain * np.sqrt([1 - pan, 1 + pan])
    n = min(len(out) - i, len(part))
    out[i : i + n] += part[:n]
    rem = part[n:]
    while len(rem):
        out[: len(rem)] += rem[: len(out)]
        rem = rem[len(out) :]


def note(key, d=1.1, style="tine"):
    t = clock(d)
    f = hz(key)
    wob = 0.047 * wave(3.2, t) + 0.073 * wave(0.7, t)
    if style == "tine":
        strike = 0.05 * air(t, 1800, 5800) * np.exp(-t * 99)
        return (
            wave(f, t, 0.63 * np.exp(-11 * t) * wave(f * 2.001, t) + wob) * np.exp(-t * 2.7)
            + 0.35 * wave(f * 2.01, t) * np.exp(-6 * t)
            + 0.18 * wave(f * 4.19, t) * np.exp(-12 * t)
            + strike
        ) * env(t, 0.002, 0.11)
    if style == "reed":
        f0 = (
            wave(f, t, wob * 3)
            + 0.27 * wave(f * 2, t, wob * 6)
            + 0.14 * wave(f * 3, t, wob * 9)
            + 0.05 * air(t, 720, 2400)
        )
        return f0 * env(t, 0.22, 0.31) * (0.89 + 0.11 * wave(2.4, t))
    if style == "pad":
        return (
            wave(f, t, wob * 2)
            + 0.44 * wave(f * 1.0034, t, 0.8)
            + 0.23 * wave(f * 2, t)
            + 0.073 * wave(f * 3 + 0.2, t)
        ) * env(t, d * 0.31, d * 0.35)
    if style == "wire":
        return sum(
            wave(f * (k + 0.00055 * k * k), t, R.uniform(-0.3, 0.3)) * np.exp(-(2.1 + k * 1.34) * t) / k**0.9
            for k in range(1, 8)
        ) * env(t, 0.004, 0.1)
    if style == "horn":
        return (
            wave(f, t, wob * 2)
            + 0.39 * wave(f * 1.499, t)
            + 0.21 * wave(2 * f, t, 0.6)
            + 0.12 * wave(3 * f, t)
        ) * env(t, 0.31, 0.65)
    return (wave(f, t) + 0.25 * wave(f * 2, t, 0.54)) * np.exp(-4 * t) * env(t, 0.015, 0.06)


def tin(d=0.26):
    t = clock(d)
    return (
        sum(
            amp * wave(freq, t) * np.exp(-dec * t)
            for freq, amp, dec in [(430, 1, 42), (710, 0.68, 56), (1801, 0.5, 36), (2540, 0.17, 27)]
        )
        + 0.66 * air(t, 1000, 4690) * np.exp(-156 * t)
    ) * env(t, 0.001, 0.02)


def space(out, amount=0.15, lag=0.294):
    base = out.copy()
    for step, decay in [(1, 1), (2, 0.56), (3, 0.32), (4, 0.22), (6, 0.08)]:
        out += np.roll(base[:, ::-1] if step % 2 else base, round(SR * lag * step), axis=0) * (decay * amount)
    return out


def stable_serial(raw, name):
    # The Vorbis encoder chooses a random Ogg serial. Use a stable one and
    # recompute the enclosing page checksums without touching the audio.
    a = bytearray(raw)
    serial = zlib.crc32(name.encode())
    lut = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ (0x04C11DB7 if r & 0x80000000 else 0)) & 0xFFFFFFFF
        lut.append(r)
    pos = 0
    while pos < len(a):
        assert a[pos : pos + 4] == b"OggS"
        n = a[pos + 26]
        end = pos + 27 + n + sum(a[pos + 27 : pos + 27 + n])
        struct.pack_into("<I", a, pos + 14, serial)
        struct.pack_into("<I", a, pos + 22, 0)
        crc = 0
        for b in a[pos:end]:
            crc = ((crc << 8) & 0xFFFFFFFF) ^ lut[((crc >> 24) ^ b) & 0xFF]
        struct.pack_into("<I", a, pos + 22, crc)
        pos = end
    return a


def save(name, out, peak=0.6, loop=False, rms=None):
    if out.ndim == 1:
        out = np.stack([out, out], axis=1)
    # Circular high pass keeps DC off the mix. Short ramps protect all joins.
    pre = min(SR // 5, len(out))
    out = signal.sosfilt(
        signal.butter(2, 63, btype="highpass", fs=SR, output="sos"), np.concatenate([out[-pre:], out]), axis=0
    )[pre:]
    if rms:
        out = np.tanh(out * (rms / np.sqrt(np.mean(out**2))) / peak) * peak
    out = out * peak / (np.max(abs(out)) + 0.00001)
    out *= env(clock(len(out) / SR), 0.005 if loop else 0.001, 0.005 if loop else 0.003)[:, None]
    filename = name + (".ogg" if loop else ".wav")
    if loop:
        data = io.BytesIO()
        sf.write(data, out, SR, format="OGG", subtype="VORBIS", compression_level=0.45)
        (OUT / filename).write_bytes(stable_serial(data.getvalue(), name))
    else:
        sf.write(OUT / filename, out, SR, subtype="PCM_16")
    manifest[name] = {"file": filename, "frames": len(out), "loop": loop}


def piece(i, name):
    beat = [0.75, 0.6875, 0.625, 0.875][i]
    out = buf(64 * beat)
    # Four related modal phrases, answering a rising D / A / E call.
    roots = [
        [38, 34, 41, 36, 38, 34, 36, 33, 38, 34, 41, 36, 43, 41, 36, 38],
        [38, 41, 43, 36, 38, 45, 43, 36, 34, 41, 36, 43, 38, 36, 41, 38],
        [38, 36, 34, 41, 43, 41, 36, 38, 41, 36, 43, 38, 34, 41, 36, 38],
        [38, 38, 36, 34, 38, 41, 43, 38, 34, 36, 38, 45, 43, 36, 34, 38],
    ][i]
    melody = [
        [[62, 69, 76, 74], [65, 69, 72, 67], [62, 69, 74, 76], [67, 65, 64, 62]],
        [[62, 67, 69, 72], [69, 77, 74, 69], [65, 72, 77, 76], [67, 69, 64, 62]],
        [[62, 69, 76, 77], [74, 72, 69, 67], [65, 69, 72, 76], [74, 69, 67, 62]],
        [[62, 69, 74, 76], [72, 69, 67, 62], [57, 62, 69, 72], [67, 65, 64, 62]],
    ][i]
    for j, root in enumerate(roots):
        s = beat * j * 4
        triad = [root + 12, root + 19, root + 24 + (3 if root in [38, 43, 45, 33] else 4)]
        for n, k in enumerate(triad):
            put(
                out,
                s - 0.47 * beat + n * 0.04,
                note(k, beat * 5.52, "pad"),
                [0.26, 0.15, 0.105][n],
                [-0.22, 0.28, 0.04][n],
            )
        if i != 3 or j % 2 == 0:
            put(out, s, note(root, 1.44, "bass"), 0.42)
        for k in [0, 1.5, 2.5, 3.5]:
            if (j % 4 == 3 and k > 2) or (i == 3 and k != 1.5):
                continue
            put(
                out,
                s + k * beat,
                note(triad[int(k * 2 + j) % 3], 1.38, "wire" if i in [1, 2] else "tine"),
                0.116 if k else 0.16,
                0.29 * np.sin(j + k),
            )
        if i != 3:
            t = clock(0.31)
            kick = wave(93, t, -5 * np.exp(-41 * t)) * np.exp(-15 * t) * env(t, 0.002, 0.02)
            put(out, s, kick, 0.35)
            if j % 4 != 3:
                put(out, s + beat * 2.52, kick, 0.14)
            for time in [0.5, 2, 3.5] if i == 2 else [1, 3]:
                brush = air(t, 1300, 5900) * env(t, 0.013, 0.16) * np.exp(-22 * t)
                put(out, s + time * beat, brush, 0.045 if time == 2 else 0.024, 0.4)
        if j % 4 == 0:
            for k, key in enumerate(melody[j // 4]):
                at = s + [0.5, 2, 3.5, 6][k] * beat
                put(out, at, note(key, 2.3, "tine" if i == 0 else "wire"), 0.41, -0.24 + 0.13 * k)
                if i in (1, 3) or j == 8:
                    put(out, at + 0.06, note(key - 12, beat * 1.85, "reed"), 0.24, 0.22)
            for k in (0, 1, 2):
                put(out, s + (9 + k * 1.5) * beat, note(melody[j // 4][2 - k] - 12, 2.4, "tine"), 0.24, -0.3)
    save("score_" + name, space(out, 0.21, beat * 0.75), 0.48, True, 0.102)


def bed(i, name):
    t = clock(28)
    out = buf(28)
    pulse = 0.67 + 0.18 * wave(5 / 28, t) + 0.09 * wave(13 / 28, t) + 0.1 * wave(2 / 28, t)
    wind = air(t, 125 + i * 47, 625 + i * 89) * pulse
    for k in range(2):
        out[:, k] += wind * 0.68 + air(t, 510, 2080) * pulse * 0.14 + air(t, 205, 540) * 0.19
    if i == 0:
        hum = (wave(100, t) + 0.48 * wave(200, t) + 0.22 * wave(302, t)) * (0.32 + 0.1 * wave(3 / 28, t))
        put(out, 0, hum)
        for s in [1.3, 2.61, 11.1, 16.6, 25.81]:
            put(out, s, tin(), 0.26, -0.32)
        put(out, 6.2, note(41, 3.65, "horn"), 0.72, 0.35)
        put(out, 20.4, note(38, 3.13, "horn"), 0.6, -0.2)
    if i == 1:
        for s in [2.12, 2.5, 12.86, 18.42, 24.3]:
            v = clock(0.74)
            put(out, s, (glide(1350, 1860, v) + 0.39 * glide(1720, 2200, v)) * env(v, 0.09, 0.45), 0.14, 0.47)
        for j in range(12):
            put(out, j * 2.33, note(51, 2.33, "wire"), 0.24, -0.74)
    if i == 2:
        for j in range(6):
            v = clock(6.9)
            surf = env(v, 1.84, 5.06) ** 2 * (0.86 * air(v, 132, 766) + 0.27 * air(v, 700, 3300))
            put(out, 28 * j / 6, surf, 0.72, (-1) ** j * 0.32)
        for s in [3.15, 16.74, 17.15, 23.6]:
            put(out, s, note(74, 2.6), 0.46, 0.46)
    if i == 3:
        gust = wave(294, t, 0.63 * wave(9 / 28, t)) * pulse + 0.37 * wave(440, t, wave(11 / 28, t))
        put(out, 0, gust, 0.23, -0.17)
        put(out, 12.55, note(50, 4.12, "reed"), 0.47, 0.7)
        for j in range(8):
            v = clock(0.45)
            put(
                out,
                R.uniform(0, 28),
                air(v, 1250, 3650) * np.exp(-18 * v) * env(v, 0.001, 0.1),
                0.34,
                R.uniform(-0.78, 0.78),
            )
    save("air_" + name, space(out, 0.13, 0.61), 0.44, True, 0.076)


def darkness():
    out = buf(16)
    for j, root in enumerate([38, 39, 32, 33]):
        s = j * 4
        put(out, s - 0.8, note(root + 12, 5.6, "pad"), 0.38, -0.11)
        put(out, s, note(root + 18, 4, "reed"), 0.14, 0.2)
        for u, n in enumerate([0, 12, 7, 1]):
            put(out, s + [0, 0.61, 1.24, 2.55][u], note(root + n, 1.7, "wire"), 0.74)
        for k in range(8):
            t = clock(0.44)
            put(
                out,
                s + 0.5 * k,
                0.24 * glide(166, 83, t) * np.exp(-12 * t) * env(t, 0.002, 0.1)
                + 0.02 * air(t, 830, 2370) * env(t, 0.17, 0.21),
                1,
            )
    save("score_blackout", space(out, 0.18, 0.41), 0.49, True, 0.095)


def coastwatch():
    # Two keyed bursts from the estuary, answered by the horn fifth.
    # End before the first hop. The brighter rescue cadence answers it.
    call = buf(1.03)
    for start, pitch in [(0.008, 69), (0.173, 74)]:
        t = clock(0.145)
        f = hz(pitch)
        tone = wave(f, t, 0.16 * wave(6.0, t)) + 0.36 * wave(2.01 * f, t)
        put(call, start, tone * env(t, 0.012, 0.041), 0.61)
    put(call, 0.116, note(50, 0.90, "horn"), 0.58)
    put(call, 0.194, note(62, 0.73, "horn"), 0.38)
    save("last_call", call, 0.62)


def fx():
    def chord(name, keys, spacing, gain=0.59, style="tine", duration=0.83):
        out = buf(len(keys) * spacing + duration + 0.18)
        for j, nn in enumerate(keys):
            if not isinstance(nn, list):
                nn = [nn]
            for k, m in enumerate(nn):
                put(
                    out,
                    spacing * j + 0.008 * k,
                    note(m, duration, style),
                    0.76 / np.sqrt(len(nn)),
                    0.1 * np.sin(j),
                )
        save(name, space(out, 0.13, 0.11), gain)

    def static(d, level=1, lo=890, hi=4500):
        t = clock(d)
        return air(t, lo, hi) * env(t, 0.006, 0.05) * level

    def burst(out, d=1, s=0):
        t = clock(d)
        n = air(t, 680, 4950)
        gate = (0.5 + 0.5 * wave(18, t, 1.82 * wave(9, t))) ** 8
        put(out, s, n * gate * env(t, 0.005, 0.09), 0.16)

    click = buf(0.43)
    put(click, 0.006, tin(), 0.74)
    put(click, 0.061, tin(), 0.42)
    t = clock(0.31)
    put(click, 0.029, glide(243, 117, t) * np.exp(-19 * t) * env(t, 0.004, 0.04), 1.17)
    put(click, 0.091, note(69, 0.27, "wire"), 0.39)
    save("place", click, 0.69)
    save("tap", tin(0.11), 0.39)
    chord("undo", [69, 62], 0.062, 0.45, "wire", 0.36)
    chord("guard", [[50, 62], 69, 74, 78], 0.063)
    chord("resend", [62, 69, 74, 81], 0.047, 0.57, "wire")
    chord("send", [62, 67], 0.043, 0.33, "wire", 0.31)
    chord("hop", [74], 0.01, 0.51, "tine", 0.36)
    chord("deliver", [76, [74, 81]], 0.121, 0.48, "tine", 0.68)
    chord("rescue", [[50, 62], 69, 74, 76, [62, 78, 81], [74, 86]], 0.109, 0.67, "tine", 1.2)
    chord("online", [64, 69, 74], 0.081, 0.48, "wire")
    chord("win", [[38, 62], 69, 76, 74, [57, 69, 77], 76, 72, [50, 69, 74, 78]], 0.192, 0.67, "tine", 1.53)
    chord("loss", [[50, 57], 53, 52, [38, 50]], 0.253, 0.55, "wire", 1.4)
    chord("held", [72, 66], 0.118, 0.49, "wire", 0.48)
    chord("volunteer", [67, 71, 74, 79], 0.14, 0.46)
    chord("festival", [65, 69, 74, 77, 72], 0.102, 0.47, "wire")
    out = buf(0.36)
    burst(out, 0.26, 0.04)
    save("weak", out, 0.31)
    out = buf(0.93)
    burst(out, 0.46, 0.018)
    t = clock(0.69)
    put(out, 0.045, glide(662, 149, t) * env(t, 0.012, 0.31) * (0.7 + 0.3 * wave(17, t)), 0.61)
    put(out, 0.485, tin(), 0.31)
    save("lost", out, 0.53)
    out = buf(0.94)
    t = clock(0.69)
    put(out, 0.03, glide(1100, 325, t) * env(t, 0.016, 0.47) * 0.43)
    burst(out, 0.16)
    put(out, 0.38, note(48, 0.52, "bass"))
    put(out, 0.36, tin(), 0.56)
    save("down", out, 0.62)
    out = buf(1.26)
    t = clock(1.1)
    put(out, 0, air(t, 229, 720) * env(t, 0.27, 0.71) * 0.54)
    put(out, 0.12, glide(379, 985, t) * env(t, 0.46, 0.56))
    burst(out, 0.57, 0.61)
    save("squall", out, 0.49)
    out = buf(1.63)
    t = clock(1.46)
    put(out, 0, air(t, 248, 1457) * env(t, 0.34, 1.1) * 0.33)
    put(out, 0.1, note(55, 1.38, "horn"))
    save("tide", out, 0.52)
    out = buf(0.82)
    for i in range(3):
        t = clock(0.203)
        put(out, 0.236 * i, glide(412 - i * 33, 820, t) * env(t, 0.021, 0.066) * (0.62 + 0.38 * wave(74, t)))
    put(out, 0.081, static(0.69, 0.085, 258, 1180))
    save("cutter", space(out, 0.18, 0.089), 0.55)
    out = buf(0.96)
    for i in range(12):
        t = clock(0.065)
        y = wave([610, 331, 910, 471, 1080][i % 5], t, 0.42 * wave(150, t))
        put(out, i * 0.065, y * env(t, 0.003, 0.019), 0.58 if i % 2 else 0.9, 0.31 * (-1) ** i)
    burst(out, 0.86)
    save("ghost", out, 0.48)
    out = buf(0.66)
    burst(out, 0.22)
    t = clock(0.47)
    put(out, 0.11, glide(448, 1350, t) * env(t, 0.015, 0.27), 0.67)
    save("filter", out, 0.52)
    out = buf(1.07)
    put(out, 0, tin())
    t = clock(0.73)
    put(out, 0.017, (wave(100, t) + 0.61 * wave(200, t) + 0.4 * wave(400, t)) * env(t, 0.023, 0.33), 0.56)
    put(out, 0.48, tin(), 0.52)
    save("fault", out, 0.59)
    out = buf(1.4)
    for j in (0, 1):
        t = clock(0.62)
        put(
            out,
            j * 0.53 + 0.02,
            (glide(360 - 62 * j, 181 - 35 * j, t) + 0.41 * glide(759, 373, t)) * env(t, 0.04, 0.25),
        )
    burst(out, 0.42, 0.95)
    save("push", out, 0.63)
    out = buf(1.16)
    # A formant-filtered, wordless antagonist ident.
    for j, (form1, form2) in enumerate([(505, 1500), (721, 1252), (325, 910)]):
        t = clock(0.31)
        voice = signal.sawtooth(TAU * (97 - j * 10) * t + 0.5 * wave(4, t), 0.74) * (
            0.83 + 0.17 * wave(29, t)
        )
        y = sum(signal.lfilter(*signal.iirpeak(f, 6, fs=SR), voice) for f in [form1, form2, 2400])
        put(out, j * 0.311 + 0.06, y * env(t, 0.029, 0.082), 5)
    burst(out, 0.14)
    burst(out, 0.23, 0.92)
    save("radio", out, 0.52)


if __name__ == "__main__":
    fx()
    coastwatch()
    darkness()
    for i, (theme, amb) in enumerate(
        zip(["tees", "pennines", "cymru", "highlands"], ["estuary", "moor", "tide", "glen"])
    ):
        print(theme, flush=True)
        piece(i, theme)
        bed(i, amb)
    (OUT / "bank.json").write_text(json.dumps(manifest, indent=2) + "\n")

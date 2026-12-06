#!/usr/bin/env python3
"""Original procedural sound effects. No third-party samples."""

import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx"
RATE = 22050


def write(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        frames = bytearray()
        for sample in samples:
            value = max(-1.0, min(1.0, sample))
            frames += struct.pack("<h", int(value * 32767))
        handle.writeframes(frames)


def env(i, n, attack=0.01, release=0.08):
    t = i / RATE
    dur = n / RATE
    a = min(1.0, t / attack) if attack else 1.0
    r = min(1.0, (dur - t) / release) if release else 1.0
    return max(0.0, min(a, r))


def tone(freq, dur, volume=0.4, decay=8.0):
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        out.append(math.sin(2 * math.pi * freq * t) * math.exp(-decay * t) * volume * env(i, n))
    return out


def noise(dur, volume=0.3, decay=10.0):
    rng = random.Random(7)
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        out.append((rng.random() * 2 - 1) * math.exp(-decay * t) * volume * env(i, n, 0.005, 0.05))
    return out


def mix(a, b):
    n = max(len(a), len(b))
    out = [0.0] * n
    for i, sample in enumerate(a):
        out[i] += sample
    for i, sample in enumerate(b):
        out[i] += sample
    return out


write("swing", noise(0.09, 0.25, 18))
write("hit", mix(tone(180, 0.12, 0.45, 14), tone(90, 0.14, 0.25, 10)))
write("deflect", mix(tone(880, 0.12, 0.35, 8), tone(1320, 0.1, 0.2, 12)))
write("block", tone(140, 0.1, 0.4, 16))
write("bow", mix(noise(0.06, 0.2, 22), tone(420, 0.08, 0.2, 18)))
write("dodge", noise(0.12, 0.22, 12))
write("hurt", tone(110, 0.16, 0.4, 8))
write("ui", tone(620, 0.07, 0.25, 10))
print("wrote", OUT)

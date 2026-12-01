"""Deterministic, original warning sounds for T-063 (standard library only).

Runtime WAVs are small mono PCM exports beside the enemy presentation resources.
These are anticipation cues, separate from the human-recorded impact sounds.
"""

from pathlib import Path
import math
import random
import struct
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[3] / "game/data/enemies/audio"
VOICES = {
    "strike": (0.16, 420.0, 180.0, 0.55),
    "sweep": (0.25, 210.0, 90.0, 0.8),
    "lunge": (0.23, 280.0, 130.0, 0.65),
    "projectile": (0.20, 1150.0, 650.0, 0.15),
    "area": (0.34, 130.0, 65.0, 0.35),
    "chakra": (0.40, 230.0, 620.0, 0.12),
}


def build(name, duration, start, end, noise_mix):
    rng = random.Random(name)
    samples = []
    phase = 0.0
    filtered_noise = 0.0
    for index in range(round(duration * RATE)):
        t = index / RATE
        p = t / duration
        hz = start + (end - start) * p
        phase += math.tau * hz / RATE
        filtered_noise = 0.6 * filtered_noise + 0.4 * rng.uniform(-1.0, 1.0)
        tone = math.sin(phase) + 0.28 * math.sin(2.1 * phase)
        envelope = math.sin(math.pi * p) ** (0.7 if name == "chakra" else 1.6)
        if name == "chakra":
            tone += 0.35 * math.sin(phase * 1.5)
            envelope *= 0.65 + 0.35 * math.sin(math.tau * 9 * t) ** 2
        samples.append(envelope * ((1 - noise_mix) * tone + noise_mix * filtered_noise * 3))
    peak = max(abs(s) for s in samples)
    data = b"".join(struct.pack("<h", round(s / peak * 24000)) for s in samples)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes(data)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, settings in VOICES.items():
        build(name, *settings)
        print(OUT / f"{name}.wav")

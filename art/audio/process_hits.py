"""Export single-hit runtime WAVs. Requires numpy, scipy, imageio-ffmpeg.

Run from any directory: python art/audio/process_hits.py
Original phone recordings in sounds/ are read-only source material.
"""
from pathlib import Path
import json
import subprocess

import imageio_ffmpeg
import numpy as np
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parents[2]
RATE = 48000
# Deliberate windows around each impact, excluding handling noise and adjacent hits.
CLIPS = {
    "hit_1": ("hits/hit1.m4a", 1.10, 1.40),
    "hit_2": ("hits/hit2.m4a", 0.87, 1.13),
    "hit_3": ("hits/hit3.m4a", 0.71, 0.98),
    "kick_1a": ("kicks/kick1.m4a", 1.08, 1.38),
    "kick_1b": ("kicks/kick1.m4a", 2.42, 2.75),
    "kick_2a": ("kicks/kick2.m4a", 0.97, 1.30),
    "kick_2b": ("kicks/kick2.m4a", 2.84, 3.14),
    "kick_2c": ("kicks/kick2.m4a", 3.64, 3.98),
}
FILTERS = (
    "highpass=f=40,afftdn=nr=10:nf=-48:tn=1,"
    "bass=g=3:f=160:w=0.7,treble=g=-5:f=2500,lowpass=f=3500:p=2"
)


def main():
    destination = ROOT / "game/audio/hits"
    destination.mkdir(parents=True, exist_ok=True)
    decoded = {}
    report = {}
    for name, (source, start, end) in CLIPS.items():
        if source not in decoded:
            # Process the entire recording so the denoiser can learn its noise floor.
            result = subprocess.run(
                [imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-i",
                 str(ROOT / "sounds" / source), "-af", FILTERS,
                 "-ar", str(RATE), "-ac", "1", "-f", "f32le", "-"],
                capture_output=True, check=True,
            )
            decoded[source] = np.frombuffer(result.stdout, dtype="<f4")
        clip = decoded[source][round(start * RATE):round(end * RATE)].copy()
        # Find the transient; preserve a 3 ms lead and the full short decay.
        activity = np.flatnonzero(abs(clip) > max(abs(clip)) * 0.015)
        clip = clip[max(0, int(activity[0]) - round(0.003 * RATE)):]
        # Gentle tail expansion removes residual room noise without gating the impact.
        envelope = np.sqrt(np.convolve(clip * clip, np.ones(240) / 240, mode="same"))
        threshold = max(envelope) * 0.012
        clip *= np.minimum(1, envelope / max(threshold, 1e-9))
        fade_in, fade_out = round(0.001 * RATE), round(0.025 * RATE)
        clip[:fade_in] *= np.linspace(0, 1, fade_in)
        clip[-fade_out:] *= np.linspace(1, 0, fade_out)
        clip *= 10 ** (-2 / 20) / max(abs(clip))
        assert np.isfinite(clip).all() and max(abs(clip)) < 1
        wavfile.write(destination / f"{name}.wav", RATE, np.rint(clip * 32767).astype("<i2"))
        report[name] = {"source": source, "window_seconds": [start, end],
                        "duration_seconds": round(len(clip) / RATE, 4), "peak_dbfs": -2}
    (ROOT / "art/audio/exports.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()

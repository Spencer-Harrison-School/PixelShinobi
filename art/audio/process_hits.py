"""Export single-hit runtime WAVs. Requires numpy, scipy, imageio-ffmpeg.

Run from any directory: python art/audio/process_hits.py [--sounds DIR]
Original phone recordings in sounds/ are read-only source material.
"""
from pathlib import Path
import argparse
import json
import subprocess

import imageio_ffmpeg
import numpy as np
from scipy.io import wavfile
from scipy.signal import lfilter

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

# Body and punch (T-064 audio pass). Everything works on the recording itself: no oscillator,
# click or second sample. A low-mid bell fills the thin 150-400 Hz "meat", a low shelf adds
# thump where a recording lacks it, and tanh saturation raises density so each hit reads as a
# solid, satisfying impact. Heavies (charged moves) land louder than lights.
BODY_BELL = (220.0, 5.0, 1.0)            # Hz, dB, Q
LOW_SHELF_HZ = 110.0
LOW_SHELF_DB = {"hit_2": 7.0}            # the thin piercing-palm recording
HEAVY = {"kick_2a", "kick_2c"}           # Wind Step charged kick, Gentle Palm charged palm
TARGET_RMS_DBFS = {"light": -13.5, "heavy": -11.5}
PEAK_DBFS = -1.0
MAX_DRIVE = 6.0


def _peaking(f0, gain_db, q):
    a = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / RATE
    alpha = np.sin(w) / (2 * q)
    b = [1 + alpha * a, -2 * np.cos(w), 1 - alpha * a]
    den = [1 + alpha / a, -2 * np.cos(w), 1 - alpha / a]
    return np.array(b) / den[0], np.array(den) / den[0]


def _low_shelf(f0, gain_db, slope=1.0):
    a = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / RATE
    alpha = np.sin(w) / 2 * np.sqrt((a + 1 / a) * (1 / slope - 1) + 2)
    cos_w, sq = np.cos(w), 2 * np.sqrt(a) * alpha
    b = [a * ((a + 1) - (a - 1) * cos_w + sq), 2 * a * ((a - 1) - (a + 1) * cos_w),
         a * ((a + 1) - (a - 1) * cos_w - sq)]
    den = [(a + 1) + (a - 1) * cos_w + sq, -2 * ((a - 1) + (a + 1) * cos_w),
           (a + 1) + (a - 1) * cos_w - sq]
    return np.array(b) / den[0], np.array(den) / den[0]


def _rms_dbfs(x):
    return 20 * np.log10(max(np.sqrt(np.mean(x * x)), 1e-12))


def _saturate(x, drive):
    return np.tanh(drive * x) / np.tanh(drive)


def add_body_and_punch(name, clip):
    clip = lfilter(*_peaking(*BODY_BELL), clip)
    if name in LOW_SHELF_DB:
        clip = lfilter(*_low_shelf(LOW_SHELF_HZ, LOW_SHELF_DB[name]), clip)
    clip = clip / max(abs(clip))
    target = TARGET_RMS_DBFS["heavy" if name in HEAVY else "light"]
    # Find the gentlest drive that reaches the loudness target at the final peak level.
    low, high = 1.0, MAX_DRIVE
    peak_gain = 10 ** (PEAK_DBFS / 20)
    if _rms_dbfs(_saturate(clip, high) * peak_gain) < target:
        low = high
    for _ in range(40):
        mid = (low + high) / 2
        if _rms_dbfs(_saturate(clip, mid) * peak_gain) < target:
            low = mid
        else:
            high = mid
    drive = high
    return _saturate(clip, drive), drive


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sounds", type=Path, default=ROOT / "sounds",
                        help="folder holding the original hits/ and kicks/ recordings")
    sounds = parser.parse_args().sounds
    destination = ROOT / "game/audio/hits"
    destination.mkdir(parents=True, exist_ok=True)
    decoded = {}
    report = {}
    for name, (source, start, end) in CLIPS.items():
        if source not in decoded:
            # Process the entire recording so the denoiser can learn its noise floor.
            result = subprocess.run(
                [imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-i",
                 str(sounds / source), "-af", FILTERS,
                 "-ar", str(RATE), "-ac", "1", "-f", "f32le", "-"],
                capture_output=True, check=True,
            )
            decoded[source] = np.frombuffer(result.stdout, dtype="<f4").astype(np.float64)
        clip = decoded[source][round(start * RATE):round(end * RATE)].copy()
        # Find the transient; preserve a 3 ms lead and the full short decay.
        activity = np.flatnonzero(abs(clip) > max(abs(clip)) * 0.015)
        clip = clip[max(0, int(activity[0]) - round(0.003 * RATE)):]
        # Gentle tail expansion removes residual room noise without gating the impact.
        envelope = np.sqrt(np.convolve(clip * clip, np.ones(240) / 240, mode="same"))
        threshold = max(envelope) * 0.012
        clip *= np.minimum(1, envelope / max(threshold, 1e-9))
        clip, drive = add_body_and_punch(name, clip)
        fade_in, fade_out = round(0.001 * RATE), round(0.025 * RATE)
        clip[:fade_in] *= np.linspace(0, 1, fade_in)
        clip[-fade_out:] *= np.linspace(1, 0, fade_out)
        clip *= 10 ** (PEAK_DBFS / 20) / max(abs(clip))
        assert np.isfinite(clip).all() and max(abs(clip)) < 1
        wavfile.write(destination / f"{name}.wav", RATE, np.rint(clip * 32767).astype("<i2"))
        report[name] = {"source": source, "window_seconds": [start, end],
                        "duration_seconds": round(len(clip) / RATE, 4), "peak_dbfs": PEAK_DBFS,
                        "rms_dbfs": round(_rms_dbfs(clip), 1), "drive": round(drive, 2)}
    (ROOT / "art/audio/exports.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()

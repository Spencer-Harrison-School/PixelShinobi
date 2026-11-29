"""Reusable Python Code-as-DAW engine for Pixel Mages adaptive music stems.

Supports real multi-sampled WAV/M4A/FLAC kits (velocity layers, round-robins,
onset trimming, fractional-semitone root tuning, slices, non-pitched drums,
and real studio impulse-response convolution reverb) plus acoustic-inspired
procedural fallbacks when source sample files are absent.

Dependencies: numpy, scipy, imageio-ffmpeg.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
import math
import subprocess
from typing import Callable, Optional

import imageio_ffmpeg
import numpy as np
from scipy import signal
from scipy.io import wavfile

SAMPLE_RATE = 48000

_NOTE_OFFSETS = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4,
    "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9,
    "A#": 10, "Bb": 10, "B": 11,
}


def note_to_midi(note: str | int | float) -> float:
    """Convert a note name like 'D3'/'F#4' or numeric MIDI float (for cent tuning) to float MIDI."""
    if isinstance(note, (int, float)):
        return float(note)
    text = note.strip()
    if len(text) >= 2 and text[1] in ("#", "b"):
        pitch, octave = text[:2], int(text[2:])
    else:
        pitch, octave = text[:1], int(text[1:])
    return float((octave + 1) * 12 + _NOTE_OFFSETS[pitch])


def midi_to_hz(midi: int | float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def decode_audio(path: Path, start_sec: float = 0.0, end_sec: Optional[float] = None) -> np.ndarray:
    """Decode any ffmpeg-supported audio file to float32 stereo [N, 2] at SAMPLE_RATE."""
    cmd = [
        imageio_ffmpeg.get_ffmpeg_exe(),
        "-v", "error",
        "-i", str(path),
        "-ar", str(SAMPLE_RATE),
        "-ac", "2",
        "-f", "f32le",
        "-",
    ]
    result = subprocess.run(cmd, capture_output=True, check=True)
    raw = np.frombuffer(result.stdout, dtype="<f4").reshape(-1, 2).copy()
    start_idx = max(0, round(start_sec * SAMPLE_RATE))
    end_idx = len(raw) if end_sec is None else min(len(raw), round(end_sec * SAMPLE_RATE))
    return raw[start_idx:end_idx]


def trim_sample_onset(audio: np.ndarray, threshold_ratio: float = 0.015, pre_roll_ms: float = 2.0) -> np.ndarray:
    """Trim leading silence before the transient while keeping a short pre-roll."""
    if len(audio) == 0:
        return audio
    mono_abs = np.max(np.abs(audio), axis=1)
    peak = float(np.max(mono_abs))
    if peak < 1e-6:
        return audio
    active = np.flatnonzero(mono_abs > peak * threshold_ratio)
    if len(active) == 0:
        return audio
    start = max(0, int(active[0]) - round(pre_roll_ms * 0.001 * SAMPLE_RATE))
    trimmed = audio[start:].copy()
    fin = min(72, len(trimmed))
    fout = min(720, len(trimmed))
    trimmed[:fin] *= np.linspace(0.0, 1.0, fin, dtype=np.float32)[:, None]
    trimmed[-fout:] *= np.linspace(1.0, 0.0, fout, dtype=np.float32)[:, None]
    return trimmed


def measure_peak_lead_ms(audio: np.ndarray, target_peak_ms: float = 6.0) -> float:
    """Return how many ms earlier a sample (e.g. a flam) should start so its main peak hits on the beat."""
    if len(audio) == 0:
        return 0.0
    mono_abs = np.max(np.abs(audio), axis=1)
    peak_ms = float(np.argmax(mono_abs)) / SAMPLE_RATE * 1000.0
    return max(0.0, min(85.0, peak_ms - target_peak_ms))


def pitch_shift_resample(audio: np.ndarray, semitones: float) -> np.ndarray:
    """High-quality pitch shift via fractional resampling (clean within +/- 5 semitones)."""
    if abs(semitones) < 1e-4 or len(audio) == 0:
        return audio.copy()
    ratio = 2.0 ** (semitones / 12.0)
    new_len = max(1, round(len(audio) / ratio))
    x_old = np.linspace(0.0, 1.0, len(audio), endpoint=False)
    x_new = np.linspace(0.0, 1.0, new_len, endpoint=False)
    out = np.empty((new_len, audio.shape[1]), dtype=np.float32)
    for ch in range(audio.shape[1]):
        out[:, ch] = np.interp(x_new, x_old, audio[:, ch]).astype(np.float32)
    return out


def apply_biquad(audio: np.ndarray, b: np.ndarray, a: np.ndarray) -> np.ndarray:
    if len(audio) == 0:
        return audio
    return signal.lfilter(b, a, audio, axis=0).astype(np.float32)


def peaking_eq_coeffs(freq_hz: float, q: float, gain_db: float, sr: int = SAMPLE_RATE):
    a_lin = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * math.pi * freq_hz / sr
    alpha = math.sin(w0) / (2.0 * q)
    cos_w0 = math.cos(w0)
    b0 = 1.0 + alpha * a_lin
    b1 = -2.0 * cos_w0
    b2 = 1.0 - alpha * a_lin
    a0 = 1.0 + alpha / a_lin
    a1 = -2.0 * cos_w0
    a2 = 1.0 - alpha / a_lin
    return np.array([b0 / a0, b1 / a0, b2 / a0]), np.array([1.0, a1 / a0, a2 / a0])


def shape_tone(
    audio: np.ndarray,
    low_boost_hz: float = 0.0,
    low_boost_db: float = 0.0,
    notch_hz: float = 0.0,
    notch_db: float = 0.0,
    lowpass_hz: float = 0.0,
) -> np.ndarray:
    """Apply clean musical tone-shaping (warm bass boost, harshness notch, smooth low-pass)."""
    out = audio
    if low_boost_hz > 0.0 and abs(low_boost_db) > 1e-3:
        b, a = peaking_eq_coeffs(low_boost_hz, 0.75, low_boost_db)
        out = apply_biquad(out, b, a)
    if notch_hz > 0.0 and abs(notch_db) > 1e-3:
        b, a = peaking_eq_coeffs(notch_hz, 1.2, notch_db)
        out = apply_biquad(out, b, a)
    if lowpass_hz > 0.0 and lowpass_hz < SAMPLE_RATE * 0.48:
        b_lp, a_lp = signal.butter(2, lowpass_hz / (SAMPLE_RATE * 0.5), btype="low")
        out = apply_biquad(out, b_lp, a_lp)
    return out


def stereo_pan(mono: np.ndarray, pan: float) -> np.ndarray:
    """Equal-power pan (-1.0 left .. +1.0 right) from mono [N] -> stereo [N, 2]."""
    angle = (np.clip(pan, -1.0, 1.0) + 1.0) * (math.pi * 0.25)
    left = mono * math.cos(angle)
    right = mono * math.sin(angle)
    return np.stack([left, right], axis=1).astype(np.float32)


def load_impulse_response(path: Path, max_seconds: float = 1.8) -> Optional[np.ndarray]:
    """Load and energy-normalize a stereo convolution reverb impulse response."""
    if not path.exists():
        return None
    ir = decode_audio(path, 0.0, max_seconds)
    if len(ir) == 0:
        return None
    # Remove sub-60 Hz rumble from room IR so taiko lows stay tight
    b_hp, a_hp = signal.butter(2, 65.0 / (SAMPLE_RATE * 0.5), btype="high")
    ir = apply_biquad(ir, b_hp, a_hp)
    energy = float(np.sqrt(np.sum(ir * ir)))
    if energy > 1e-6:
        ir = (ir / energy).astype(np.float32)
    return ir


def high_shelf_coeffs(freq_hz: float, slope: float, gain_db: float, sr: int = SAMPLE_RATE):
    """Standard RBJ Audio EQ Cookbook high-shelf biquad for smooth treble shaping."""
    a_lin = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * math.pi * freq_hz / sr
    cos_w0 = math.cos(w0)
    sin_w0 = math.sin(w0)
    alpha = sin_w0 * 0.5 * math.sqrt((a_lin + 1.0 / a_lin) * (1.0 / slope - 1.0) + 2.0)
    two_sqrt_a_alpha = 2.0 * math.sqrt(a_lin) * alpha
    b0 = a_lin * ((a_lin + 1.0) + (a_lin - 1.0) * cos_w0 + two_sqrt_a_alpha)
    b1 = -2.0 * a_lin * ((a_lin - 1.0) + (a_lin + 1.0) * cos_w0)
    b2 = a_lin * ((a_lin + 1.0) + (a_lin - 1.0) * cos_w0 - two_sqrt_a_alpha)
    a0 = (a_lin + 1.0) - (a_lin - 1.0) * cos_w0 + two_sqrt_a_alpha
    a1 = 2.0 * ((a_lin - 1.0) - (a_lin + 1.0) * cos_w0)
    a2 = (a_lin + 1.0) - (a_lin - 1.0) * cos_w0 - two_sqrt_a_alpha
    return np.array([b0 / a0, b1 / a0, b2 / a0]), np.array([1.0, a1 / a0, a2 / a0])


def abbey_road_convolution_reverb(
    audio: np.ndarray,
    ir: np.ndarray,
    wet: float = 0.16,
    pre_delay_ms: float = 18.0,
) -> np.ndarray:
    """Convolution reverb using the Abbey Road trick: pre-delay + 180 Hz..3.6 kHz wet band-pass.

    Keeps taiko bass tight (no muddy low reverb) and eliminates shrill high-frequency reverb tails,
    while pre-delay lets dry transients snap cleanly before the studio room blooms.
    """
    if wet <= 0.0 or len(audio) == 0 or ir is None or len(ir) == 0:
        return audio
    out_len = len(audio)
    # Band-pass the send signal so neither sub-bass nor shrill highs excite the room
    b_bp, a_bp = signal.butter(2, [180.0 / (SAMPLE_RATE * 0.5), 3600.0 / (SAMPLE_RATE * 0.5)], btype="band")
    send = apply_biquad(audio, b_bp, a_bp)
    wet_sig = np.zeros_like(audio)
    pd = round(pre_delay_ms * 0.001 * SAMPLE_RATE)
    for ch in range(2):
        conv = signal.fftconvolve(send[:, ch], ir[:, ch], mode="full")[:out_len]
        if pd < out_len:
            wet_sig[pd:, ch] = conv[:out_len - pd].astype(np.float32)
    return ((1.0 - wet * 0.22) * audio + wet * wet_sig).astype(np.float32)


def mono_low_end_ms(audio: np.ndarray, crossover_hz: float = 130.0) -> np.ndarray:
    """Mid-Side stereo discipline: keep sub/bass below crossover_hz strictly mono for punchy taiko."""
    if len(audio) == 0:
        return audio
    mid = 0.5 * (audio[:, 0] + audio[:, 1])
    side = 0.5 * (audio[:, 0] - audio[:, 1])
    b_hp, a_hp = signal.butter(2, crossover_hz / (SAMPLE_RATE * 0.5), btype="high")
    side_clean = signal.lfilter(b_hp, a_hp, side).astype(np.float32)
    return np.stack([mid + side_clean, mid - side_clean], axis=1).astype(np.float32)


def dynamic_deharsh(
    audio: np.ndarray,
    lo_hz: float = 2400.0,
    hi_hz: float = 7200.0,
    threshold_db: float = -24.0,
    max_cut_db: float = 6.0,
) -> np.ndarray:
    """Dynamic high-mid de-harsher (de-esser): tames shrill 2.4–7.2 kHz spikes without dulling the mix."""
    if len(audio) == 0:
        return audio
    b_bp, a_bp = signal.butter(2, [lo_hz / (SAMPLE_RATE * 0.5), hi_hz / (SAMPLE_RATE * 0.5)], btype="band")
    harsh_band = apply_biquad(audio, b_bp, a_bp)
    # Fast RMS envelope (~12 ms window) on the harsh band
    win = max(1, round(0.012 * SAMPLE_RATE))
    mono_sq = np.mean(harsh_band * harsh_band, axis=1)
    env = np.sqrt(np.convolve(mono_sq, np.ones(win, dtype=np.float32) / win, mode="same") + 1e-12)
    env_db = 20.0 * np.log10(env)
    over_db = np.maximum(0.0, env_db - threshold_db)
    # Smoothly attenuate up to max_cut_db when shrill spikes exceed threshold
    reduction_db = np.minimum(max_cut_db, over_db * 0.55)
    gain = (10.0 ** (-reduction_db / 20.0)).astype(np.float32)[:, None]
    # Subtract only the excess energy from the harsh band
    return (audio - harsh_band * (1.0 - gain)).astype(np.float32)


def bus_glue_compress(
    audio: np.ndarray,
    threshold_db: float = -16.0,
    ratio: float = 2.4,
    attack_ms: float = 24.0,
    release_ms: float = 140.0,
    makeup_db: float = 1.2,
) -> np.ndarray:
    """Slow-attack optical/VCA bus glue compressor: preserves drum punch while gluing ensemble sustain."""
    if len(audio) == 0:
        return audio
    # Downsample envelope detector by 16x (~3 kHz) for fast vectorized smoothing
    step = 16
    mono = np.max(np.abs(audio), axis=1)
    # Peak-hold per 16-sample block
    pad = (-len(mono)) % step
    if pad:
        mono_p = np.pad(mono, (0, pad))
    else:
        mono_p = mono
    blocks = np.max(mono_p.reshape(-1, step), axis=1).astype(np.float64)
    block_rate = SAMPLE_RATE / step
    a_atk = math.exp(-1.0 / max(1.0, attack_ms * 0.001 * block_rate))
    a_rel = math.exp(-1.0 / max(1.0, release_ms * 0.001 * block_rate))
    env = np.empty_like(blocks)
    cur = 0.0
    for i, x in enumerate(blocks):
        coeff = a_atk if x > cur else a_rel
        cur = coeff * cur + (1.0 - coeff) * x
        env[i] = cur
    env_db = 20.0 * np.log10(np.maximum(env, 1e-6))
    over_db = np.maximum(0.0, env_db - threshold_db)
    gr_db = -over_db * (1.0 - 1.0 / max(ratio, 1.0)) + makeup_db
    gr_lin = (10.0 ** (gr_db / 20.0)).astype(np.float32)
    # Upsample smooth gain curve back to sample rate
    x_blk = np.linspace(0.0, 1.0, len(gr_lin), endpoint=False)
    x_full = np.linspace(0.0, 1.0, len(audio), endpoint=False)
    gain_full = np.interp(x_full, x_blk, gr_lin).astype(np.float32)[:, None]
    return (audio * gain_full).astype(np.float32)


def analog_body_warmth(audio: np.ndarray, drive: float = 1.6, blend: float = 0.14) -> np.ndarray:
    """Subtle low-mid harmonic warmth (<550 Hz) to thicken taiko skin and wooden resonance."""
    if len(audio) == 0 or blend <= 0.0:
        return audio
    b_lp, a_lp = signal.butter(2, 550.0 / (SAMPLE_RATE * 0.5), btype="low")
    lows = apply_biquad(audio, b_lp, a_lp)
    warm = np.tanh(lows * drive) / drive
    return (audio + blend * (warm - lows)).astype(np.float32)


def master_polish(audio: np.ndarray, ceiling_db: float = -1.5) -> np.ndarray:
    """Industry-standard stem mastering chain: M/S mono bass, dynamic de-harsh, warm shelf, glue, warmth, limiter."""
    out = mono_low_end_ms(audio, crossover_hz=130.0)
    out = dynamic_deharsh(out, lo_hz=2400.0, hi_hz=7200.0, threshold_db=-24.0, max_cut_db=6.0)
    # Gentle warm treble shelf (-2.8 dB above 4.8 kHz) + smooth silk rolloff at 12.5 kHz
    b_sh, a_sh = high_shelf_coeffs(4800.0, 0.7, -2.8)
    out = apply_biquad(out, b_sh, a_sh)
    b_lp, a_lp = signal.butter(2, 12500.0 / (SAMPLE_RATE * 0.5), btype="low")
    out = apply_biquad(out, b_lp, a_lp)
    out = analog_body_warmth(out, drive=1.6, blend=0.14)
    out = bus_glue_compress(out, threshold_db=-16.0, ratio=2.4, attack_ms=24.0, release_ms=140.0, makeup_db=1.0)
    return soft_limit(out, ceiling_db=ceiling_db)


def convolution_reverb(audio: np.ndarray, ir: np.ndarray, wet: float = 0.16) -> np.ndarray:
    """Convolve stereo audio with a real room impulse response using Abbey Road band-pass + pre-delay."""
    return abbey_road_convolution_reverb(audio, ir, wet=wet, pre_delay_ms=18.0)


def theater_reverb(audio: np.ndarray, wet: float = 0.18, decay: float = 0.55) -> np.ndarray:
    """Fallback wooden stage room ambience when no IR WAV is present."""
    if wet <= 0.0 or len(audio) == 0:
        return audio
    n = len(audio)
    early = np.zeros_like(audio)
    taps = [
        (0.011, 0.26, 0.18),
        (0.019, 0.18, 0.24),
        (0.031, 0.16, 0.12),
        (0.047, 0.11, 0.15),
        (0.067, 0.08, 0.09),
    ]
    for delay_s, gl, gr in taps:
        d = round(delay_s * SAMPLE_RATE)
        if d < n:
            early[d:, 0] += audio[:n - d, 0] * gl
            early[d:, 1] += audio[:n - d, 1] * gr

    tail = np.zeros_like(audio)
    mono = 0.5 * (audio[:, 0] + audio[:, 1])
    for idx, d_ms in enumerate([29.7, 37.1, 41.3, 47.9]):
        d = round(d_ms * 0.001 * SAMPLE_RATE)
        g = decay * (0.88 ** idx)
        b = np.zeros(d + 1, dtype=np.float64)
        b[d] = 1.0
        a = np.zeros(d + 1, dtype=np.float64)
        a[0] = 1.0
        a[d] = -g
        c_out = signal.lfilter(b, a, mono).astype(np.float32)
        if idx % 2 == 0:
            tail[:, 0] += c_out * 0.28
            tail[:, 1] += c_out * 0.16
        else:
            tail[:, 0] += c_out * 0.16
            tail[:, 1] += c_out * 0.28

    b_lp, a_lp = signal.butter(2, 3400.0 / (SAMPLE_RATE * 0.5), btype="low")
    tail = apply_biquad(tail, b_lp, a_lp)
    return ((1.0 - wet * 0.35) * audio + wet * (early + tail * 0.55)).astype(np.float32)


def soft_limit(audio: np.ndarray, ceiling_db: float = -1.5) -> np.ndarray:
    """Gentle transparent soft-clipping limiter to prevent overs without harshness."""
    ceiling = 10.0 ** (ceiling_db / 20.0)
    return (ceiling * np.tanh(audio / max(ceiling, 1e-6))).astype(np.float32)


def wrap_loop(audio: np.ndarray, loop_samples: int) -> np.ndarray:
    """Wrap any reverb/release tail past loop_samples back onto the start for seamless looping."""
    out = audio[:loop_samples].copy()
    if len(audio) > loop_samples:
        tail = audio[loop_samples:]
        wrap_len = min(loop_samples, len(tail))
        out[:wrap_len] += tail[:wrap_len]
    edge = min(96, loop_samples // 16)
    ramp = np.linspace(0.0, 1.0, edge, dtype=np.float32)[:, None]
    out[:edge] = out[:edge] * ramp + out[-edge:] * (1.0 - ramp) * 0.15
    return out


# ---------------------------------------------------------------------------
# Acoustic-inspired placeholder synths (used when source WAVs are absent)
# ---------------------------------------------------------------------------

def synth_odaiko(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    n = max(int(SAMPLE_RATE * max(duration, 0.95)), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    f_base = midi_to_hz(midi) * (1.0 + rng.uniform(-0.008, 0.008))
    freq = f_base * (1.0 + 1.65 * np.exp(-t * 36.0) + 0.25 * np.exp(-t * 9.0))
    phase = 2.0 * math.pi * np.cumsum(freq) / SAMPLE_RATE
    body = (
        0.78 * np.sin(phase) * np.exp(-t * (2.6 + (1.0 - velocity) * 1.4))
        + 0.30 * np.sin(phase * 1.59) * np.exp(-t * 6.5)
        + 0.14 * np.sin(phase * 2.14) * np.exp(-t * 12.0)
    )
    noise = rng.standard_normal(n)
    b_bp, a_bp = signal.butter(2, [180.0 / (SAMPLE_RATE * 0.5), 1400.0 / (SAMPLE_RATE * 0.5)], btype="band")
    slap = signal.lfilter(b_bp, a_bp, noise) * np.exp(-t * 55.0) * (0.45 + 0.55 * velocity)
    hit = np.tanh((body + slap * 0.75) * (1.2 + 0.8 * velocity)) * velocity
    attack = min(96, n)
    hit[:attack] *= np.linspace(0.0, 1.0, attack)
    return stereo_pan(hit.astype(np.float32), rng.uniform(-0.08, 0.08))


def synth_fuchi(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    n = max(int(SAMPLE_RATE * max(duration, 0.14)), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    pitch_scale = 2.0 ** ((midi - 60.0) / 12.0) * rng.uniform(0.97, 1.03)
    wood = (
        0.55 * np.sin(2.0 * math.pi * 1180.0 * pitch_scale * t) * np.exp(-t * 68.0)
        + 0.42 * np.sin(2.0 * math.pi * 2340.0 * pitch_scale * t) * np.exp(-t * 95.0)
        + 0.25 * np.sin(2.0 * math.pi * 3820.0 * pitch_scale * t) * np.exp(-t * 140.0)
    )
    click = rng.standard_normal(n)
    b_hp, a_hp = signal.butter(2, [900.0 / (SAMPLE_RATE * 0.5), 5500.0 / (SAMPLE_RATE * 0.5)], btype="band")
    click = signal.lfilter(b_hp, a_hp, click) * np.exp(-t * 180.0) * 0.65
    out = (wood + click) * (0.65 * velocity)
    return stereo_pan(out.astype(np.float32), rng.uniform(-0.22, 0.22))


def synth_shime(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    n = max(int(SAMPLE_RATE * max(duration, 0.30)), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    f0 = midi_to_hz(midi) * rng.uniform(0.985, 1.015)
    freq = f0 * (1.0 + 0.9 * np.exp(-t * 75.0))
    phase = 2.0 * math.pi * np.cumsum(freq) / SAMPLE_RATE
    tone = (
        0.72 * np.sin(phase) * np.exp(-t * 15.0)
        + 0.34 * np.sin(phase * 1.58) * np.exp(-t * 24.0)
        + 0.16 * np.sin(phase * 2.31) * np.exp(-t * 40.0)
    )
    snap = rng.standard_normal(n)
    b_bp, a_bp = signal.butter(2, [500.0 / (SAMPLE_RATE * 0.5), 3800.0 / (SAMPLE_RATE * 0.5)], btype="band")
    snap = signal.lfilter(b_bp, a_bp, snap) * np.exp(-t * 95.0) * (0.5 + 0.5 * velocity)
    out = np.tanh((tone + snap * 0.6) * 1.35) * velocity * 0.82
    attack = min(48, n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    return stereo_pan(out.astype(np.float32), rng.uniform(-0.18, 0.18))


def synth_shamisen(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    total_sec = max(duration + 0.38, 0.45)
    n = int(SAMPLE_RATE * total_sec)
    freq = midi_to_hz(midi) * rng.uniform(0.997, 1.003)
    period = max(2, round(SAMPLE_RATE / freq))
    buf = rng.uniform(-1.0, 1.0, period).astype(np.float64)
    buf -= np.mean(buf)
    buf = 0.65 * buf + 0.35 * np.linspace(-1.0, 1.0, period)
    out = np.zeros(n, dtype=np.float64)
    damp = 0.9925 - 0.0025 * (1.0 - velocity)
    bright = 0.42 + 0.16 * velocity
    idx = 0
    prev = buf[-1]
    for i in range(n):
        cur = buf[idx]
        out[i] = cur
        nxt = damp * (bright * cur + (1.0 - bright) * prev)
        if velocity > 0.65 and i < int(SAMPLE_RATE * 0.18):
            nxt = nxt + 0.035 * math.tanh(nxt * 4.5) * (1.0 - i / (SAMPLE_RATE * 0.18))
        buf[idx] = nxt
        prev = cur
        idx += 1
        if idx >= period:
            idx = 0

    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    slap = rng.standard_normal(n)
    b_slap, a_slap = signal.butter(2, [350.0 / (SAMPLE_RATE * 0.5), 2600.0 / (SAMPLE_RATE * 0.5)], btype="band")
    slap = signal.lfilter(b_slap, a_slap, slap) * np.exp(-t * 110.0) * (0.28 + 0.32 * velocity)
    b_pk, a_pk = peaking_eq_coeffs(1250.0, 1.8, 3.5)
    body = signal.lfilter(b_pk, a_pk, out) + slap

    rel_start = min(n - 1, int(duration * SAMPLE_RATE))
    rel_len = max(1, n - rel_start)
    env = np.ones(n, dtype=np.float64)
    env[rel_start:] = np.exp(-np.linspace(0.0, 5.5, rel_len))
    env *= np.exp(-t * 2.2)
    res = np.tanh(body * env * (1.35 * velocity)) * 0.72
    return stereo_pan(res.astype(np.float32), rng.uniform(-0.14, 0.14))


def synth_shamisen_slap(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    n = max(int(SAMPLE_RATE * max(duration, 0.15)), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    noise = rng.standard_normal(n)
    b_bp, a_bp = signal.butter(2, [280.0 / (SAMPLE_RATE * 0.5), 2400.0 / (SAMPLE_RATE * 0.5)], btype="band")
    thud = signal.lfilter(b_bp, a_bp, noise) * np.exp(-t * 72.0)
    twang = np.sin(2.0 * math.pi * midi_to_hz(midi) * t) * np.exp(-t * 42.0) * 0.35
    out = np.tanh((thud * 1.1 + twang) * 1.4) * velocity * 0.7
    return stereo_pan(out.astype(np.float32), rng.uniform(-0.15, 0.15))


def synth_shakuhachi(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    n = max(int(SAMPLE_RATE * (duration + 0.35)), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE
    f0 = midi_to_hz(midi)
    bend = 1.0 - 0.032 * np.exp(-t * 6.5)
    vib = 1.0 + 0.008 * np.sin(2.0 * math.pi * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0.0, 1.0)
    phase = 2.0 * math.pi * np.cumsum(f0 * bend * vib) / SAMPLE_RATE
    flute = 0.72 * np.sin(phase) + 0.22 * np.sin(2.0 * phase) + 0.12 * np.sin(3.0 * phase)
    air = rng.standard_normal(n)
    lo = max(120.0, f0 * 0.75) / (SAMPLE_RATE * 0.5)
    hi = min(8500.0, f0 * 4.5) / (SAMPLE_RATE * 0.5)
    b_air, a_air = signal.butter(2, [lo, hi], btype="band")
    breath = signal.lfilter(b_air, a_air, air) * (0.32 + 0.45 * np.exp(-t * 7.0))
    atk = min(int(0.18 * SAMPLE_RATE), max(1, n // 4))
    rel = min(int(0.32 * SAMPLE_RATE), max(1, n // 3))
    env = np.ones(n, dtype=np.float64)
    env[:atk] = np.sin(np.linspace(0.0, math.pi * 0.5, atk)) ** 1.4
    env[-rel:] = np.cos(np.linspace(0.0, math.pi * 0.5, rel)) ** 1.6
    out = (flute * 0.72 + breath * 0.48) * env * velocity * 0.62
    return stereo_pan(out.astype(np.float32), rng.uniform(-0.10, 0.10))


def synth_rain_drum(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    """Physical-modeled acoustic steel-tongue rain drum (Zen lotus / Rav Vast handpan).

    Produces a warm, liquid, bell-woody resonant tone: soft rubber-mallet thump, singing
    fundamental with sympathetic shell beating, tuned octave halo, and gentle silk rolloff.
    """
    # Lower tongues ring longer than higher tongues, just like a real circular steel tongue drum
    pitch_norm = float(np.clip((midi - 48.0) / 28.0, 0.0, 1.0))
    ring_sec = max(duration + 1.8, 3.2 - 1.0 * pitch_norm)
    n = max(int(SAMPLE_RATE * ring_sec), 1)
    t = np.arange(n, dtype=np.float64) / SAMPLE_RATE

    f0 = midi_to_hz(midi) * (1.0 + rng.uniform(-0.0018, 0.0018))
    # Subtle tongue stabilization glide on mallet strike
    freq_env = f0 * (1.0 + 0.0035 * np.exp(-t * 28.0))
    phase = 2.0 * math.pi * np.cumsum(freq_env) / SAMPLE_RATE

    # Decay constants scaled by pitch and touch velocity
    d_fund = (0.85 + 0.65 * pitch_norm) * (1.05 - 0.15 * velocity)
    d_oct = d_fund * 2.15
    d_twelfth = d_fund * 3.8
    d_shell = 7.5 + 3.0 * pitch_norm

    # Sympathetic doublet (+0.55 Hz) creates natural acoustic steel shimmer
    beat_hz = 0.45 + 0.25 * rng.uniform(0.0, 1.0)
    fund = (
        0.78 * np.sin(phase)
        + 0.22 * np.sin(phase + 2.0 * math.pi * beat_hz * t + 0.4)
    ) * np.exp(-t * d_fund)

    # Tuned octave harmonic (hallmark of tongue drums & handpans)
    octave = (0.20 + 0.10 * velocity) * np.sin(2.0 * phase + 0.25) * np.exp(-t * d_oct)

    # Soft lotus twelfth + brief hollow shell overtone
    twelfth = (0.055 + 0.045 * velocity) * np.sin(2.996 * phase + 0.7) * np.exp(-t * d_twelfth)
    shell = 0.042 * np.sin(2.74 * phase + 1.1) * np.exp(-t * d_shell)

    # Soft rubber/felt mallet thump (tactile, warm, never clicky)
    mallet_noise = rng.standard_normal(n)
    b_m, a_m = signal.butter(2, [210.0 / (SAMPLE_RATE * 0.5), 760.0 / (SAMPLE_RATE * 0.5)], btype="band")
    mallet = signal.lfilter(b_m, a_m, mallet_noise) * np.exp(-t * 68.0) * (0.28 + 0.22 * velocity)
    thump = 0.14 * np.sin(2.0 * math.pi * min(195.0, f0 * 0.52) * t) * np.exp(-t * 48.0)

    raw = (fund + octave + twelfth + shell + mallet + thump) * velocity * 0.68

    # Smooth rubber-mallet attack bloom (11 ms) + gentle fade-out
    atk = min(int(0.011 * SAMPLE_RATE), max(1, n // 16))
    rel = min(int(0.35 * SAMPLE_RATE), max(1, n // 4))
    raw[:atk] *= np.sin(np.linspace(0.0, math.pi * 0.5, atk)) ** 1.3
    raw[-rel:] *= np.cos(np.linspace(0.0, math.pi * 0.5, rel)) ** 1.5

    # Warm silk tone shaping (3.1 kHz low-pass keeps the drum soothing & liquid)
    b_lp, a_lp = signal.butter(2, 3100.0 / (SAMPLE_RATE * 0.5), btype="low")
    raw = signal.lfilter(b_lp, a_lp, raw)

    # Spatialize tongues gently across the circular steel shell
    tongue_pan = -0.24 + 0.48 * pitch_norm + rng.uniform(-0.06, 0.06)
    return stereo_pan(raw.astype(np.float32), float(np.clip(tongue_pan, -0.45, 0.45)))


def synth_rain_bed(midi: float, velocity: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    """Fallback gentle misty rain bed if RAIN_LOOP.wav is absent."""
    n = max(int(SAMPLE_RATE * max(duration, 4.0)), 1)
    left = rng.standard_normal(n)
    right = rng.standard_normal(n)
    b_bp, a_bp = signal.butter(2, [320.0 / (SAMPLE_RATE * 0.5), 4200.0 / (SAMPLE_RATE * 0.5)], btype="band")
    l_f = signal.lfilter(b_bp, a_bp, left)
    r_f = signal.lfilter(b_bp, a_bp, right)
    stereo = np.stack([l_f, r_f], axis=1) * (0.045 * velocity)
    fade = min(int(0.9 * SAMPLE_RATE), n // 4)
    stereo[:fade] *= np.linspace(0.0, 1.0, fade)[:, None]
    stereo[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    return stereo.astype(np.float32)


SYNTH_FALLBACKS: dict[str, Callable] = {
    "odaiko": synth_odaiko,
    "nagado": synth_odaiko,
    "fuchi": synth_fuchi,
    "shime": synth_shime,
    "shamisen": synth_shamisen,
    "shamisen_slap": synth_shamisen_slap,
    "shakuhachi": synth_shakuhachi,
    "rain_drum": synth_rain_drum,
    "rain_bed": synth_rain_bed,
}


# ---------------------------------------------------------------------------
# Multi-Velocity, Round-Robin Sample Instrument
# ---------------------------------------------------------------------------

@dataclass
class SampleZone:
    audio: np.ndarray
    root_midi: float = 62.0
    vel_min: float = 0.0
    vel_max: float = 1.0
    lead_ms: float = 0.0


@dataclass
class Instrument:
    name: str
    fallback_kind: str
    zones: list[SampleZone] = field(default_factory=list)
    pitched: bool = True
    gain_db: float = 0.0
    pan: float = 0.0
    attack_ms: float = 0.0
    release_ms: float = 90.0
    natural_decay: bool = False  # If True, let full drum decay ring rather than gating to duration
    lead_ms: float = 0.0         # Pre-onset anticipation so breathy/flam sounds land dead-on the beat
    _rr_cursor: int = 0

    def render_note(self, midi: float, velocity: float, duration: float, rng: np.random.Generator) -> tuple[np.ndarray, float]:
        vel = float(np.clip(velocity, 0.05, 1.0))
        zone_lead_ms = self.lead_ms
        if self.zones:
            # 1. Filter by velocity layer (fallback to all zones if none match)
            vel_matches = [z for z in self.zones if z.vel_min <= vel <= z.vel_max]
            pool = vel_matches if vel_matches else self.zones
            # 2. Pick closest root note for pitched instruments, else round-robin across the layer
            if self.pitched:
                best_dist = min(abs(z.root_midi - midi) for z in pool)
                candidates = [z for z in pool if abs(z.root_midi - midi) <= best_dist + 0.35]
            else:
                candidates = pool
            zone = candidates[self._rr_cursor % len(candidates)]
            self._rr_cursor += 1
            zone_lead_ms = self.lead_ms + zone.lead_ms

            if self.pitched:
                audio = pitch_shift_resample(zone.audio, float(midi - zone.root_midi))
            else:
                # Tiny +/-10 cent organic drum variation so repeated hits stay alive
                audio = pitch_shift_resample(zone.audio, float(rng.uniform(-0.10, 0.10)))

            if not self.natural_decay:
                rel_s = max(0.02, self.release_ms * 0.001)
                max_len = min(len(audio), int((duration + rel_s) * SAMPLE_RATE))
                audio = audio[:max_len].copy()
                fade = min(int(rel_s * SAMPLE_RATE), len(audio))
                if fade > 1 and max_len < len(zone.audio):
                    audio[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)[:, None]

            if self.attack_ms > 0.0 and len(audio) > 4:
                atk = min(int(self.attack_ms * 0.001 * SAMPLE_RATE), len(audio) // 2)
                if atk > 1:
                    audio[:atk] *= np.sin(np.linspace(0.0, math.pi * 0.5, atk, dtype=np.float32))[:, None]

            vel_scale = (0.55 + 0.45 * vel) if len(vel_matches) < len(self.zones) else vel
            audio = audio * vel_scale
        else:
            fn = SYNTH_FALLBACKS[self.fallback_kind]
            audio = fn(midi, vel, duration, rng)

        gain = 10.0 ** (self.gain_db / 20.0)
        audio = audio * gain
        if abs(self.pan) > 1e-4:
            l_gain = math.cos((self.pan + 1.0) * math.pi * 0.25) * math.sqrt(2.0)
            r_gain = math.sin((self.pan + 1.0) * math.pi * 0.25) * math.sqrt(2.0)
            audio = np.stack([audio[:, 0] * l_gain, audio[:, 1] * r_gain], axis=1)
        return audio.astype(np.float32), zone_lead_ms


@dataclass
class NoteEvent:
    beat: float          # 0-based beat position inside the loop (e.g. 0.0 .. 64.0)
    instrument: str      # key into kit
    note: str | int      # e.g. "D3" or 50
    velocity: float = 0.8
    duration_beats: float = 0.5
    humanize_ms: float = 4.0


class StemRenderer:
    """Renders NoteEvents into sample-accurate, tail-wrapped stereo buffers."""

    def __init__(
        self,
        bpm: float,
        bars: int,
        beats_per_bar: int = 4,
        seed: int = 1997,
        reverb_ir: Optional[np.ndarray] = None,
    ):
        self.bpm = bpm
        self.bars = bars
        self.beats_per_bar = beats_per_bar
        self.total_beats = bars * beats_per_bar
        self.sec_per_beat = 60.0 / bpm
        self.loop_samples = round(self.total_beats * self.sec_per_beat * SAMPLE_RATE)
        self.tail_samples = round(3.0 * SAMPLE_RATE)
        self.rng = np.random.default_rng(seed)
        self.reverb_ir = reverb_ir

    def render_stem(
        self,
        events: list[NoteEvent],
        kit: dict[str, Instrument],
        reverb_wet: float = 0.16,
        reverb_decay: float = 0.52,
        carve_melee_pocket: bool = True,
        stem_gain_db: float = 0.0,
        wrap_tail: bool = True,
    ) -> np.ndarray:
        buf = np.zeros((self.loop_samples + self.tail_samples, 2), dtype=np.float32)
        for ev in events:
            inst = kit[ev.instrument]
            midi = note_to_midi(ev.note)
            dur_s = max(0.05, ev.duration_beats * self.sec_per_beat)
            clip, lead_ms = inst.render_note(midi, ev.velocity, dur_s, self.rng)
            jitter_s = self.rng.uniform(-ev.humanize_ms, ev.humanize_ms) * 0.001
            onset_s = ev.beat * self.sec_per_beat + jitter_s - (lead_ms * 0.001)
            start_idx = round(onset_s * SAMPLE_RATE)
            if start_idx < 0:
                if wrap_tail:
                    start_idx += self.loop_samples
                else:
                    clip = clip[-start_idx:]
                    start_idx = 0
            end_idx = min(len(buf), start_idx + len(clip))
            if end_idx > start_idx:
                buf[start_idx:end_idx] += clip[:end_idx - start_idx]

        # Subtle high-pass to keep sub-32 Hz clean
        b_hp, a_hp = signal.butter(2, 32.0 / (SAMPLE_RATE * 0.5), btype="high")
        buf = apply_biquad(buf, b_hp, a_hp)

        # Gentle -2.5 dB pocket around 210 Hz so recorded T-042 melee hits punch through
        if carve_melee_pocket:
            b_eq, a_eq = peaking_eq_coeffs(210.0, 1.1, -2.5)
            buf = apply_biquad(buf, b_eq, a_eq)

        if reverb_wet > 0.0:
            if self.reverb_ir is not None:
                buf = convolution_reverb(buf, self.reverb_ir, wet=reverb_wet)
            else:
                buf = theater_reverb(buf, wet=reverb_wet, decay=reverb_decay)

        looped = wrap_loop(buf, self.loop_samples) if wrap_tail else buf[:self.loop_samples].copy()
        looped *= 10.0 ** (stem_gain_db / 20.0)
        return master_polish(looped, ceiling_db=-1.5)


def export_ogg(audio: np.ndarray, destination: Path, quality: int = 6) -> None:
    """Encode float32 stereo [N, 2] to compact Ogg Vorbis via imageio-ffmpeg."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.clip(audio, -1.0, 1.0).astype("<f4")
    cmd = [
        imageio_ffmpeg.get_ffmpeg_exe(),
        "-v", "error", "-y",
        "-f", "f32le", "-ar", str(SAMPLE_RATE), "-ac", "2", "-i", "pipe:0",
        "-c:a", "libvorbis", "-q:a", str(quality),
        str(destination),
    ]
    subprocess.run(cmd, input=pcm.tobytes(), check=True)


def export_wav(audio: np.ndarray, destination: Path, mono: bool = False) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    data = np.mean(audio, axis=1) if (mono and audio.ndim == 2) else audio
    pcm = np.rint(np.clip(data, -1.0, 1.0) * 32767.0).astype("<i2")
    wavfile.write(destination, SAMPLE_RATE, pcm)

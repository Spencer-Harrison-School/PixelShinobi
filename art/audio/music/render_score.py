"""Build all Pixel Mages cohesive soundtrack tracks (Main Theme + 4 variations) + weaving notes.

Run from repo root:
    py art/audio/music/render_score.py                 # renders all 5 tracks + weaving notes
    py art/audio/music/render_score.py --preview       # also writes stereo preview WAVs in art/audio/music/previews/
    py art/audio/music/render_score.py --track boss_battle --preview   # render one track fast
"""
from __future__ import annotations

import argparse
import glob as globlib
import json
from pathlib import Path
import sys
from typing import Optional

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
ROOT = THIS_DIR.parents[2]
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

from daw_engine import (  # noqa: E402
    Instrument,
    SAMPLE_RATE,
    SampleZone,
    StemRenderer,
    decode_audio,
    export_ogg,
    export_wav,
    load_impulse_response,
    master_polish,
    measure_peak_lead_ms,
    note_to_midi,
    shape_tone,
    soft_limit,
    trim_sample_onset,
)
import hirajoshi_scores  # noqa: E402
import mountain_v3_scores  # noqa: E402
import soundtrack_scores  # noqa: E402


def _load_audio_cached(cache: dict[Path, np.ndarray], path: Path) -> np.ndarray:
    if path not in cache:
        cache[path] = decode_audio(path)
    return cache[path]


def load_kit(manifest_path: Path) -> tuple[dict[str, Instrument], dict[str, int], Optional[np.ndarray], Optional[np.ndarray]]:
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    audio_cache: dict[Path, np.ndarray] = {}
    kit: dict[str, Instrument] = {}
    sample_counts: dict[str, int] = {}

    ir_studio = load_impulse_response(ROOT / manifest["reverb_ir"]) if manifest.get("reverb_ir") else None
    ir_temple = load_impulse_response(ROOT / manifest["reverb_ir_temple"], max_seconds=3.2) if manifest.get("reverb_ir_temple") else ir_studio

    for name, spec in manifest["instruments"].items():
        zones: list[SampleZone] = []
        for entry in spec.get("zones", []):
            paths: list[Path] = []
            if "glob" in entry:
                pattern = str(ROOT / entry["glob"])
                paths = [Path(p) for p in sorted(globlib.glob(pattern))]
            elif "path" in entry:
                candidate = ROOT / entry["path"]
                if candidate.exists():
                    paths = [candidate]

            vel_min = float(entry.get("vel_min", 0.0))
            vel_max = float(entry.get("vel_max", 1.0))
            root_midi = note_to_midi(entry.get("root", "D4"))
            start_sec = float(entry.get("start_sec", 0.0))
            end_sec = entry.get("end_sec")
            do_trim = bool(entry.get("trim_onset", False))
            norm_peak = float(entry.get("normalize_peak", 0.0))

            onset_thr = float(spec.get("onset_threshold", 0.015))
            align_peak = spec.get("align_to_peak_ms")

            for src in paths:
                full = _load_audio_cached(audio_cache, src)
                s0 = max(0, round(start_sec * SAMPLE_RATE))
                s1 = len(full) if end_sec is None else min(len(full), round(float(end_sec) * SAMPLE_RATE))
                clip = full[s0:s1].copy()
                if do_trim:
                    clip = trim_sample_onset(clip, threshold_ratio=onset_thr, pre_roll_ms=2.5)
                clip = shape_tone(
                    clip,
                    low_boost_hz=float(spec.get("low_boost_hz", 0.0)),
                    low_boost_db=float(spec.get("low_boost_db", 0.0)),
                    notch_hz=float(spec.get("notch_hz", 0.0)),
                    notch_db=float(spec.get("notch_db", 0.0)),
                    lowpass_hz=float(spec.get("lowpass_hz", 0.0)),
                )
                if norm_peak > 0.0 and len(clip) > 0:
                    pk = float(np.max(np.abs(clip)))
                    if pk > 1e-6:
                        clip *= norm_peak / pk
                zone_lead = measure_peak_lead_ms(clip, float(align_peak)) if align_peak is not None else 0.0
                if len(clip) > 0:
                    zones.append(
                        SampleZone(
                            audio=clip,
                            root_midi=root_midi,
                            vel_min=vel_min,
                            vel_max=vel_max,
                            lead_ms=zone_lead,
                        )
                    )

        kit[name] = Instrument(
            name=name,
            fallback_kind=spec["fallback"],
            zones=zones,
            pitched=bool(spec.get("pitched", True)),
            gain_db=float(spec.get("gain_db", 0.0)),
            pan=float(spec.get("pan", 0.0)),
            attack_ms=float(spec.get("attack_ms", 0.0)),
            release_ms=float(spec.get("release_ms", 90.0)),
            natural_decay=bool(spec.get("natural_decay", False)),
            lead_ms=float(spec.get("lead_ms", 0.0)),
        )
        sample_counts[name] = len(zones)

    return kit, sample_counts, ir_studio, ir_temple


def render_weave_notes(kit: dict[str, Instrument], out_dir: Path) -> dict[str, float]:
    """Render 4 scale-matched sign plucks + match rake + fizzle slap from the shamisen kit."""
    rng = np.random.default_rng(43)
    report: dict[str, float] = {}
    shamisen = kit["shamisen"]
    slap = kit["shamisen_slap"]

    for name, note in soundtrack_scores.WEAVE_SIGN_NOTES.items():
        clip, _ = shamisen.render_note(note_to_midi(note), velocity=0.92, duration=0.28, rng=rng)
        clip = shape_tone(clip, notch_hz=3200.0, notch_db=-3.5, lowpass_hz=6800.0)
        clip = soft_limit(clip * 1.25, ceiling_db=-2.0)
        export_wav(clip, out_dir / f"{name}.wav", mono=True)
        report[name] = round(len(clip) / SAMPLE_RATE, 4)

    n1, _ = shamisen.render_note(note_to_midi("A4"), velocity=0.85, duration=0.28, rng=rng)
    n2, _ = shamisen.render_note(note_to_midi("D5"), velocity=0.98, duration=0.45, rng=rng)
    offset = round(0.055 * SAMPLE_RATE)
    match_buf = np.zeros((max(len(n1), offset + len(n2)), 2), dtype=np.float32)
    match_buf[:len(n1)] += n1
    match_buf[offset:offset + len(n2)] += n2
    match_buf = shape_tone(match_buf, notch_hz=3200.0, notch_db=-3.5, lowpass_hz=6800.0)
    match_buf = soft_limit(match_buf * 1.2, ceiling_db=-2.0)
    export_wav(match_buf, out_dir / "weave_match.wav", mono=True)
    report["weave_match"] = round(len(match_buf) / SAMPLE_RATE, 4)

    fizz, _ = slap.render_note(note_to_midi("D3"), velocity=0.88, duration=0.16, rng=rng)
    fizz = shape_tone(fizz, lowpass_hz=5200.0)
    fizz = soft_limit(fizz * 1.35, ceiling_db=-2.5)
    export_wav(fizz, out_dir / "weave_fizzle.wav", mono=True)
    report["weave_fizzle"] = round(len(fizz) / SAMPLE_RATE, 4)
    return report


def render_track(
    track: soundtrack_scores.TrackSpec,
    kit: dict[str, Instrument],
    ir: Optional[np.ndarray],
    write_preview: bool,
    preview_dir: Optional[Path] = None,
) -> dict:
    renderer = StemRenderer(track.bpm, track.bars, beats_per_bar=4, seed=1997, reverb_ir=ir)
    music_out = ROOT / "game/audio/music" / track.out_subdir
    rendered: list[np.ndarray] = []
    stem_report: dict[str, dict] = {}

    for stem in track.stems:
        audio = renderer.render_stem(
            events=stem.events,
            kit=kit,
            reverb_wet=stem.reverb_wet,
            reverb_decay=stem.reverb_decay,
            carve_melee_pocket=stem.carve_melee_pocket,
            stem_gain_db=stem.gain_db,
            wrap_tail=track.loop,
        )
        if not track.loop:
            # Non-looping tracks (death requiem) fade cleanly to silence instead of wrapping into bar 1
            fade_len = min(int(2.2 * SAMPLE_RATE), len(audio) // 4)
            audio[-fade_len:] *= np.linspace(1.0, 0.0, fade_len, dtype=np.float32)[:, None]
        assert len(audio) == renderer.loop_samples, f"Stem {stem.name} sample count mismatch"
        assert np.isfinite(audio).all(), f"Non-finite samples in {stem.name}"
        export_ogg(audio, music_out / f"{stem.name}.ogg", quality=6)
        rendered.append(audio)
        rms = float(np.sqrt(np.mean(audio * audio)))
        peak = float(np.max(np.abs(audio)))
        stem_report[stem.name] = {
            "events": len(stem.events),
            "samples": len(audio),
            "duration_seconds": round(len(audio) / SAMPLE_RATE, 4),
            "peak_dbfs": round(20.0 * np.log10(max(peak, 1e-9)), 2),
            "rms_dbfs": round(20.0 * np.log10(max(rms, 1e-9)), 2),
        }

    if write_preview:
        out_preview_dir = preview_dir or (THIS_DIR / "previews")
        out_preview_dir.mkdir(parents=True, exist_ok=True)
        mix = np.zeros((renderer.loop_samples, 2), dtype=np.float32)
        scale = 1.0 if len(rendered) == 1 else (0.85 if len(rendered) == 2 else 0.72)
        for audio in rendered:
            mix += audio * scale
        export_wav(master_polish(mix, ceiling_db=-1.0), out_preview_dir / f"{track.track_id}_preview.wav")
        # For 5-stem adaptive combat/boss tracks, also write a calm-only (Stems 1+2, no shamisen) preview
        # AND a dynamic escalation preview (bars 0-7 calm rain/flute/taiko -> bars 8-15 shamisen combat!).
        if len(rendered) == 5:
            calm_mix = (rendered[0] * 0.90 + rendered[1] * 0.85)
            export_wav(master_polish(calm_mix, ceiling_db=-1.0), out_preview_dir / f"{track.track_id}_calm_preview.wav")
            half = renderer.loop_samples // 2
            xfade = min(int(2.0 * SAMPLE_RATE), half // 2)
            ramp = np.zeros(renderer.loop_samples, dtype=np.float32)
            ramp[half - xfade // 2:half + xfade // 2] = np.linspace(0.0, 1.0, xfade, dtype=np.float32)
            ramp[half + xfade // 2:] = 1.0
            dyn_mix = (
                rendered[0] * 0.82
                + rendered[1] * 0.78
                + (rendered[2] * 0.76 + rendered[3] * 0.74 + rendered[4] * 0.68) * ramp[:, None]
            )
            export_wav(master_polish(dyn_mix, ceiling_db=-1.0), out_preview_dir / f"{track.track_id}_transition_preview.wav")

    return {
        "bpm": track.bpm,
        "bars": track.bars,
        "loop": track.loop,
        "stems": stem_report,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Render Pixel Mages cohesive soundtrack suite.")
    parser.add_argument("--preview", action="store_true", help="Also write stereo preview WAVs.")
    parser.add_argument("--track", default="all", help="Track id to render, or 'all'.")
    parser.add_argument("--set", dest="score_set", choices=["v1", "v2", "v3"], default="v3", help="Score set to render (default: v3 Tranquil Mountain).")
    args = parser.parse_args()

    kit, sample_counts, ir_studio, ir_temple = load_kit(THIS_DIR / "kit_manifest.json")
    if args.score_set == "v3":
        all_tracks = mountain_v3_scores.build_all_v3_tracks()
        preview_dir = THIS_DIR / "previews_v3"
    elif args.score_set == "v2":
        all_tracks = hirajoshi_scores.build_all_v2_tracks()
        preview_dir = THIS_DIR / "previews_v2"
    else:
        all_tracks = soundtrack_scores.build_all_tracks()
        preview_dir = THIS_DIR / "previews"
    selected = all_tracks if args.track == "all" else [t for t in all_tracks if t.track_id == args.track]
    if not selected:
        raise ValueError(f"Unknown track '{args.track}'. Choices: {[t.track_id for t in all_tracks]}")

    tracks_report: dict[str, dict] = {}
    for track in selected:
        ir = ir_temple if track.use_temple_ir else ir_studio
        tracks_report[track.track_id] = render_track(track, kit, ir, args.preview, preview_dir=preview_dir)

    weave_report = render_weave_notes(kit, ROOT / "game/audio/weave")

    summary = {
        "score_set": args.score_set,
        "sample_rate": SAMPLE_RATE,
        "using_studio_ir": ir_studio is not None,
        "using_temple_ir": ir_temple is not None,
        "kit_sample_zones": sample_counts,
        "tracks": tracks_report,
        "weave_sfx": weave_report,
    }
    (THIS_DIR / "exports.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()

"""Render Set 2 (D Hirajoshi full-track melody variations) into art/audio/music/previews_v2/
without touching Set 1 runtime stems or previews.

Run from repo root:
    py art/audio/music/render_v2_previews.py
"""
from __future__ import annotations

import json
from pathlib import Path
import sys

import numpy as np

THIS_DIR = Path(__file__).resolve().parent
if str(THIS_DIR) not in sys.path:
    sys.path.insert(0, str(THIS_DIR))

from daw_engine import SAMPLE_RATE, StemRenderer, export_wav, master_polish  # noqa: E402
from render_score import load_kit  # noqa: E402
import hirajoshi_scores  # noqa: E402


def main() -> None:
    kit, sample_counts, ir_studio, ir_temple = load_kit(THIS_DIR / "kit_manifest.json")
    preview_dir = THIS_DIR / "previews_v2"
    preview_dir.mkdir(parents=True, exist_ok=True)
    report: dict[str, dict] = {}

    for track in hirajoshi_scores.build_all_v2_tracks():
        ir = ir_temple if track.use_temple_ir else ir_studio
        renderer = StemRenderer(track.bpm, track.bars, beats_per_bar=4, seed=2026, reverb_ir=ir)
        rendered: list[np.ndarray] = []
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
                fade_len = min(int(2.2 * SAMPLE_RATE), len(audio) // 4)
                audio[-fade_len:] *= np.linspace(1.0, 0.0, fade_len, dtype=np.float32)[:, None]
            rendered.append(audio)

        mix = np.zeros((renderer.loop_samples, 2), dtype=np.float32)
        scale = 1.0 if len(rendered) == 1 else (0.85 if len(rendered) == 2 else 0.72)
        for audio in rendered:
            mix += audio * scale
        final = master_polish(mix, ceiling_db=-1.0)
        out_path = preview_dir / f"{track.track_id}_preview.wav"
        export_wav(final, out_path)
        rms = float(np.sqrt(np.mean(final * final)))
        peak = float(np.max(np.abs(final)))
        report[track.track_id] = {
            "bpm": track.bpm,
            "bars": track.bars,
            "stems": len(track.stems),
            "duration_seconds": round(len(final) / SAMPLE_RATE, 2),
            "peak_dbfs": round(20.0 * np.log10(max(peak, 1e-9)), 2),
            "rms_dbfs": round(20.0 * np.log10(max(rms, 1e-9)), 2),
            "preview": str(out_path.relative_to(THIS_DIR.parents[2])),
        }

    print(json.dumps({"kit_sample_zones": sample_counts, "set_2_tracks": report}, indent=2))


if __name__ == "__main__":
    main()

# Pixel Mages Code-as-DAW (`art/audio/music/`)

Reproducible Python Code-as-DAW for Pixel Mages’ cohesive 5-track acoustic soundtrack
(all grown from one shared D *Hirajoshi* / *Min'yo* Main Motif) plus scale-matched weaving notes.

## Rebuild runtime audio

Requires Python 3.12+ with `numpy`, `scipy`, and `imageio-ffmpeg` (same environment as `art/audio/process_hits.py`):

```powershell
py art/audio/music/render_score.py                 # renders Set 2 (D Hirajoshi, default) into game/audio/music/
py art/audio/music/render_score.py --set v1        # optional Set 1 (D Min'yo)
py art/audio/music/render_score.py --preview       # also writes stereo preview WAVs locally (not committed)
py art/audio/music/render_score.py --track boss_battle --preview
```

Outputs:
- `game/audio/music/main_theme/main_theme.ogg` (98 BPM, 16-bar loop)
- `game/audio/music/exploration/stem_01_base_beat.ogg` .. `stem_02_motif_echo.ogg` (104 BPM, 2 stems)
- `game/audio/music/shibuki/stem_01_ma.ogg` .. `stem_05_odaiko_shakuhachi.ogg` (108 BPM, 5 stems)
- `game/audio/music/boss/stem_01_boss_foundation.ogg` .. `stem_05_boss_climax.ogg` (114 BPM, 5 stems)
- `game/audio/music/death/death_requiem.ogg` (74 BPM, 8-bar non-looping elegy)
- `game/audio/weave/sign_up.wav`, `sign_right.wav`, `sign_down.wav`, `sign_left.wav`, `weave_match.wav`, `weave_fizzle.wav`

## Architecture

- `daw_engine.py`: multi-velocity round-robin sampler, fractional-semitone tuning, transient peak-lead alignment, Abbey Road band-passed FFT convolution reverb (`Studio.wav` / `Church.wav` IRs), Mid-Side mono low-end (<130 Hz), dynamic 2.4–7.2 kHz de-harsher, warm treble shelf, analog low-mid warmth, slow-attack bus glue compression, seamless loop-tail wrapping, and acoustic fallback synths if `sounds/instruments/` is absent.
- `kit_manifest.json`: maps 204 real acoustic sample zones from untracked `sounds/instruments/`.
- `hirajoshi_scores.py`: default Set 2 score (D *Hirajoshi* motif extracted from the source taiko-shamisen track).
- `soundtrack_scores.py`: Set 1 score (D *Min'yo* motif) and shared base groove/motif helpers.

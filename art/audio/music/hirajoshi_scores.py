"""Set 2 Soundtrack Suite: 5 cohesive variations grown from the D Hirajoshi melody
extracted from sounds/instruments/Taiko_shamisen_full_track_fight_music.wav and
sounds/instruments/taiko_shamisen_samples/phrases/.

Extracted Source Scale & Signature Motif (D Hirajoshi: D - E - F - A - Bb):
  - Opening Hook (Cell A):  A3 -> D4 -> Bb3 -> A3  (signature semitone drop Bb -> A!)
  - Rising Answer (Cell B): E4 -> F4 -> A4 -> Bb4 -> A4
  - Combat Drive (Cell C):  D4 -> D4 -> E4 -> F4 -> E4 -> D4  (from 03_combat_a_bed)
  - Closing Cadence:        G4 -> F4 -> E4 -> D4

Set 1 (soundtrack_scores.py + previews/) stays completely untouched.
Set 2 previews render into art/audio/music/previews_v2/.
"""
from __future__ import annotations

from daw_engine import NoteEvent
from soundtrack_scores import StemSpec, TrackSpec, _add_unified_base_bar, _emit_motif

# ---------------------------------------------------------------------------
# Extracted Full-Track D Hirajoshi Motif — locked cleanly to the shared 8th-note pocket
# ---------------------------------------------------------------------------
HIRA_HOOK_A = [
    (0.0, "A3", 0.84, 0.90),
    (1.0, "D4", 0.90, 0.95),
    (2.0, "Bb3", 0.86, 0.90),
    (3.0, "A3", 0.88, 1.35),
]
HIRA_HOOK_B = [
    (0.0, "E4", 0.84, 0.90),
    (1.0, "F4", 0.86, 0.50),
    (1.5, "E4", 0.80, 0.50),
    (2.0, "D4", 0.90, 1.20),
    (3.5, "A3", 0.82, 0.60),
]
HIRA_HIGH_CALL = [
    (0.0, "D4", 0.86, 0.90),
    (1.0, "F4", 0.84, 0.50),
    (1.5, "A4", 0.90, 0.50),
    (2.0, "Bb4", 0.92, 0.95),
    (3.0, "A4", 0.88, 1.25),
]
HIRA_COMBAT_DRIVE = [
    (0.0, "D4", 0.90, 0.50),
    (0.5, "D4", 0.78, 0.50),
    (1.0, "E4", 0.86, 0.50),
    (1.5, "F4", 0.88, 0.50),
    (2.0, "E4", 0.84, 0.50),
    (2.5, "D4", 0.90, 0.90),
    (3.5, "A3", 0.82, 0.50),
]
HIRA_CADENCE = [
    (0.0, "G4", 0.86, 0.95),
    (1.0, "F4", 0.84, 0.50),
    (1.5, "E4", 0.82, 0.95),
    (2.5, "D4", 0.92, 1.70),
]


# ===========================================================================
# 1. V2 MAIN THEME (98 BPM, 16 bars — Hirajoshi opening hook + sustained flute swells)
# ===========================================================================
def build_v2_main_theme() -> TrackSpec:
    events: list[NoteEvent] = []

    for bar in (0, 8, 12):
        events.append(NoteEvent(bar * 4.0, "singing_bowl", "D4", velocity=0.66 if bar != 12 else 0.58, duration_beats=7.5, humanize_ms=2.0))
    events.append(NoteEvent(0.0, "bowl_drone", "A4", velocity=0.48, duration_beats=15.0, humanize_ms=4.0))
    events.append(NoteEvent(48.0, "bowl_drone", "D4", velocity=0.52, duration_beats=15.0, humanize_ms=4.0))

    for bar, note in [(0, "D5"), (1, "A4"), (2, "E5"), (3, "D5"), (12, "A4"), (13, "D5"), (14, "E5"), (15, "D5")]:
        events.append(NoteEvent(bar * 4.0, "koshi_chime", note, velocity=0.56, duration_beats=3.5, humanize_ms=2.0))

    # Bars 0-3: Opening ma — sparse O-daiko heartbeat + lone shamisen hint on bar 2-3
    for bar in range(0, 4):
        _add_unified_base_bar(events, bar, heavy=False, sparse=True, with_fuchi=(bar >= 2))
    _emit_motif(events, 2, HIRA_HOOK_A, "shamisen", vel_scale=0.76, dur_scale=1.1)

    # Bars 4-7: Shamisen states the full extracted D Hirajoshi theme over the grounded taiko pocket
    for bar in range(4, 8):
        _add_unified_base_bar(events, bar, heavy=True, sparse=False, with_fuchi=True)
    _emit_motif(events, 4, HIRA_HOOK_A, "shamisen", vel_scale=0.96, dur_scale=1.05)
    _emit_motif(events, 5, HIRA_HOOK_B, "shamisen", vel_scale=0.94, dur_scale=1.05)
    _emit_motif(events, 6, HIRA_HIGH_CALL, "shamisen", vel_scale=0.98, dur_scale=1.0)
    _emit_motif(events, 7, HIRA_CADENCE, "shamisen", vel_scale=0.96, dur_scale=1.05)

    # Bars 8-11: Full noble ensemble — crisp Shamisen + tight Shime + LONG warm Shakuhachi swells
    for bar in range(8, 12):
        _add_unified_base_bar(events, bar, heavy=True, sparse=False, with_fuchi=True)
        b = bar * 4.0
        for off, vel in [(0.0, 0.56), (1.5, 0.52), (2.0, 0.62), (2.5, 0.56), (3.5, 0.50)]:
            events.append(NoteEvent(b + off, "shime", "A3", velocity=vel, duration_beats=0.24, humanize_ms=1.5))
    _emit_motif(events, 8, HIRA_HOOK_A, "shamisen", vel_scale=1.0, dur_scale=1.0)
    _emit_motif(events, 9, HIRA_COMBAT_DRIVE, "shamisen", vel_scale=0.96, dur_scale=1.0)
    _emit_motif(events, 10, HIRA_HIGH_CALL, "shamisen", vel_scale=1.02, dur_scale=1.0)
    _emit_motif(events, 11, HIRA_CADENCE, "shamisen", vel_scale=0.98, dur_scale=1.05)

    # Long velvety sustained Shakuhachi pedal & counter-tones in D Hirajoshi
    for beat, note, vel, dur in [
        (32.0, "D4", 0.72, 3.6),
        (36.0, "Bb3", 0.70, 2.0),
        (38.0, "A3", 0.72, 2.2),
        (40.0, "F4", 0.72, 2.4),
        (42.5, "E4", 0.68, 1.6),
        (44.0, "D4", 0.74, 4.2),
    ]:
        events.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    # Bars 12-15: Ma dropout — drums silent on bars 12-13, lone shamisen & chimes breathe
    _emit_motif(events, 12, HIRA_HOOK_A, "shamisen", vel_scale=0.68, dur_scale=1.1)
    _emit_motif(events, 14, HIRA_CADENCE, "shamisen", vel_scale=0.72, dur_scale=1.15)
    events.append(NoteEvent(14 * 4.0, "odaiko", "D2", velocity=0.58, duration_beats=2.0, humanize_ms=2.0))
    events.append(NoteEvent(15 * 4.0 + 3.0, "fuchi", "C5", velocity=0.44, duration_beats=0.2, humanize_ms=1.5))

    return TrackSpec(
        track_id="main_theme",
        out_subdir="main_theme",
        bpm=98.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[StemSpec("main_theme", events, reverb_wet=0.24, reverb_decay=0.58, gain_db=0.0, carve_melee_pocket=False)],
    )


# ===========================================================================
# 2. V2 EXPLORATION STRIPPED (104 BPM, 16 bars, 2 stems — hypnotic base + Hirajoshi whispers)
# ===========================================================================
def build_v2_exploration() -> TrackSpec:
    base_events: list[NoteEvent] = []
    for bar in range(16):
        _add_unified_base_bar(base_events, bar, heavy=True, sparse=(bar == 15), with_fuchi=True)

    echo_events: list[NoteEvent] = []
    _emit_motif(echo_events, 0, HIRA_HOOK_A, "shamisen", vel_scale=0.70, dur_scale=1.0)
    _emit_motif(echo_events, 2, HIRA_HOOK_B, "shamisen", vel_scale=0.64, dur_scale=1.0)
    # Bars 4-5: MUTED (base beat breathes!)
    _emit_motif(echo_events, 6, HIRA_CADENCE, "shamisen", vel_scale=0.68, dur_scale=1.05, octave_shift=-1)
    # Bars 8-11: Long smooth low shakuhachi Hirajoshi breath (D4 -> Bb3 -> A3 -> D4)
    for beat, note, vel, dur in [
        (32.0, "D4", 0.64, 3.6),
        (36.0, "Bb3", 0.62, 2.0),
        (38.0, "A3", 0.62, 2.2),
        (40.0, "E4", 0.60, 2.0),
        (42.0, "D4", 0.64, 3.6),
    ]:
        echo_events.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))
    # Bars 12-13: MUTED again!
    _emit_motif(echo_events, 14, HIRA_HOOK_A, "shamisen", vel_scale=0.66, dur_scale=1.0)
    for bar, note in [(0, "D5"), (4, "A4"), (8, "E5"), (12, "D5")]:
        echo_events.append(NoteEvent(bar * 4.0, "koshi_chime", note, velocity=0.50, duration_beats=3.5, humanize_ms=2.0))

    return TrackSpec(
        track_id="exploration_stripped",
        out_subdir="exploration",
        bpm=104.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[
            StemSpec("stem_01_base_beat", base_events, reverb_wet=0.16, gain_db=0.0, carve_melee_pocket=True),
            StemSpec("stem_02_motif_echo", echo_events, reverb_wet=0.22, gain_db=-0.5, carve_melee_pocket=True),
        ],
    )


# ===========================================================================
# 3. V2 COMBAT (108 BPM, 16 bars, 5 adaptive stems — Hirajoshi combat drive)
# ===========================================================================
def build_v2_combat() -> TrackSpec:
    # Stem 1: Rock-solid heavy looping taiko foundation
    s1: list[NoteEvent] = []
    for bar in range(16):
        _add_unified_base_bar(s1, bar, heavy=True, sparse=False, with_fuchi=True)

    # Stem 2: Tight interlocking Shime-daiko with bar-11 breath + bar-7/15 rolls
    s2: list[NoteEvent] = []
    tight_shime = [
        (0.0, 0.76), (0.5, 0.46), (1.0, 0.58), (1.5, 0.72),
        (2.0, 0.80), (2.5, 0.74), (3.0, 0.56), (3.5, 0.74),
    ]
    for bar in range(16):
        b = bar * 4.0
        if bar == 11:
            s2.append(NoteEvent(b + 2.5, "shime", "A3", velocity=0.68, duration_beats=0.22, humanize_ms=1.2))
            s2.append(NoteEvent(b + 3.0, "shime", "A3", velocity=0.76, duration_beats=0.22, humanize_ms=1.2))
            s2.append(NoteEvent(b + 3.5, "shime", "A3", velocity=0.84, duration_beats=0.22, humanize_ms=1.2))
            continue
        if bar in (7, 15):
            s2.append(NoteEvent(b + 0.0, "shime", "A3", velocity=0.78, duration_beats=0.3, humanize_ms=1.2))
            s2.append(NoteEvent(b + 1.0, "fuchi", "D5", velocity=0.72, duration_beats=0.2, humanize_ms=1.2))
            for step in range(8):
                s2.append(NoteEvent(b + 2.0 + step * 0.25, "shime", "A3", velocity=0.44 + 0.065 * step, duration_beats=0.20, humanize_ms=1.2))
            continue
        for off, vel in tight_shime:
            s2.append(NoteEvent(b + off, "shime", "A3", velocity=vel, duration_beats=0.24, humanize_ms=1.5))

    # Stem 3: Driving D Hirajoshi Shamisen chops (D - E - F - A - Bb) locked to exact 8th-note pocket
    s3: list[NoteEvent] = []
    chop_a = [
        (0.0, "shamisen", "D3", 0.90, 0.45),
        (0.5, "shamisen", "D3", 0.66, 0.35),
        (1.0, "shamisen_slap", "D3", 0.68, 0.20),
        (1.5, "shamisen", "E3", 0.84, 0.45),
        (2.0, "shamisen", "F3", 0.86, 0.45),
        (2.5, "shamisen", "A3", 0.88, 0.45),
        (3.0, "shamisen_slap", "D3", 0.70, 0.20),
        (3.5, "shamisen", "E3", 0.80, 0.40),
    ]
    chop_b = [
        (0.0, "shamisen", "D3", 0.90, 0.45),
        (0.5, "shamisen", "A3", 0.78, 0.40),
        (1.0, "shamisen_slap", "D3", 0.70, 0.20),
        (1.5, "shamisen", "Bb3", 0.88, 0.45),
        (2.0, "shamisen", "A3", 0.86, 0.45),
        (2.5, "shamisen", "F3", 0.84, 0.45),
        (3.0, "shamisen_slap", "D3", 0.72, 0.20),
        (3.5, "shamisen", "E3", 0.82, 0.40),
    ]
    for bar in range(16):
        b = bar * 4.0
        if bar in (7, 15):
            for off, inst, note, vel, dur in chop_a[:4]:
                s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.5))
            continue
        pattern = chop_b if bar % 4 in (1, 3) else chop_a
        for off, inst, note, vel, dur in pattern:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.8))

    # Stem 4: Extracted D Hirajoshi melody lead on Tsugaru Shamisen (with call-and-response rests)
    s4: list[NoteEvent] = []
    _emit_motif(s4, 0, HIRA_HOOK_A, "shamisen", vel_scale=1.02, dur_scale=0.95)
    _emit_motif(s4, 1, HIRA_HOOK_B, "shamisen", vel_scale=0.98, dur_scale=0.95)
    _emit_motif(s4, 2, HIRA_HIGH_CALL, "shamisen", vel_scale=1.04, dur_scale=0.95)
    _emit_motif(s4, 3, HIRA_CADENCE, "shamisen", vel_scale=1.02, dur_scale=0.95)
    _emit_motif(s4, 4, HIRA_COMBAT_DRIVE, "shamisen", vel_scale=1.02, dur_scale=0.90)
    _emit_motif(s4, 5, HIRA_HIGH_CALL, "shamisen", vel_scale=1.04, dur_scale=0.90)
    # Bar 8: Virtuosic D Hirajoshi 16th flurry answering bar 7 roll (D5 - Bb4 - A4 - F4 - E4 - D4)
    for off, note, vel, dur in [
        (0.0, "D5", 0.94, 0.45), (0.5, "Bb4", 0.86, 0.22), (0.75, "A4", 0.88, 0.22),
        (1.0, "Bb4", 0.90, 0.22), (1.25, "A4", 0.84, 0.22), (1.5, "F4", 0.88, 0.45),
        (2.0, "A4", 0.92, 0.45), (2.5, "F4", 0.86, 0.45), (3.0, "E4", 0.88, 0.45), (3.5, "D4", 0.92, 0.45),
    ]:
        s4.append(NoteEvent(8 * 4.0 + off, "shamisen", note, velocity=vel, duration_beats=dur, humanize_ms=1.5))
    _emit_motif(s4, 10, HIRA_COMBAT_DRIVE, "shamisen", vel_scale=1.04, dur_scale=0.90)
    _emit_motif(s4, 12, HIRA_HIGH_CALL, "shamisen", vel_scale=1.06, dur_scale=0.92)
    _emit_motif(s4, 13, HIRA_COMBAT_DRIVE, "shamisen", vel_scale=1.04, dur_scale=0.90)
    _emit_motif(s4, 14, HIRA_CADENCE, "shamisen", vel_scale=1.06, dur_scale=0.95)

    # Stem 5: Phase-aligned O-daiko Flams + LONG warm sustained Hirajoshi Shakuhachi swells
    s5: list[NoteEvent] = []
    for bar in (0, 4, 8, 12):
        b = bar * 4.0
        s5.append(NoteEvent(b + 0.0, "odaiko_flam", "A1", velocity=0.96, duration_beats=2.0, humanize_ms=1.0))
        s5.append(NoteEvent(b + 3.5, "odaiko", "A1", velocity=0.76, duration_beats=0.8, humanize_ms=1.5))
    s5.append(NoteEvent(15 * 4.0 + 2.0, "odaiko", "A1", velocity=0.84, duration_beats=0.8, humanize_ms=1.2))
    s5.append(NoteEvent(15 * 4.0 + 3.0, "odaiko_flam", "A1", velocity=0.94, duration_beats=1.0, humanize_ms=1.0))
    s5.append(NoteEvent(0.0, "koshi_chime", "D5", velocity=0.46, duration_beats=3.5, humanize_ms=2.0))
    s5.append(NoteEvent(32.0, "koshi_chime", "A4", velocity=0.46, duration_beats=3.5, humanize_ms=2.0))

    for beat, note, vel, dur in [
        (0.0, "D4", 0.72, 3.6),
        (4.0, "Bb3", 0.70, 2.0),
        (6.0, "A3", 0.72, 2.2),
        (12.0, "F4", 0.70, 2.2),
        (14.5, "D4", 0.72, 2.2),
        (32.0, "A4", 0.74, 3.6),
        (36.0, "F4", 0.72, 3.4),
        (48.0, "Bb4", 0.74, 2.0),
        (50.0, "A4", 0.74, 2.4),
        (54.0, "E4", 0.70, 2.2),
        (56.5, "D4", 0.74, 3.8),
    ]:
        s5.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    return TrackSpec(
        track_id="shibuki_combat",
        out_subdir="shibuki",
        bpm=108.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[
            StemSpec("stem_01_ma", s1, reverb_wet=0.14, gain_db=0.5),
            StemSpec("stem_02_shime_drive", s2, reverb_wet=0.12, gain_db=-2.5),
            StemSpec("stem_03_shamisen_chops", s3, reverb_wet=0.16, gain_db=-0.5),
            StemSpec("stem_04_shamisen_solo", s4, reverb_wet=0.18, gain_db=0.0),
            StemSpec("stem_05_odaiko_shakuhachi", s5, reverb_wet=0.28, gain_db=-1.5),
        ],
    )


# ===========================================================================
# 4. V2 BOSS BATTLE (114 BPM, 16 bars, 5 stems — fierce Hirajoshi boss climax)
# ===========================================================================
def build_v2_boss() -> TrackSpec:
    s1: list[NoteEvent] = []
    for bar in range(16):
        b = bar * 4.0
        if bar in (12, 13):
            if bar == 12:
                s1.append(NoteEvent(b + 0.0, "odaiko_flam", "A1", velocity=0.96, duration_beats=2.5, humanize_ms=1.0))
                s1.append(NoteEvent(b + 0.0, "singing_bowl", "D4", velocity=0.78, duration_beats=7.0, humanize_ms=2.0))
            s1.append(NoteEvent(b + 2.0, "fuchi", "C5", velocity=0.56, duration_beats=0.2, humanize_ms=1.5))
            s1.append(NoteEvent(b + 3.0, "fuchi", "D5", velocity=0.66, duration_beats=0.2, humanize_ms=1.5))
            continue
        s1.append(NoteEvent(b + 0.0, "odaiko_flam" if bar % 4 == 0 else "odaiko", "A1", velocity=0.94, duration_beats=1.5, humanize_ms=1.2))
        s1.append(NoteEvent(b + 1.5, "nagado", "D2", velocity=0.78, duration_beats=0.8, humanize_ms=1.5))
        s1.append(NoteEvent(b + 2.25, "odaiko", "A1", velocity=0.84, duration_beats=1.0, humanize_ms=1.5))
        s1.append(NoteEvent(b + 3.0, "nagado", "D2", velocity=0.76, duration_beats=0.6, humanize_ms=1.5))
        if bar % 4 == 0:
            s1.append(NoteEvent(b + 0.0, "singing_bowl", "D4", velocity=0.62, duration_beats=6.0, humanize_ms=2.0))

    s2: list[NoteEvent] = []
    for bar in range(16):
        b = bar * 4.0
        if bar == 12:
            continue
        if bar == 13:
            s2.append(NoteEvent(b + 0.5, "odaiko_buzz", "A1", velocity=0.78, duration_beats=1.5, humanize_ms=1.2))
            for step in range(8):
                s2.append(NoteEvent(b + 2.0 + step * 0.25, "shime_rimshot" if step % 2 == 1 else "shime", "A3", velocity=0.52 + 0.06 * step, duration_beats=0.2, humanize_ms=1.2))
            continue
        if bar in (7, 15):
            s2.append(NoteEvent(b + 0.0, "odaiko_buzz", "A1", velocity=0.84, duration_beats=1.6, humanize_ms=1.2))
            for step in range(8):
                s2.append(NoteEvent(b + 2.0 + step * 0.25, "shime_rimshot" if step >= 4 else "shime", "A3", velocity=0.50 + 0.062 * step, duration_beats=0.2, humanize_ms=1.2))
            continue
        for off, inst, vel in [
            (0.0, "shime", 0.80), (0.75, "shime_rimshot", 0.74), (1.5, "shime", 0.76),
            (2.25, "shime_rimshot", 0.84), (3.0, "shime", 0.72), (3.5, "shime_rimshot", 0.84),
        ]:
            s2.append(NoteEvent(b + off, inst, "A3", velocity=vel, duration_beats=0.22, humanize_ms=1.5))

    s3: list[NoteEvent] = []
    riff_a = [
        (0.0, "shamisen", "D3", 0.92, 0.35), (0.5, "shamisen_slap", "D3", 0.76, 0.18),
        (0.75, "shamisen", "E3", 0.88, 0.35), (1.5, "shamisen", "F3", 0.88, 0.35),
        (2.0, "shamisen_slap", "D3", 0.80, 0.18), (2.25, "shamisen", "Bb3", 0.94, 0.45),
        (3.0, "shamisen", "A3", 0.90, 0.35), (3.5, "shamisen", "D3", 0.86, 0.35),
    ]
    riff_b = [
        (0.0, "shamisen", "D3", 0.94, 0.35), (0.75, "shamisen", "A3", 0.90, 0.35),
        (1.5, "shamisen", "Bb3", 0.92, 0.35), (2.0, "shamisen_slap", "D3", 0.82, 0.18),
        (2.25, "shamisen", "A3", 0.90, 0.35), (3.0, "shamisen", "F3", 0.88, 0.35),
        (3.5, "shamisen", "E3", 0.88, 0.35),
    ]
    for bar in range(16):
        if bar in (12, 13):
            continue
        b = bar * 4.0
        riff = riff_b if bar % 4 in (1, 3) else riff_a
        for off, inst, note, vel, dur in riff:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.5))

    s4: list[NoteEvent] = []
    _emit_motif(s4, 0, HIRA_HIGH_CALL, "shamisen", vel_scale=1.04, dur_scale=0.80)
    _emit_motif(s4, 1, HIRA_COMBAT_DRIVE, "shamisen", vel_scale=1.02, dur_scale=0.80)
    _emit_motif(s4, 4, HIRA_HIGH_CALL, "shamisen", vel_scale=1.06, dur_scale=0.80)
    _emit_motif(s4, 5, HIRA_CADENCE, "shamisen", vel_scale=1.04, dur_scale=0.80)
    for off, note, vel in [
        (0.0, "D5", 0.96), (0.25, "Bb4", 0.86), (0.5, "A4", 0.90), (0.75, "F4", 0.86),
        (1.0, "A4", 0.92), (1.5, "Bb4", 0.92), (2.0, "D5", 0.96), (2.5, "A4", 0.88),
        (3.0, "F4", 0.88), (3.25, "E4", 0.90), (3.5, "D4", 0.94),
    ]:
        s4.append(NoteEvent(8 * 4.0 + off, "shamisen", note, velocity=vel, duration_beats=0.28, humanize_ms=1.5))
    _emit_motif(s4, 10, HIRA_HIGH_CALL, "shamisen", vel_scale=1.06, dur_scale=0.78)
    _emit_motif(s4, 12, HIRA_HOOK_A, "shamisen", vel_scale=0.76, dur_scale=1.05)
    _emit_motif(s4, 14, HIRA_HIGH_CALL, "shamisen", vel_scale=1.08, dur_scale=0.78)
    _emit_motif(s4, 15, HIRA_CADENCE, "shamisen", vel_scale=1.08, dur_scale=0.78)

    s5: list[NoteEvent] = []
    s5.append(NoteEvent(0.0, "bowl_drone", "D4", velocity=0.62, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(32.0, "bowl_drone", "A4", velocity=0.66, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(48.0, "bowl_drone", "D4", velocity=0.72, duration_beats=15.0, humanize_ms=3.0))
    for bar in (0, 2, 4, 6, 8, 10, 14, 15):
        s5.append(NoteEvent(bar * 4.0, "odaiko_flam", "A1", velocity=0.98, duration_beats=1.8, humanize_ms=1.0))
    for beat, note, vel, dur in [
        (0.0, "D4", 0.76, 3.6),
        (16.0, "Bb3", 0.76, 2.2),
        (18.5, "A3", 0.78, 2.6),
        (32.0, "A4", 0.80, 3.6),
        (48.0, "Bb4", 0.80, 2.2),
        (50.5, "A4", 0.78, 3.4),
        (56.0, "F4", 0.76, 2.2),
        (58.5, "D4", 0.82, 3.8),
    ]:
        s5.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    return TrackSpec(
        track_id="boss_battle",
        out_subdir="boss",
        bpm=114.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[
            StemSpec("stem_01_boss_foundation", s1, reverb_wet=0.16, gain_db=0.5),
            StemSpec("stem_02_boss_shime_rim", s2, reverb_wet=0.14, gain_db=-2.0),
            StemSpec("stem_03_boss_shamisen_drive", s3, reverb_wet=0.16, gain_db=-0.5),
            StemSpec("stem_04_boss_shamisen_duel", s4, reverb_wet=0.18, gain_db=0.0),
            StemSpec("stem_05_boss_climax", s5, reverb_wet=0.28, gain_db=-1.5),
        ],
    )


# ===========================================================================
# 5. V2 DEATH REQUIEM (74 BPM, 8 bars — solemn Hirajoshi A->D->Bb->A elegy)
# ===========================================================================
def build_v2_death_requiem() -> TrackSpec:
    events: list[NoteEvent] = []
    events.append(NoteEvent(0.0, "odaiko", "A1", velocity=0.92, duration_beats=3.5, humanize_ms=1.5))
    events.append(NoteEvent(0.0, "singing_bowl", "D4", velocity=0.82, duration_beats=10.0, humanize_ms=2.0))
    events.append(NoteEvent(2.0, "bowl_drone", "D4", velocity=0.58, duration_beats=20.0, humanize_ms=4.0))
    events.append(NoteEvent(1.0, "wind_bed", "D4", velocity=0.72, duration_beats=24.0, humanize_ms=4.0))

    # Slow, bare extracted Opening Hook (A3 -> D4 -> Bb3 -> A3) on warm low Shakuhachi
    events.append(NoteEvent(4.0, "shakuhachi", "A3", velocity=0.70, duration_beats=2.0, humanize_ms=3.0))
    events.append(NoteEvent(6.0, "shakuhachi", "D4", velocity=0.74, duration_beats=2.2, humanize_ms=3.0))
    events.append(NoteEvent(8.5, "shakuhachi", "Bb3", velocity=0.70, duration_beats=2.0, humanize_ms=3.0))
    events.append(NoteEvent(10.5, "shakuhachi", "A3", velocity=0.72, duration_beats=3.0, humanize_ms=3.0))

    events.append(NoteEvent(12.0, "odaiko", "A1", velocity=0.58, duration_beats=3.0, humanize_ms=2.0))
    events.append(NoteEvent(13.5, "koshi_chime", "A4", velocity=0.50, duration_beats=4.0, humanize_ms=3.0))

    # Slow closing Hirajoshi cadence (F4 -> E4 -> D4) resolving to stillness
    events.append(NoteEvent(16.0, "shakuhachi", "F4", velocity=0.68, duration_beats=2.2, humanize_ms=3.0))
    events.append(NoteEvent(18.5, "shakuhachi", "E4", velocity=0.66, duration_beats=2.2, humanize_ms=3.0))
    events.append(NoteEvent(21.0, "shakuhachi", "D4", velocity=0.68, duration_beats=4.5, humanize_ms=3.0))
    events.append(NoteEvent(21.0, "shamisen", "D3", velocity=0.58, duration_beats=3.0, humanize_ms=3.0))
    events.append(NoteEvent(22.5, "koshi_chime", "D5", velocity=0.46, duration_beats=4.5, humanize_ms=3.0))
    events.append(NoteEvent(24.0, "singing_bowl", "D4", velocity=0.48, duration_beats=7.0, humanize_ms=3.0))

    return TrackSpec(
        track_id="death_requiem",
        out_subdir="death",
        bpm=74.0,
        bars=8,
        loop=False,
        use_temple_ir=True,
        stems=[StemSpec("death_requiem", events, reverb_wet=0.34, reverb_decay=0.70, gain_db=0.0, carve_melee_pocket=False)],
    )


def build_all_v2_tracks() -> list[TrackSpec]:
    return [
        build_v2_main_theme(),
        build_v2_exploration(),
        build_v2_combat(),
        build_v2_boss(),
        build_v2_death_requiem(),
    ]

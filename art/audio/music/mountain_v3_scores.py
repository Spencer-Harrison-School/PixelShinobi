"""Set 3 Soundtrack Suite (v3): Tranquil Mountain Rain Drum, Flute & Taiko.

Musical identity:
  - Scale: D Minor Pentatonic / D Yo-Min'yo (D - F - G - A - C, with gentle E passing color),
    harmonizing cleanly with the game's weave sign notes (D4, F4, G4, A4).
  - Calm / Exploration / Main Theme / Death Requiem: ZERO shamisen plucks. Built purely from
    warm physical-modeled steel-tongue rain drum, gentle mountain rain ambience (RAIN_LOOP.wav),
    soft breathy shakuhachi flute, meditative taiko heartbeats, singing bowl, and water chimes.
  - Combat Escalation (`shibuki_combat` and `boss_battle`):
      * Stem 1 (Calm / always on): Rain ambience + hypnotic rain drum + soft meditative taiko (no shamisen)
      * Stem 2 (Alert / flow):     Warm lyrical shakuhachi flute + grounded martial taiko/fuchi (no shamisen)
      * Stem 3 (Combat):           Introduces rhythmic Tsugaru shamisen chops locked to the rain-drum pocket
      * Stem 4 (High combat):      Expressive shamisen lead melody + tighter shime drive
      * Stem 5 (Climax / infusion): Deep O-daiko flams + soaring high shakuhachi + Koshi water chimes

Set 1 (`soundtrack_scores.py`) and Set 2 (`hirajoshi_scores.py`) remain untouched.
"""
from __future__ import annotations

from daw_engine import NoteEvent
from soundtrack_scores import StemSpec, TrackSpec

# ---------------------------------------------------------------------------
# Rain Drum Patterns (warm steel-tongue lotus drum arpeggios in D minor pentatonic)
# Tuple format: (beat_offset, pitch_name, velocity, duration_beats)
# ---------------------------------------------------------------------------
RAIN_CELL_D = [
    (0.0, "D3", 0.72, 2.0),
    (0.5, "A3", 0.56, 1.5),
    (1.5, "F4", 0.64, 1.8),
    (2.0, "D4", 0.68, 1.8),
    (2.5, "G4", 0.60, 1.6),
    (3.0, "A3", 0.58, 1.5),
    (3.5, "F4", 0.54, 1.6),
]

RAIN_CELL_C = [
    (0.0, "C3", 0.68, 2.0),
    (0.5, "G3", 0.56, 1.5),
    (1.5, "E4", 0.60, 1.8),
    (2.0, "D4", 0.66, 1.8),
    (2.5, "A4", 0.62, 1.8),
    (3.0, "G4", 0.56, 1.5),
    (3.5, "F4", 0.54, 1.6),
]

RAIN_CELL_F = [
    (0.0, "F3", 0.70, 2.0),
    (0.5, "C4", 0.58, 1.5),
    (1.5, "G4", 0.62, 1.8),
    (2.0, "F4", 0.66, 1.8),
    (2.5, "D4", 0.62, 1.8),
    (3.0, "A3", 0.58, 1.5),
    (3.5, "D4", 0.54, 1.6),
]

RAIN_CELL_SPARSE = [
    (0.0, "D3", 0.64, 2.5),
    (1.5, "A3", 0.52, 2.0),
    (2.5, "D4", 0.58, 2.2),
    (3.5, "F4", 0.48, 2.0),
]

RAIN_CELL_COMBAT_A = [
    (0.0, "D3", 0.74, 1.5),
    (0.5, "A3", 0.58, 1.2),
    (1.0, "D4", 0.64, 1.4),
    (1.5, "F4", 0.66, 1.4),
    (2.0, "A3", 0.60, 1.2),
    (2.5, "G4", 0.66, 1.4),
    (3.0, "F4", 0.60, 1.2),
    (3.5, "D4", 0.56, 1.2),
]

RAIN_CELL_COMBAT_B = [
    (0.0, "C3", 0.72, 1.5),
    (0.5, "G3", 0.56, 1.2),
    (1.0, "C4", 0.62, 1.4),
    (1.5, "G4", 0.66, 1.4),
    (2.0, "F4", 0.64, 1.4),
    (2.5, "A4", 0.68, 1.5),
    (3.0, "G4", 0.60, 1.2),
    (3.5, "F4", 0.58, 1.2),
]

# ---------------------------------------------------------------------------
# Tranquil Mountain Flute Phrases (long, breathy, unhurried eastern lines)
# Tuple format: (beat_from_section_start, pitch_name, velocity, duration_beats)
# ---------------------------------------------------------------------------
FLUTE_CALL = [
    (0.0, "A4", 0.68, 2.4),
    (2.5, "G4", 0.62, 1.4),
    (4.0, "F4", 0.66, 2.2),
    (6.5, "D4", 0.70, 3.0),
]

FLUTE_ANSWER = [
    (0.0, "C4", 0.60, 1.4),
    (1.5, "D4", 0.66, 1.8),
    (3.5, "F4", 0.66, 1.4),
    (5.0, "G4", 0.68, 1.8),
    (7.0, "A4", 0.72, 3.2),
]

FLUTE_RIDGE_HIGH = [
    (0.0, "D5", 0.72, 2.2),
    (2.5, "C5", 0.66, 1.5),
    (4.0, "A4", 0.70, 2.2),
    (6.5, "G4", 0.66, 1.5),
    (8.0, "F4", 0.68, 1.8),
    (10.0, "A4", 0.70, 2.6),
    (13.0, "G4", 0.64, 1.4),
    (14.5, "F4", 0.64, 1.5),
]

FLUTE_STILLNESS = [
    (0.0, "G4", 0.64, 1.8),
    (2.0, "F4", 0.62, 1.8),
    (4.0, "E4", 0.58, 1.8),
    (6.0, "D4", 0.66, 4.4),
]

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
def _add_rain_bed(events: list[NoteEvent], total_bars: int, velocity: float = 0.72, step_bars: int = 4) -> None:
    """Overlap 13.2 s RAIN_LOOP.wav clips smoothly across the entire loop so rain never drops out."""
    step_beats = step_bars * 4.0
    dur_beats = step_beats + 2.0
    for bar in range(0, total_bars, step_bars):
        events.append(
            NoteEvent(bar * 4.0, "rain_bed", "D4", velocity=velocity, duration_beats=dur_beats, humanize_ms=3.0)
        )


def _emit_rain_drum(
    events: list[NoteEvent],
    bar: int,
    cell: list[tuple[float, str, float, float]],
    vel_scale: float = 1.0,
) -> None:
    base = bar * 4.0
    for off, note, vel, dur in cell:
        events.append(
            NoteEvent(base + off, "rain_drum", note, velocity=min(1.0, vel * vel_scale), duration_beats=dur, humanize_ms=4.5)
        )


def _emit_flute(
    events: list[NoteEvent],
    start_bar: int,
    phrase: list[tuple[float, str, float, float]],
    instrument: str = "flute_calm",
    vel_scale: float = 1.0,
) -> None:
    base = start_bar * 4.0
    for off, note, vel, dur in phrase:
        events.append(
            NoteEvent(base + off, instrument, note, velocity=min(1.0, vel * vel_scale), duration_beats=dur, humanize_ms=3.0)
        )


def _add_meditative_taiko_bar(
    events: list[NoteEvent],
    bar: int,
    intensity: str = "calm",
) -> None:
    """Grounded, breathing mountain taiko pulse (never rushed or cluttered)."""
    b = bar * 4.0
    if intensity == "whisper":
        events.append(NoteEvent(b + 0.0, "odaiko", "D2", velocity=0.44, duration_beats=2.5, humanize_ms=3.0))
        if bar % 2 == 1:
            events.append(NoteEvent(b + 2.5, "nagado", "D2", velocity=0.34, duration_beats=1.2, humanize_ms=3.0))
        return

    if intensity == "calm":
        events.append(NoteEvent(b + 0.0, "odaiko", "D2", velocity=0.58 if bar % 2 == 0 else 0.50, duration_beats=2.2, humanize_ms=2.5))
        events.append(NoteEvent(b + 2.0, "nagado", "D2", velocity=0.44, duration_beats=1.0, humanize_ms=2.5))
        events.append(NoteEvent(b + 3.5, "nagado", "D2", velocity=0.38, duration_beats=0.8, humanize_ms=2.5))
        if bar % 2 == 1:
            events.append(NoteEvent(b + 1.0, "fuchi", "C5", velocity=0.32, duration_beats=0.2, humanize_ms=2.0))
            events.append(NoteEvent(b + 3.0, "fuchi", "D5", velocity=0.36, duration_beats=0.2, humanize_ms=2.0))
        return

    # "focused" — grounded eastern martial arts cadence (still spacious and controlled)
    events.append(NoteEvent(b + 0.0, "odaiko", "D2", velocity=0.74 if bar % 2 == 0 else 0.66, duration_beats=1.8, humanize_ms=2.0))
    events.append(NoteEvent(b + 1.5, "nagado", "D2", velocity=0.54, duration_beats=0.9, humanize_ms=2.0))
    events.append(NoteEvent(b + 2.5, "odaiko", "D2", velocity=0.60, duration_beats=1.2, humanize_ms=2.0))
    events.append(NoteEvent(b + 3.5, "nagado", "D2", velocity=0.50, duration_beats=0.8, humanize_ms=2.0))
    events.append(NoteEvent(b + 1.0, "fuchi", "C5", velocity=0.44, duration_beats=0.2, humanize_ms=1.8))
    events.append(NoteEvent(b + 3.0, "fuchi", "D5", velocity=0.48, duration_beats=0.2, humanize_ms=1.8))


# ===========================================================================
# 1. V3 MAIN THEME — "Mist on the Ridge" (84 BPM, 16 bars, ZERO shamisen)
# ===========================================================================
def build_v3_main_theme() -> TrackSpec:
    events: list[NoteEvent] = []
    _add_rain_bed(events, total_bars=16, velocity=0.76, step_bars=4)

    # Gentle mountain wind and temple singing bowl framing the 16-bar arc
    events.append(NoteEvent(0.0, "wind_bed", "D4", velocity=0.46, duration_beats=20.0, humanize_ms=4.0))
    events.append(NoteEvent(44.0, "wind_bed", "D4", velocity=0.48, duration_beats=20.0, humanize_ms=4.0))
    for bar, vel in [(0, 0.56), (8, 0.58), (12, 0.48)]:
        events.append(NoteEvent(bar * 4.0, "singing_bowl", "D4", velocity=vel, duration_beats=7.5, humanize_ms=3.0))
    events.append(NoteEvent(0.0, "bowl_drone", "D4", velocity=0.36, duration_beats=16.0, humanize_ms=4.0))
    events.append(NoteEvent(32.0, "bowl_drone", "A4", velocity=0.38, duration_beats=16.0, humanize_ms=4.0))

    # Subtle water chime glints on phrase turns
    for bar, note in [(0, "D5"), (4, "A4"), (8, "D5"), (12, "A4"), (14, "D5")]:
        events.append(NoteEvent(bar * 4.0, "koshi_soft", note, velocity=0.52, duration_beats=3.5, humanize_ms=3.0))

    # Bars 0-3: Rain + solo rain drum awakening + distant whisper taiko
    for bar in range(0, 4):
        cell = RAIN_CELL_SPARSE if bar < 2 else (RAIN_CELL_D if bar == 2 else RAIN_CELL_C)
        _emit_rain_drum(events, bar, cell, vel_scale=0.88 if bar < 2 else 0.96)
        _add_meditative_taiko_bar(events, bar, intensity="whisper")

    # Bars 4-7: Warm mountain shakuhachi enters over flowing rain drum + calm taiko
    for bar, cell in [(4, RAIN_CELL_D), (5, RAIN_CELL_F), (6, RAIN_CELL_C), (7, RAIN_CELL_D)]:
        _emit_rain_drum(events, bar, cell, vel_scale=1.0)
        _add_meditative_taiko_bar(events, bar, intensity="calm")
    _emit_flute(events, 4, FLUTE_CALL, vel_scale=0.96)
    _emit_flute(events, 6, FLUTE_ANSWER, vel_scale=0.96)

    # Bars 8-11: Centered martial-arts flow — soaring flute + grounded taiko + rolling rain drum
    for bar, cell in [(8, RAIN_CELL_D), (9, RAIN_CELL_C), (10, RAIN_CELL_F), (11, RAIN_CELL_D)]:
        _emit_rain_drum(events, bar, cell, vel_scale=1.04)
        _add_meditative_taiko_bar(events, bar, intensity="focused")
    _emit_flute(events, 8, FLUTE_RIDGE_HIGH, vel_scale=1.0)

    # Bars 12-15: Peaceful ma exhale — taiko drops back to whisper, flute settles onto D4 in the rain
    for bar, cell in [(12, RAIN_CELL_F), (13, RAIN_CELL_C), (14, RAIN_CELL_SPARSE), (15, RAIN_CELL_SPARSE)]:
        _emit_rain_drum(events, bar, cell, vel_scale=0.86 if bar < 14 else 0.74)
        if bar in (12, 14):
            _add_meditative_taiko_bar(events, bar, intensity="whisper")
    _emit_flute(events, 12, FLUTE_STILLNESS, vel_scale=0.90)

    return TrackSpec(
        track_id="main_theme",
        out_subdir="main_theme",
        bpm=84.0,
        bars=16,
        loop=True,
        use_temple_ir=True,
        stems=[StemSpec("main_theme", events, reverb_wet=0.28, reverb_decay=0.62, gain_db=0.5, carve_melee_pocket=False)],
    )


# ===========================================================================
# 2. V3 EXPLORATION — "Temple Courtyard Rain" (86 BPM, 16 bars, 2 stems, ZERO shamisen)
# ===========================================================================
def build_v3_exploration() -> TrackSpec:
    # Stem 1: Rain bed + hypnotic rain drum + calm meditative taiko heartbeat
    s1: list[NoteEvent] = []
    _add_rain_bed(s1, total_bars=16, velocity=0.72, step_bars=4)
    prog = [
        RAIN_CELL_D, RAIN_CELL_D, RAIN_CELL_C, RAIN_CELL_F,
        RAIN_CELL_D, RAIN_CELL_F, RAIN_CELL_C, RAIN_CELL_SPARSE,
        RAIN_CELL_D, RAIN_CELL_C, RAIN_CELL_F, RAIN_CELL_D,
        RAIN_CELL_F, RAIN_CELL_C, RAIN_CELL_SPARSE, RAIN_CELL_SPARSE,
    ]
    for bar, cell in enumerate(prog):
        _emit_rain_drum(s1, bar, cell, vel_scale=0.94)
        _add_meditative_taiko_bar(s1, bar, intensity="whisper" if bar in (7, 14, 15) else "calm")

    # Stem 2: Spacious flute breath + water chimes + singing bowl (with generous ma rests)
    s2: list[NoteEvent] = []
    _emit_flute(s2, 1, FLUTE_CALL, vel_scale=0.88)
    # Bars 4-5: silent ma so rain drum & taiko breathe
    _emit_flute(s2, 6, FLUTE_ANSWER, vel_scale=0.88)
    # Bars 9-10: silent ma
    _emit_flute(s2, 11, FLUTE_STILLNESS, vel_scale=0.86)
    for bar, note in [(0, "D5"), (4, "A4"), (8, "D5"), (12, "A4")]:
        s2.append(NoteEvent(bar * 4.0, "koshi_soft", note, velocity=0.48, duration_beats=3.5, humanize_ms=3.0))
    for bar in (0, 8):
        s2.append(NoteEvent(bar * 4.0, "singing_bowl", "D4", velocity=0.46, duration_beats=7.0, humanize_ms=3.0))

    return TrackSpec(
        track_id="exploration_stripped",
        out_subdir="exploration",
        bpm=86.0,
        bars=16,
        loop=True,
        use_temple_ir=True,
        stems=[
            StemSpec("stem_01_base_beat", s1, reverb_wet=0.22, gain_db=0.5, carve_melee_pocket=True),
            StemSpec("stem_02_motif_echo", s2, reverb_wet=0.30, gain_db=-0.5, carve_melee_pocket=True),
        ],
    )


# ===========================================================================
# 3. V3 COMBAT — "Mountain Rain -> Shinobi Clash" (94 BPM, 16 bars, 5 adaptive stems)
#    Stems 1-2: ZERO shamisen (calm tranquil rain drum, flute, rain & taiko)
#    Stems 3-4: Combat introduces Tsugaru shamisen chops & lead!
# ===========================================================================
def build_v3_combat() -> TrackSpec:
    # Stem 1 (Calm / always on): Rain + tranquil rain drum + deep meditative taiko (NO SHAMISEN)
    s1: list[NoteEvent] = []
    _add_rain_bed(s1, total_bars=16, velocity=0.68, step_bars=4)
    for bar in range(16):
        cell = RAIN_CELL_COMBAT_B if bar % 4 in (2, 3) else RAIN_CELL_COMBAT_A
        if bar == 15:
            cell = RAIN_CELL_SPARSE
        _emit_rain_drum(s1, bar, cell, vel_scale=0.96)
        _add_meditative_taiko_bar(s1, bar, intensity="calm" if bar in (7, 15) else "focused")
        if bar in (0, 8):
            s1.append(NoteEvent(bar * 4.0, "singing_bowl", "D4", velocity=0.48, duration_beats=6.5, humanize_ms=3.0))

    # Stem 2 (Early engagement / flow): Warm mountain flute + subtle shime martial pulse (NO SHAMISEN)
    s2: list[NoteEvent] = []
    _emit_flute(s2, 0, FLUTE_CALL, vel_scale=0.94)
    _emit_flute(s2, 4, FLUTE_ANSWER, vel_scale=0.94)
    _emit_flute(s2, 8, FLUTE_RIDGE_HIGH, vel_scale=0.98)
    _emit_flute(s2, 13, FLUTE_STILLNESS, vel_scale=0.92)
    for bar in range(16):
        b = bar * 4.0
        if bar == 11:
            # Brief ma breath before bar 12 return
            s2.append(NoteEvent(b + 3.0, "shime", "A3", velocity=0.54, duration_beats=0.22, humanize_ms=1.5))
            s2.append(NoteEvent(b + 3.5, "shime", "A3", velocity=0.62, duration_beats=0.22, humanize_ms=1.5))
            continue
        if bar in (7, 15):
            for step in range(6):
                s2.append(NoteEvent(b + 2.5 + step * 0.25, "shime", "A3", velocity=0.40 + 0.06 * step, duration_beats=0.20, humanize_ms=1.5))
            continue
        for off, vel in [(0.0, 0.56), (1.5, 0.50), (2.0, 0.60), (2.5, 0.54), (3.5, 0.48)]:
            s2.append(NoteEvent(b + off, "shime", "A3", velocity=vel, duration_beats=0.24, humanize_ms=1.8))

    # Stem 3 (Combat engages): SHAMISEN ENTERS — crisp D Minor Pentatonic chops locked to the 94 BPM pocket!
    s3: list[NoteEvent] = []
    chop_d = [
        (0.0, "shamisen", "D3", 0.88, 0.45),
        (0.5, "shamisen", "D3", 0.64, 0.35),
        (1.0, "shamisen_slap", "D3", 0.64, 0.20),
        (1.5, "shamisen", "F3", 0.82, 0.45),
        (2.0, "shamisen", "G3", 0.84, 0.45),
        (2.5, "shamisen", "A3", 0.86, 0.45),
        (3.0, "shamisen_slap", "D3", 0.66, 0.20),
        (3.5, "shamisen", "F3", 0.78, 0.40),
    ]
    chop_c = [
        (0.0, "shamisen", "C3", 0.86, 0.45),
        (0.5, "shamisen", "G3", 0.74, 0.40),
        (1.0, "shamisen_slap", "D3", 0.66, 0.20),
        (1.5, "shamisen", "A3", 0.84, 0.45),
        (2.0, "shamisen", "G3", 0.82, 0.45),
        (2.5, "shamisen", "F3", 0.82, 0.45),
        (3.0, "shamisen_slap", "D3", 0.68, 0.20),
        (3.5, "shamisen", "D3", 0.80, 0.40),
    ]
    for bar in range(16):
        b = bar * 4.0
        if bar in (7, 15):
            for off, inst, note, vel, dur in chop_d[:4]:
                s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.8))
            continue
        pattern = chop_c if bar % 4 in (2, 3) else chop_d
        for off, inst, note, vel, dur in pattern:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.8))

    # Stem 4 (High combat momentum): Shamisen melodic lead answering the mountain flute + tight shime rim accents
    s4: list[NoteEvent] = []
    lead_phrases = [
        # Bar 0-1: Bold D minor pentatonic call answering the flute
        (0, [(0.0, "D4", 0.92, 0.50), (0.5, "F4", 0.84, 0.50), (1.0, "G4", 0.88, 0.50), (1.5, "A4", 0.94, 0.95),
             (2.5, "G4", 0.84, 0.50), (3.0, "F4", 0.86, 0.90)]),
        (2, [(0.0, "C4", 0.86, 0.50), (0.5, "D4", 0.90, 0.50), (1.5, "F4", 0.88, 0.50), (2.0, "G4", 0.90, 0.50),
             (2.5, "A4", 0.94, 1.30)]),
        (4, [(0.0, "A4", 0.92, 0.50), (0.5, "G4", 0.86, 0.50), (1.0, "F4", 0.88, 0.50), (1.5, "D4", 0.90, 0.90),
             (2.5, "F4", 0.84, 0.50), (3.0, "G4", 0.88, 0.90)]),
        # Bar 8: Virtuosic pentatonic 16th-note flurry out of the bar 7 turn
        (8, [(0.0, "D5", 0.96, 0.45), (0.5, "C5", 0.88, 0.24), (0.75, "A4", 0.90, 0.24),
             (1.0, "C5", 0.90, 0.24), (1.25, "A4", 0.86, 0.24), (1.5, "G4", 0.90, 0.45),
             (2.0, "A4", 0.94, 0.45), (2.5, "G4", 0.86, 0.45), (3.0, "F4", 0.88, 0.45), (3.5, "D4", 0.92, 0.45)]),
        (10, [(0.0, "F4", 0.90, 0.50), (0.5, "G4", 0.88, 0.50), (1.0, "A4", 0.94, 0.95),
              (2.0, "C5", 0.92, 0.50), (2.5, "A4", 0.90, 0.95), (3.5, "G4", 0.84, 0.45)]),
        (12, [(0.0, "D5", 0.96, 0.70), (1.0, "C5", 0.90, 0.50), (1.5, "A4", 0.92, 0.50),
              (2.0, "G4", 0.88, 0.50), (2.5, "F4", 0.90, 0.90), (3.5, "E4", 0.84, 0.45)]),
        (14, [(0.0, "G4", 0.90, 0.50), (0.5, "F4", 0.88, 0.50), (1.0, "D4", 0.92, 0.95),
              (2.0, "C4", 0.86, 0.50), (2.5, "D4", 0.94, 1.40)]),
    ]
    for bar, notes in lead_phrases:
        b = bar * 4.0
        for off, note, vel, dur in notes:
            s4.append(NoteEvent(b + off, "shamisen", note, velocity=vel, duration_beats=dur, humanize_ms=1.6))

    # Stem 5 (Climax / infusion): Thunderous O-daiko flams + soaring high shakuhachi + water chimes
    s5: list[NoteEvent] = []
    for bar in (0, 4, 8, 12):
        b = bar * 4.0
        s5.append(NoteEvent(b + 0.0, "odaiko_flam", "A1", velocity=0.94, duration_beats=2.0, humanize_ms=1.2))
        s5.append(NoteEvent(b + 3.5, "odaiko", "A1", velocity=0.72, duration_beats=0.8, humanize_ms=1.5))
    s5.append(NoteEvent(15 * 4.0 + 2.0, "odaiko", "A1", velocity=0.82, duration_beats=0.8, humanize_ms=1.2))
    s5.append(NoteEvent(15 * 4.0 + 3.0, "odaiko_flam", "A1", velocity=0.92, duration_beats=1.0, humanize_ms=1.2))
    for bar, note in [(0, "D5"), (8, "A4")]:
        s5.append(NoteEvent(bar * 4.0, "koshi_chime", note, velocity=0.50, duration_beats=3.5, humanize_ms=2.0))
    for beat, note, vel, dur in [
        (0.0, "A4", 0.72, 3.6),
        (16.0, "C5", 0.74, 2.4),
        (18.5, "A4", 0.72, 2.6),
        (32.0, "D5", 0.76, 3.8),
        (36.0, "C5", 0.72, 3.2),
        (48.0, "A4", 0.74, 2.8),
        (51.0, "G4", 0.70, 2.2),
        (54.0, "F4", 0.72, 2.2),
        (56.5, "D4", 0.76, 3.8),
    ]:
        s5.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    return TrackSpec(
        track_id="shibuki_combat",
        out_subdir="shibuki",
        bpm=94.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[
            StemSpec("stem_01_ma", s1, reverb_wet=0.20, gain_db=0.5),
            StemSpec("stem_02_shime_drive", s2, reverb_wet=0.22, gain_db=-0.5),
            StemSpec("stem_03_shamisen_chops", s3, reverb_wet=0.16, gain_db=-1.5),
            StemSpec("stem_04_shamisen_solo", s4, reverb_wet=0.18, gain_db=-0.5),
            StemSpec("stem_05_odaiko_shakuhachi", s5, reverb_wet=0.28, gain_db=-1.0),
        ],
    )


# ===========================================================================
# 4. V3 BOSS BATTLE — "Storm Over the Peak" (102 BPM, 16 bars, 5 stems)
#    Stems 1-2: Stormy mountain rain drum + urgent flute + heavy taiko (no shamisen)
#    Stems 3-4: Fierce shamisen combat riffs & duel
# ===========================================================================
def build_v3_boss() -> TrackSpec:
    # Stem 1: Mountain storm rain + driving rain drum + thunderous taiko (no shamisen)
    s1: list[NoteEvent] = []
    _add_rain_bed(s1, total_bars=16, velocity=0.72, step_bars=4)
    for bar in range(16):
        b = bar * 4.0
        cell = RAIN_CELL_COMBAT_B if bar % 4 in (2, 3) else RAIN_CELL_COMBAT_A
        _emit_rain_drum(s1, bar, cell, vel_scale=0.95)
        if bar in (12, 13):
            if bar == 12:
                s1.append(NoteEvent(b + 0.0, "odaiko_flam", "A1", velocity=0.94, duration_beats=2.4, humanize_ms=1.2))
                s1.append(NoteEvent(b + 0.0, "singing_bowl", "D4", velocity=0.72, duration_beats=7.0, humanize_ms=2.0))
            s1.append(NoteEvent(b + 2.0, "fuchi", "C5", velocity=0.52, duration_beats=0.2, humanize_ms=1.5))
            s1.append(NoteEvent(b + 3.0, "fuchi", "D5", velocity=0.62, duration_beats=0.2, humanize_ms=1.5))
            continue
        s1.append(NoteEvent(b + 0.0, "odaiko_flam" if bar % 4 == 0 else "odaiko", "A1", velocity=0.90, duration_beats=1.5, humanize_ms=1.2))
        s1.append(NoteEvent(b + 1.5, "nagado", "D2", velocity=0.74, duration_beats=0.8, humanize_ms=1.5))
        s1.append(NoteEvent(b + 2.25, "odaiko", "A1", velocity=0.80, duration_beats=1.0, humanize_ms=1.5))
        s1.append(NoteEvent(b + 3.0, "nagado", "D2", velocity=0.72, duration_beats=0.6, humanize_ms=1.5))

    # Stem 2: Urgent flute motif + shime & rimshots (no shamisen)
    s2: list[NoteEvent] = []
    _emit_flute(s2, 0, FLUTE_CALL, instrument="shakuhachi", vel_scale=0.96)
    _emit_flute(s2, 4, FLUTE_ANSWER, instrument="shakuhachi", vel_scale=0.96)
    _emit_flute(s2, 8, FLUTE_RIDGE_HIGH, instrument="shakuhachi", vel_scale=1.0)
    for bar in range(16):
        b = bar * 4.0
        if bar == 12:
            continue
        if bar in (7, 13, 15):
            s2.append(NoteEvent(b + 0.0, "odaiko_buzz", "A1", velocity=0.80, duration_beats=1.5, humanize_ms=1.2))
            for step in range(8):
                s2.append(NoteEvent(b + 2.0 + step * 0.25, "shime_rimshot" if step >= 4 else "shime", "A3", velocity=0.48 + 0.06 * step, duration_beats=0.20, humanize_ms=1.2))
            continue
        for off, inst, vel in [
            (0.0, "shime", 0.76), (0.75, "shime_rimshot", 0.68), (1.5, "shime", 0.72),
            (2.25, "shime_rimshot", 0.78), (3.0, "shime", 0.68), (3.5, "shime_rimshot", 0.78),
        ]:
            s2.append(NoteEvent(b + off, inst, "A3", velocity=vel, duration_beats=0.22, humanize_ms=1.5))

    # Stem 3: Fierce D Minor Pentatonic shamisen drive
    s3: list[NoteEvent] = []
    riff_a = [
        (0.0, "shamisen", "D3", 0.92, 0.35), (0.5, "shamisen_slap", "D3", 0.72, 0.18),
        (0.75, "shamisen", "F3", 0.88, 0.35), (1.5, "shamisen", "G3", 0.88, 0.35),
        (2.0, "shamisen_slap", "D3", 0.76, 0.18), (2.25, "shamisen", "A3", 0.92, 0.45),
        (3.0, "shamisen", "G3", 0.88, 0.35), (3.5, "shamisen", "F3", 0.86, 0.35),
    ]
    riff_b = [
        (0.0, "shamisen", "C3", 0.90, 0.35), (0.75, "shamisen", "G3", 0.88, 0.35),
        (1.5, "shamisen", "A3", 0.92, 0.35), (2.0, "shamisen_slap", "D3", 0.78, 0.18),
        (2.25, "shamisen", "C4", 0.92, 0.45), (3.0, "shamisen", "A3", 0.88, 0.35),
        (3.5, "shamisen", "G3", 0.86, 0.35),
    ]
    for bar in range(16):
        if bar in (12, 13):
            continue
        b = bar * 4.0
        riff = riff_b if bar % 4 in (2, 3) else riff_a
        for off, inst, note, vel, dur in riff:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.5))

    # Stem 4: Shamisen boss duel lead
    s4: list[NoteEvent] = []
    duel = [
        (0, [(0.0, "D4", 0.94, 0.40), (0.75, "F4", 0.88, 0.40), (1.5, "G4", 0.92, 0.40), (2.25, "A4", 0.96, 0.80), (3.25, "G4", 0.88, 0.40)]),
        (2, [(0.0, "C5", 0.96, 0.45), (0.75, "A4", 0.90, 0.40), (1.5, "G4", 0.90, 0.40), (2.25, "F4", 0.92, 0.50), (3.0, "D4", 0.94, 0.80)]),
        (4, [(0.0, "A4", 0.94, 0.40), (0.5, "C5", 0.92, 0.40), (1.0, "D5", 0.98, 0.75), (2.0, "C5", 0.90, 0.45), (2.5, "A4", 0.92, 0.80)]),
        (8, [(0.0, "D5", 0.96, 0.30), (0.25, "C5", 0.86, 0.25), (0.5, "A4", 0.90, 0.25), (0.75, "G4", 0.86, 0.25),
             (1.0, "A4", 0.92, 0.40), (1.5, "C5", 0.94, 0.40), (2.0, "D5", 0.98, 0.45), (2.5, "C5", 0.90, 0.40),
             (3.0, "A4", 0.90, 0.35), (3.5, "G4", 0.92, 0.40)]),
        (10, [(0.0, "F4", 0.92, 0.40), (0.75, "G4", 0.90, 0.40), (1.5, "A4", 0.94, 0.75), (2.5, "C5", 0.94, 0.75)]),
        (14, [(0.0, "D5", 0.98, 0.45), (0.75, "C5", 0.92, 0.40), (1.5, "A4", 0.94, 0.45), (2.25, "G4", 0.92, 0.40),
              (3.0, "F4", 0.92, 0.40), (3.5, "D4", 0.96, 0.50)]),
    ]
    for bar, notes in duel:
        b = bar * 4.0
        for off, note, vel, dur in notes:
            s4.append(NoteEvent(b + off, "shamisen", note, velocity=vel, duration_beats=dur, humanize_ms=1.5))

    # Stem 5: Storm climax — O-daiko flams + singing bowl drone + soaring peak shakuhachi
    s5: list[NoteEvent] = []
    s5.append(NoteEvent(0.0, "bowl_drone", "D4", velocity=0.58, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(32.0, "bowl_drone", "A4", velocity=0.62, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(48.0, "bowl_drone", "D4", velocity=0.68, duration_beats=15.0, humanize_ms=3.0))
    for bar in (0, 2, 4, 6, 8, 10, 14, 15):
        s5.append(NoteEvent(bar * 4.0, "odaiko_flam", "A1", velocity=0.96, duration_beats=1.8, humanize_ms=1.0))
    for beat, note, vel, dur in [
        (0.0, "D5", 0.78, 3.6),
        (16.0, "C5", 0.76, 2.4),
        (18.5, "A4", 0.78, 2.8),
        (32.0, "D5", 0.80, 3.8),
        (48.0, "C5", 0.78, 2.4),
        (50.5, "A4", 0.78, 3.2),
        (56.0, "G4", 0.76, 2.2),
        (58.5, "D4", 0.82, 3.8),
    ]:
        s5.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    return TrackSpec(
        track_id="boss_battle",
        out_subdir="boss",
        bpm=102.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[
            StemSpec("stem_01_boss_foundation", s1, reverb_wet=0.20, gain_db=0.5),
            StemSpec("stem_02_boss_shime_rim", s2, reverb_wet=0.18, gain_db=-1.5),
            StemSpec("stem_03_boss_shamisen_drive", s3, reverb_wet=0.16, gain_db=-0.5),
            StemSpec("stem_04_boss_shamisen_duel", s4, reverb_wet=0.18, gain_db=0.0),
            StemSpec("stem_05_boss_climax", s5, reverb_wet=0.28, gain_db=-1.5),
        ],
    )


# ===========================================================================
# 5. V3 DEATH REQUIEM — "Still Rain" (70 BPM, 8 bars, non-looping, ZERO shamisen)
# ===========================================================================
def build_v3_death_requiem() -> TrackSpec:
    events: list[NoteEvent] = []
    # Continuous rainfall + mountain wind dissolving into stillness (12-beat overlaps at 70 BPM = 10.3 s)
    for beat in (0.0, 10.0, 20.0):
        events.append(NoteEvent(beat, "rain_bed", "D4", velocity=0.72, duration_beats=12.0, humanize_ms=3.0))
    events.append(NoteEvent(0.5, "wind_bed", "D4", velocity=0.58, duration_beats=26.0, humanize_ms=4.0))

    # Single solemn temple O-daiko toll + singing bowl resonance
    events.append(NoteEvent(0.0, "odaiko", "A1", velocity=0.86, duration_beats=3.5, humanize_ms=1.5))
    events.append(NoteEvent(0.0, "singing_bowl", "D4", velocity=0.78, duration_beats=10.0, humanize_ms=2.0))
    events.append(NoteEvent(2.0, "bowl_drone", "D4", velocity=0.50, duration_beats=20.0, humanize_ms=4.0))

    # Sparse falling rain-drum droplets (A4 -> G4 -> F4 -> D4 -> A3 -> D4)
    for beat, note, vel in [
        (2.0, "D4", 0.56), (4.0, "A4", 0.54), (7.0, "G4", 0.50),
        (10.0, "F4", 0.50), (13.0, "D4", 0.48), (16.5, "A3", 0.44),
        (20.0, "D4", 0.42), (24.0, "A3", 0.36),
    ]:
        events.append(NoteEvent(beat, "rain_drum", note, velocity=vel, duration_beats=3.0, humanize_ms=4.0))

    # Solitary grieving low mountain flute resolving to D4
    for beat, note, vel, dur in [
        (4.0, "A4", 0.66, 2.4),
        (7.0, "G4", 0.62, 2.2),
        (10.0, "F4", 0.64, 2.6),
        (13.5, "D4", 0.64, 3.2),
        (18.0, "C4", 0.56, 2.2),
        (21.0, "D4", 0.62, 5.2),
    ]:
        events.append(NoteEvent(beat, "flute_calm", note, velocity=vel, duration_beats=dur, humanize_ms=3.5))

    events.append(NoteEvent(12.0, "odaiko", "A1", velocity=0.52, duration_beats=3.0, humanize_ms=2.0))
    events.append(NoteEvent(14.0, "koshi_soft", "A4", velocity=0.46, duration_beats=4.0, humanize_ms=3.0))
    events.append(NoteEvent(22.5, "koshi_soft", "D5", velocity=0.42, duration_beats=4.5, humanize_ms=3.0))
    events.append(NoteEvent(24.0, "singing_bowl", "D4", velocity=0.44, duration_beats=7.0, humanize_ms=3.0))

    return TrackSpec(
        track_id="death_requiem",
        out_subdir="death",
        bpm=70.0,
        bars=8,
        loop=False,
        use_temple_ir=True,
        stems=[StemSpec("death_requiem", events, reverb_wet=0.36, reverb_decay=0.72, gain_db=0.0, carve_melee_pocket=False)],
    )


def build_all_v3_tracks() -> list[TrackSpec]:
    return [
        build_v3_main_theme(),
        build_v3_exploration(),
        build_v3_combat(),
        build_v3_boss(),
        build_v3_death_requiem(),
    ]

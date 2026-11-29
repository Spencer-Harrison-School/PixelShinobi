"""Cohesive Pixel Mages soundtrack suite: one Main Theme growing into 5 variations.

All five tracks share the exact same D Min'yo / In-sen "Shinobi Motif" AND lock
every instrument onto one unified 8th-note pocket (beats 0.0, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5)
so taiko, shime, shamisen, and sustained shakuhachi always hit tightly together:
  - Cell A (Call):     D -> F -> G -> A   (on 0.0, 1.5, 2.0, 3.0)
  - Cell B (Answer):   C -> A -> G -> F -> D (on 0.5, 1.0, 1.5, 2.5, 3.0)
  - Cell C (Shadow):   F -> Eb -> D       (on 0.0, 1.5, 2.5)
  - Base Groove DNA:   DON (0.0) -- ka (1.0) -- don (1.5) -- KA (2.0) -- DON (2.5) -- don (3.5)

Shakuhachi is strictly voiced in long, warm sustained tones (2.0 to 4.5 beats per note)
so it floats smoothly over the crisp rhythmic shamisen and taiko without ever sounding choppy.
"""
from __future__ import annotations

from dataclasses import dataclass

from daw_engine import NoteEvent

WEAVE_SIGN_NOTES = {
    "sign_up": "A4",
    "sign_right": "G4",
    "sign_down": "F4",
    "sign_left": "D4",
}

# ---------------------------------------------------------------------------
# Unified Main Motif — locked strictly to the shared 8th-note pocket
# Tuple format: (beat_offset, pitch_name, velocity, duration_beats)
# ---------------------------------------------------------------------------
MOTIF_CALL = [
    (0.0, "D4", 0.84, 1.25),
    (1.5, "F4", 0.80, 0.50),
    (2.0, "G4", 0.84, 0.90),
    (3.0, "A4", 0.90, 1.40),
]
MOTIF_ANSWER = [
    (0.5, "C5", 0.84, 0.50),
    (1.0, "A4", 0.82, 0.50),
    (1.5, "G4", 0.80, 0.90),
    (2.5, "F4", 0.82, 0.50),
    (3.0, "D4", 0.88, 1.30),
]
MOTIF_SHADOW = [
    (0.0, "F4", 0.84, 1.30),
    (1.5, "Eb4", 0.80, 0.90),
    (2.5, "D4", 0.90, 1.70),
]

# Boss In-sen darkening of the exact same contour
MOTIF_BOSS_CALL = [
    (0.0, "D4", 0.92, 0.75),
    (0.75, "Eb4", 0.88, 0.50),
    (1.5, "G4", 0.90, 0.75),
    (2.25, "A4", 0.94, 1.25),
]
MOTIF_BOSS_ANSWER = [
    (0.0, "C5", 0.92, 0.50),
    (0.75, "A4", 0.86, 0.50),
    (1.5, "G4", 0.84, 0.50),
    (2.25, "Eb4", 0.88, 0.75),
    (3.0, "D4", 0.94, 1.20),
]


@dataclass
class StemSpec:
    name: str
    events: list[NoteEvent]
    reverb_wet: float = 0.16
    reverb_decay: float = 0.50
    gain_db: float = 0.0
    carve_melee_pocket: bool = True


@dataclass
class TrackSpec:
    track_id: str
    out_subdir: str
    bpm: float
    bars: int
    loop: bool
    use_temple_ir: bool
    stems: list[StemSpec]


def _emit_motif(
    events: list[NoteEvent],
    bar: int,
    cell: list[tuple[float, str, float, float]],
    instrument: str,
    vel_scale: float = 1.0,
    dur_scale: float = 1.0,
    octave_shift: int = 0,
    humanize_ms: float = 1.8,
) -> None:
    b = bar * 4.0
    for off, note, vel, dur in cell:
        pitch = note
        if octave_shift != 0:
            pitch = f"{note[:-1]}{int(note[-1]) + octave_shift}"
        events.append(
            NoteEvent(
                b + off,
                instrument,
                pitch,
                velocity=min(1.0, vel * vel_scale),
                duration_beats=dur * dur_scale,
                humanize_ms=humanize_ms,
            )
        )


def _add_unified_base_bar(
    events: list[NoteEvent],
    bar: int,
    heavy: bool = True,
    sparse: bool = False,
    with_fuchi: bool = True,
) -> None:
    """Tight, chest-heavy looping taiko pocket shared across Main Theme, Exploration, and Combat."""
    b = bar * 4.0
    v = 1.0 if heavy else 0.76
    # Beat 0.0: Anchor O-daiko boom
    events.append(NoteEvent(b + 0.0, "odaiko", "D2", velocity=0.88 * v if bar % 2 == 0 else 0.78 * v, duration_beats=1.5, humanize_ms=1.5))
    if not sparse:
        # Beat 1.5 & 2.5: Deep Nagado / O-daiko forward push (matches Motif & Shamisen pocket!)
        events.append(NoteEvent(b + 1.5, "nagado", "D2", velocity=0.62 * v, duration_beats=0.8, humanize_ms=1.8))
        events.append(NoteEvent(b + 2.5, "odaiko" if bar % 2 == 0 else "nagado", "D2", velocity=0.76 * v, duration_beats=1.0, humanize_ms=1.8))
        if bar % 2 == 1:
            events.append(NoteEvent(b + 3.5, "nagado", "D2", velocity=0.66 * v, duration_beats=0.6, humanize_ms=1.8))
    if with_fuchi:
        if bar in (7, 15):
            # Clean wooden rim turnaround into the next 8-bar section
            events.append(NoteEvent(b + 2.0, "fuchi", "C5", velocity=0.58, duration_beats=0.2, humanize_ms=1.2))
            events.append(NoteEvent(b + 3.0, "fuchi", "D5", velocity=0.66, duration_beats=0.2, humanize_ms=1.2))
            events.append(NoteEvent(b + 3.5, "fuchi", "C5", velocity=0.74, duration_beats=0.2, humanize_ms=1.2))
        else:
            events.append(NoteEvent(b + 1.0, "fuchi", "C5", velocity=0.38, duration_beats=0.2, humanize_ms=1.5))
            events.append(NoteEvent(b + 2.0, "fuchi", "D5", velocity=0.48, duration_beats=0.2, humanize_ms=1.5))
            events.append(NoteEvent(b + 3.0, "fuchi", "C5", velocity=0.40, duration_beats=0.2, humanize_ms=1.5))


# ===========================================================================
# 1. MAIN THEME (100 BPM, 16 bars — tight shamisen lead + long silky shakuhachi swells)
# ===========================================================================
def build_main_theme() -> TrackSpec:
    events: list[NoteEvent] = []

    # Tibetan Singing Bowl & Drone anchor the temple atmosphere
    for bar in (0, 8, 12):
        events.append(NoteEvent(bar * 4.0, "singing_bowl", "D4", velocity=0.68 if bar != 12 else 0.58, duration_beats=7.5, humanize_ms=2.0))
    events.append(NoteEvent(0.0, "bowl_drone", "A4", velocity=0.50, duration_beats=15.0, humanize_ms=4.0))
    events.append(NoteEvent(48.0, "bowl_drone", "D4", velocity=0.54, duration_beats=15.0, humanize_ms=4.0))

    # Koshi Water Chimes (bars 0-3 opening & bars 12-15 quiet exhale)
    for bar, note in [(0, "D5"), (1, "A4"), (2, "D5"), (3, "E5"), (12, "D5"), (13, "A4"), (14, "E5"), (15, "D5")]:
        events.append(NoteEvent(bar * 4.0 + 0.0, "koshi_chime", note, velocity=0.58, duration_beats=3.5, humanize_ms=2.0))

    # Bars 0-3: Opening ma — sparse low O-daiko pulse + gentle fuchi ticks on bars 2-3
    for bar in range(0, 4):
        _add_unified_base_bar(events, bar, heavy=False, sparse=True, with_fuchi=(bar >= 2))

    # Bars 4-7: Tight Tsugaru Shamisen introduces the Main Theme over the grounded taiko pocket
    for bar in range(4, 8):
        _add_unified_base_bar(events, bar, heavy=True, sparse=False, with_fuchi=True)
    _emit_motif(events, 4, MOTIF_CALL, "shamisen", vel_scale=0.96, dur_scale=1.05)
    _emit_motif(events, 5, MOTIF_ANSWER, "shamisen", vel_scale=0.92, dur_scale=1.0)
    _emit_motif(events, 6, MOTIF_CALL, "shamisen", vel_scale=0.98, dur_scale=1.05)
    _emit_motif(events, 7, MOTIF_SHADOW, "shamisen", vel_scale=0.95, dur_scale=1.05)

    # Bars 8-11: Full noble arrangement — crisp Shamisen carries the Main Theme in exact unison
    # with the unified taiko/shime pocket, while warm Shakuhachi floats LONG 2-to-4 beat swells underneath!
    for bar in range(8, 12):
        _add_unified_base_bar(events, bar, heavy=True, sparse=False, with_fuchi=True)
        b = bar * 4.0
        for off, vel in [(0.0, 0.56), (1.5, 0.52), (2.0, 0.62), (2.5, 0.56), (3.5, 0.50)]:
            events.append(NoteEvent(b + off, "shime", "A3", velocity=vel, duration_beats=0.25, humanize_ms=1.5))
    _emit_motif(events, 8, MOTIF_CALL, "shamisen", vel_scale=1.0, dur_scale=1.0)
    _emit_motif(events, 9, MOTIF_ANSWER, "shamisen", vel_scale=0.96, dur_scale=1.0)
    _emit_motif(events, 10, MOTIF_CALL, "shamisen", vel_scale=1.02, dur_scale=1.0)
    _emit_motif(events, 11, MOTIF_SHADOW, "shamisen", vel_scale=0.98, dur_scale=1.05)

    # Long, smooth, breathing Shakuhachi pedal/harmony tones (zero choppy short notes!)
    for beat, note, vel, dur in [
        (32.0, "D4", 0.72, 3.6),
        (36.0, "A4", 0.70, 3.6),
        (40.0, "G4", 0.72, 2.4),
        (42.5, "F4", 0.68, 1.6),
        (44.0, "D4", 0.74, 4.2),
    ]:
        events.append(NoteEvent(beat, "shakuhachi", note, velocity=vel, duration_beats=dur, humanize_ms=2.0))

    # Bars 12-15: Deliberate ma dropout — drums mute out completely on bars 12-13,
    # leaving bowl + chimes + quiet shamisen cadence, then one warm O-daiko pulse returns to bar 0
    _emit_motif(events, 12, MOTIF_CALL[:3], "shamisen", vel_scale=0.66, dur_scale=1.1)
    _emit_motif(events, 14, MOTIF_SHADOW, "shamisen", vel_scale=0.70, dur_scale=1.15)
    events.append(NoteEvent(14 * 4.0, "odaiko", "D2", velocity=0.60, duration_beats=2.0, humanize_ms=2.0))
    events.append(NoteEvent(15 * 4.0 + 3.0, "fuchi", "C5", velocity=0.44, duration_beats=0.2, humanize_ms=1.5))

    return TrackSpec(
        track_id="main_theme",
        out_subdir="main_theme",
        bpm=100.0,
        bars=16,
        loop=True,
        use_temple_ir=False,
        stems=[StemSpec("main_theme", events, reverb_wet=0.24, reverb_decay=0.58, gain_db=0.0, carve_melee_pocket=False)],
    )


# ===========================================================================
# 2. EXPLORATION / STRIPPED-BACK NORMAL GAMEPLAY (104 BPM, 16 bars, 2 stems)
# ===========================================================================
def build_exploration_stripped() -> TrackSpec:
    # Stem 1: Stable, hypnotic, rock-solid looping taiko base beat
    base_events: list[NoteEvent] = []
    for bar in range(16):
        _add_unified_base_bar(base_events, bar, heavy=True, sparse=(bar == 15), with_fuchi=True)

    # Stem 2: Stripped-back Main Motif echoes locked cleanly to the same 8th-note pocket
    # Deliberately muted on bars 4-5 and 12-13 so the base beat breathes!
    echo_events: list[NoteEvent] = []
    _emit_motif(echo_events, 0, MOTIF_CALL, "shamisen", vel_scale=0.68, dur_scale=0.95, octave_shift=-1)
    _emit_motif(echo_events, 2, MOTIF_ANSWER, "shamisen", vel_scale=0.64, dur_scale=0.95, octave_shift=-1)
    # Bars 4-5: MUTED (base beat only!)
    _emit_motif(echo_events, 6, MOTIF_SHADOW, "shamisen", vel_scale=0.68, dur_scale=1.0, octave_shift=-1)
    # Bars 8-11: Long smooth low shakuhachi breath holding D4 -> A3 -> D4 over quiet chimes
    echo_events.append(NoteEvent(8 * 4.0, "shakuhachi", "D4", velocity=0.62, duration_beats=3.6, humanize_ms=2.0))
    echo_events.append(NoteEvent(9 * 4.0, "shakuhachi", "A3", velocity=0.60, duration_beats=3.6, humanize_ms=2.0))
    echo_events.append(NoteEvent(10 * 4.0, "shakuhachi", "F4", velocity=0.58, duration_beats=2.0, humanize_ms=2.0))
    echo_events.append(NoteEvent(10 * 4.0 + 2.5, "shakuhachi", "D4", velocity=0.62, duration_beats=3.4, humanize_ms=2.0))
    # Bars 12-13: MUTED again!
    _emit_motif(echo_events, 14, MOTIF_CALL[:3], "shamisen", vel_scale=0.64, dur_scale=1.0, octave_shift=-1)
    for bar, note in [(0, "D5"), (4, "A4"), (8, "D5"), (12, "E5")]:
        echo_events.append(NoteEvent(bar * 4.0, "koshi_chime", note, velocity=0.52, duration_beats=3.5, humanize_ms=2.0))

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
# 3. SHIBUKI COMBAT (108 BPM, 16 bars, 5 adaptive stems — razor-tight unified pocket)
# ===========================================================================
def build_shibuki_combat() -> TrackSpec:
    # Stem 1: Rock-solid heavy looping taiko foundation
    s1: list[NoteEvent] = []
    for bar in range(16):
        _add_unified_base_bar(s1, bar, heavy=True, sparse=False, with_fuchi=True)

    # Stem 2: Crisp Shime-daiko LOCKED to the exact same 0.0 / 1.5 / 2.0 / 2.5 / 3.5 pocket!
    s2: list[NoteEvent] = []
    tight_shime = [
        (0.0, 0.76), (0.5, 0.46), (1.0, 0.56), (1.5, 0.72),
        (2.0, 0.80), (2.5, 0.74), (3.0, 0.54), (3.5, 0.72),
    ]
    for bar in range(16):
        b = bar * 4.0
        if bar == 11:
            # Deliberate 2-beat shime dropout for breath, then crisp 3-hit pick-up into bar 12
            s2.append(NoteEvent(b + 2.5, "shime", "A3", velocity=0.68, duration_beats=0.22, humanize_ms=1.2))
            s2.append(NoteEvent(b + 3.0, "shime", "A3", velocity=0.76, duration_beats=0.22, humanize_ms=1.2))
            s2.append(NoteEvent(b + 3.5, "shime", "A3", velocity=0.84, duration_beats=0.22, humanize_ms=1.2))
            continue
        if bar in (7, 15):
            # Clean 16th-note taiko roll leading into bar 8 / bar 0
            s2.append(NoteEvent(b + 0.0, "shime", "A3", velocity=0.78, duration_beats=0.3, humanize_ms=1.2))
            s2.append(NoteEvent(b + 1.0, "fuchi", "D5", velocity=0.72, duration_beats=0.2, humanize_ms=1.2))
            for step in range(8):
                s2.append(NoteEvent(b + 2.0 + step * 0.25, "shime", "A3", velocity=0.44 + 0.065 * step, duration_beats=0.20, humanize_ms=1.2))
            continue
        for off, vel in tight_shime:
            s2.append(NoteEvent(b + off, "shime", "A3", velocity=vel, duration_beats=0.24, humanize_ms=1.5))

    # Stem 3: Tight Tsugaru Shamisen chops hitting the EXACT SAME 0.0 / 1.5 / 2.0 / 2.5 / 3.5 grid!
    s3: list[NoteEvent] = []
    chop_a = [
        (0.0, "shamisen", "D3", 0.88, 0.45),
        (0.5, "shamisen", "D3", 0.64, 0.35),
        (1.0, "shamisen_slap", "D3", 0.68, 0.20),
        (1.5, "shamisen", "F3", 0.84, 0.45),
        (2.0, "shamisen", "G3", 0.82, 0.45),
        (2.5, "shamisen", "A3", 0.86, 0.45),
        (3.0, "shamisen_slap", "D3", 0.70, 0.20),
        (3.5, "shamisen", "F3", 0.80, 0.40),
    ]
    chop_b = [
        (0.0, "shamisen", "D3", 0.90, 0.45),
        (0.5, "shamisen", "A3", 0.74, 0.40),
        (1.0, "shamisen_slap", "D3", 0.70, 0.20),
        (1.5, "shamisen", "G3", 0.84, 0.45),
        (2.0, "shamisen", "F3", 0.82, 0.45),
        (2.5, "shamisen", "Eb3", 0.86, 0.45),
        (3.0, "shamisen_slap", "D3", 0.72, 0.20),
        (3.5, "shamisen", "C3", 0.80, 0.40),
    ]
    for bar in range(16):
        b = bar * 4.0
        if bar in (7, 15):
            # Drop out second half for ma while shime rolls into the next section
            for off, inst, note, vel, dur in chop_a[:4]:
                s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.5))
            continue
        pattern = chop_b if bar % 4 == 3 else chop_a
        for off, inst, note, vel, dur in pattern:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.8))

    # Stem 4: High-register Tsugaru Shamisen playing the unified Main Motif in exact pocket sync
    s4: list[NoteEvent] = []
    _emit_motif(s4, 0, MOTIF_CALL, "shamisen", vel_scale=1.0, dur_scale=0.90)
    _emit_motif(s4, 1, MOTIF_ANSWER, "shamisen", vel_scale=0.96, dur_scale=0.90)
    _emit_motif(s4, 3, MOTIF_SHADOW, "shamisen", vel_scale=1.0, dur_scale=0.95)
    _emit_motif(s4, 4, MOTIF_CALL, "shamisen", vel_scale=1.04, dur_scale=0.90)
    _emit_motif(s4, 5, MOTIF_ANSWER, "shamisen", vel_scale=1.0, dur_scale=0.90)
    # Bar 8: Crisp Tsugaru 16th-note flurry answering the bar 7 roll (cleanly quantized to 0.25 grid)
    for off, note, vel, dur in [
        (0.0, "D5", 0.94, 0.45), (0.5, "C5", 0.84, 0.22), (0.75, "A4", 0.86, 0.22),
        (1.0, "C5", 0.88, 0.22), (1.25, "A4", 0.82, 0.22), (1.5, "G4", 0.88, 0.45),
        (2.0, "A4", 0.92, 0.45), (2.5, "G4", 0.84, 0.45), (3.0, "F4", 0.86, 0.45), (3.5, "D4", 0.90, 0.45),
    ]:
        s4.append(NoteEvent(8 * 4.0 + off, "shamisen", note, velocity=vel, duration_beats=dur, humanize_ms=1.5))
    _emit_motif(s4, 10, MOTIF_CALL, "shamisen", vel_scale=1.04, dur_scale=0.90)
    _emit_motif(s4, 12, MOTIF_CALL, "shamisen", vel_scale=1.06, dur_scale=0.90)
    _emit_motif(s4, 13, MOTIF_ANSWER, "shamisen", vel_scale=1.04, dur_scale=0.90)
    _emit_motif(s4, 14, MOTIF_SHADOW, "shamisen", vel_scale=1.06, dur_scale=0.95)

    # Stem 5: Phase-aligned O-daiko flams + LONG sustained warm Shakuhachi swells (zero choppy notes!)
    s5: list[NoteEvent] = []
    for bar in (0, 4, 8, 12):
        b = bar * 4.0
        s5.append(NoteEvent(b + 0.0, "odaiko_flam", "A1", velocity=0.96, duration_beats=2.0, humanize_ms=1.0))
        s5.append(NoteEvent(b + 3.5, "odaiko", "A1", velocity=0.76, duration_beats=0.8, humanize_ms=1.5))
    s5.append(NoteEvent(15 * 4.0 + 2.0, "odaiko", "A1", velocity=0.84, duration_beats=0.8, humanize_ms=1.2))
    s5.append(NoteEvent(15 * 4.0 + 3.0, "odaiko_flam", "A1", velocity=0.94, duration_beats=1.0, humanize_ms=1.0))
    s5.append(NoteEvent(0.0, "koshi_chime", "D5", velocity=0.48, duration_beats=3.5, humanize_ms=2.0))
    s5.append(NoteEvent(32.0, "koshi_chime", "A4", velocity=0.48, duration_beats=3.5, humanize_ms=2.0))

    # Sustained, breathing 2.5-to-4 beat Shakuhachi harmonies floating smoothly over the combat groove
    for beat, note, vel, dur in [
        (0.0, "D4", 0.70, 3.6),
        (4.0, "A4", 0.72, 3.6),
        (12.0, "F4", 0.68, 2.4),
        (14.5, "D4", 0.70, 2.2),
        (32.0, "A4", 0.74, 3.6),
        (36.0, "G4", 0.70, 3.6),
        (48.0, "A4", 0.76, 3.6),
        (52.0, "F4", 0.72, 2.4),
        (54.5, "D4", 0.74, 3.8),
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
# 4. BOSS BATTLE (114 BPM, 16 bars, 5 adaptive stems — tightened alignment + smooth flute)
# ===========================================================================
def build_boss_battle() -> TrackSpec:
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
            s2.append(NoteEvent(b + 0.5, "odaiko_buzz", "A1", velocity=0.76, duration_beats=1.5, humanize_ms=1.2))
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
    boss_riff_a = [
        (0.0, "shamisen", "D3", 0.92, 0.35), (0.5, "shamisen_slap", "D3", 0.76, 0.18),
        (0.75, "shamisen", "Eb3", 0.88, 0.35), (1.5, "shamisen", "G3", 0.88, 0.35),
        (2.0, "shamisen_slap", "D3", 0.80, 0.18), (2.25, "shamisen", "A3", 0.92, 0.45),
        (3.0, "shamisen", "Eb3", 0.88, 0.35), (3.5, "shamisen", "D3", 0.86, 0.35),
    ]
    boss_riff_b = [
        (0.0, "shamisen", "D3", 0.94, 0.35), (0.75, "shamisen", "A3", 0.88, 0.35),
        (1.5, "shamisen", "C4", 0.90, 0.35), (2.0, "shamisen_slap", "D3", 0.82, 0.18),
        (2.25, "shamisen", "G3", 0.88, 0.35), (3.0, "shamisen", "Eb3", 0.90, 0.35),
        (3.5, "shamisen", "D3", 0.88, 0.35),
    ]
    for bar in range(16):
        if bar in (12, 13):
            continue
        b = bar * 4.0
        riff = boss_riff_b if bar % 4 == 3 else boss_riff_a
        for off, inst, note, vel, dur in riff:
            s3.append(NoteEvent(b + off, inst, note, velocity=vel, duration_beats=dur, humanize_ms=1.5))

    s4: list[NoteEvent] = []
    _emit_motif(s4, 0, MOTIF_BOSS_CALL, "shamisen", vel_scale=1.0, dur_scale=0.80)
    _emit_motif(s4, 1, MOTIF_BOSS_ANSWER, "shamisen", vel_scale=1.0, dur_scale=0.80)
    _emit_motif(s4, 4, MOTIF_BOSS_CALL, "shamisen", vel_scale=1.04, dur_scale=0.75)
    _emit_motif(s4, 5, MOTIF_BOSS_ANSWER, "shamisen", vel_scale=1.02, dur_scale=0.75)
    for off, note, vel in [
        (0.0, "D5", 0.95), (0.25, "C5", 0.84), (0.5, "A4", 0.88), (0.75, "G4", 0.84),
        (1.0, "A4", 0.92), (1.5, "C5", 0.90), (2.0, "D5", 0.96), (2.5, "A4", 0.86),
        (3.0, "G4", 0.88), (3.25, "Eb4", 0.90), (3.5, "D4", 0.94),
    ]:
        s4.append(NoteEvent(8 * 4.0 + off, "shamisen", note, velocity=vel, duration_beats=0.28, humanize_ms=1.5))
    _emit_motif(s4, 10, MOTIF_BOSS_CALL, "shamisen", vel_scale=1.05, dur_scale=0.75)
    _emit_motif(s4, 12, MOTIF_SHADOW, "shamisen", vel_scale=0.76, dur_scale=1.05)
    _emit_motif(s4, 14, MOTIF_BOSS_CALL, "shamisen", vel_scale=1.08, dur_scale=0.75)
    _emit_motif(s4, 15, MOTIF_BOSS_ANSWER, "shamisen", vel_scale=1.08, dur_scale=0.70)

    s5: list[NoteEvent] = []
    s5.append(NoteEvent(0.0, "bowl_drone", "D4", velocity=0.62, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(32.0, "bowl_drone", "A4", velocity=0.66, duration_beats=14.0, humanize_ms=3.0))
    s5.append(NoteEvent(48.0, "bowl_drone", "D4", velocity=0.72, duration_beats=15.0, humanize_ms=3.0))
    for bar in (0, 2, 4, 6, 8, 10, 14, 15):
        s5.append(NoteEvent(bar * 4.0, "odaiko_flam", "A1", velocity=0.98, duration_beats=1.8, humanize_ms=1.0))
    # Sustained haunting boss shakuhachi swells (long breathing tones, zero choppy hits)
    for beat, note, vel, dur in [
        (0.0, "D4", 0.76, 3.6),
        (16.0, "Eb4", 0.74, 2.2),
        (18.5, "D4", 0.76, 2.5),
        (32.0, "A4", 0.80, 3.6),
        (48.0, "A4", 0.80, 3.6),
        (52.0, "G4", 0.76, 3.4),
        (56.0, "Eb4", 0.78, 2.2),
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
# 5. DEATH REQUIEM (76 BPM, 8 bars — preserved intact per positive human review)
# ===========================================================================
def build_death_requiem() -> TrackSpec:
    events: list[NoteEvent] = []
    events.append(NoteEvent(0.0, "odaiko", "A1", velocity=0.92, duration_beats=3.5, humanize_ms=1.5))
    events.append(NoteEvent(0.0, "singing_bowl", "D4", velocity=0.82, duration_beats=10.0, humanize_ms=2.0))
    events.append(NoteEvent(2.0, "bowl_drone", "D4", velocity=0.58, duration_beats=20.0, humanize_ms=4.0))
    events.append(NoteEvent(1.0, "wind_bed", "D4", velocity=0.72, duration_beats=24.0, humanize_ms=4.0))

    events.append(NoteEvent(4.0, "shakuhachi", "D4", velocity=0.72, duration_beats=2.0, humanize_ms=3.0))
    events.append(NoteEvent(6.0, "shakuhachi", "F4", velocity=0.68, duration_beats=1.8, humanize_ms=3.0))
    events.append(NoteEvent(8.0, "shakuhachi", "G4", velocity=0.70, duration_beats=1.8, humanize_ms=3.0))
    events.append(NoteEvent(10.0, "shakuhachi", "A4", velocity=0.74, duration_beats=3.2, humanize_ms=3.0))

    events.append(NoteEvent(12.0, "odaiko", "A1", velocity=0.58, duration_beats=3.0, humanize_ms=2.0))
    events.append(NoteEvent(13.5, "koshi_chime", "A4", velocity=0.52, duration_beats=4.0, humanize_ms=3.0))

    events.append(NoteEvent(16.0, "shakuhachi", "F4", velocity=0.68, duration_beats=2.2, humanize_ms=3.0))
    events.append(NoteEvent(18.5, "shakuhachi", "Eb4", velocity=0.64, duration_beats=2.2, humanize_ms=3.0))
    events.append(NoteEvent(21.0, "shakuhachi", "D4", velocity=0.66, duration_beats=4.5, humanize_ms=3.0))
    events.append(NoteEvent(21.0, "shamisen", "D3", velocity=0.58, duration_beats=3.0, humanize_ms=3.0))
    events.append(NoteEvent(22.5, "koshi_chime", "D5", velocity=0.46, duration_beats=4.5, humanize_ms=3.0))
    events.append(NoteEvent(24.0, "singing_bowl", "D4", velocity=0.48, duration_beats=7.0, humanize_ms=3.0))

    return TrackSpec(
        track_id="death_requiem",
        out_subdir="death",
        bpm=76.0,
        bars=8,
        loop=False,
        use_temple_ir=True,
        stems=[StemSpec("death_requiem", events, reverb_wet=0.34, reverb_decay=0.70, gain_db=0.0, carve_melee_pocket=False)],
    )


def build_all_tracks() -> list[TrackSpec]:
    return [
        build_main_theme(),
        build_exploration_stripped(),
        build_shibuki_combat(),
        build_boss_battle(),
        build_death_requiem(),
    ]

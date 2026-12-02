# T-044: Annotate taiko shamisen track and extract gameplay samples

- **Owner:** codex
- **Status:** review
- **Branch:** `codex/T-044-taiko-shamisen-samples`
- **Depends on:** none

## Goal

Analyze the supplied full track, document major transitions and gameplay uses, and export reusable audio cuts in a subfolder beside the source.

## May touch

- `sounds/instruments/taiko_shamisen_samples/` (annotations, manifests, analysis/extraction script, WAV samples; shared asset destination in the original PixelMages checkout)
- `docs/tasks/in-progress/T-044-taiko-shamisen-samples.md`
- `docs/tasks/README.md`

## Done when

- [x] Timestamped annotations describe major measured transitions, confidence, and gameplay uses.
- [x] Gameplay phrases and short cues are exported as WAVs in the requested subfolder.
- [x] Cuts preserve source rate/format, have faded edges, and include source timestamps and processing metadata.
- [x] Exports are checked for format, duration, non-silence, clipping, and boundaries.

## Notes

- 2026-11-28: Human authorized this task. Separate worktree protects Gemini's uncommitted T-043 work. Original full track remains untouched. Outputs are written to the shared source-adjacent subfolder so the human can use them immediately.
- Listening tools are unavailable in this session; annotations must distinguish measured audio structure from instrument/intent interpretations and must not claim an auditory review.
- 2026-11-28: Exported 37 mono 48 kHz PCM16 WAVs: 17 consecutive sections covering all 343.07s, 12 shorter phrases, and 8 transient-aligned mixed-track cues. Added ANNOTATIONS.txt, Audacity region labels, JSON/CSV manifests, measured feature analysis, editable cut plan, and reproducible NumPy/SciPy exporter. Fixed -1 dB gain preserves dynamics; 3ms attack fade and 15/25ms release fades remove hard endpoints. Original source hash remains unchanged.
- Validation: all WAVs reopened and passed frame-count, format, non-silence, peak and zero-endpoint checks. No runtime integration or Godot files changed. Auditory phrasing/tail review and loop preparation remain explicit limitations; no export is certified loop-ready or a separated instrument. Ready for review, not merged.
- Artifact copies live in this worktree for branch review and in the original checkout's requested subfolder for immediate use. The source is the human's untracked WAV in the original checkout; copy it beside the output folder in this worktree if rebuilding here.
- 2026-12-02 (claude, board tidy): ticket added to the board under In Progress at `review`. No `codex/T-044` branch exists; the exported WAVs sit untracked in `sounds/instruments/taiko_shamisen_samples/` on the human's checkout. Still needs a listening review and a decision on where the samples should live (source audio belongs under `art/`).

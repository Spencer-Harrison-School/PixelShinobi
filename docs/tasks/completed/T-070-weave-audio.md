# T-070: Recorded weave sound effects

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-070-weave-audio`
- **Depends on:** T-004, T-043

## Goal

Clean and integrate the recorded clap, hand signs, and success cue. Muffle and lower the score during normal and twin weaving, then restore it on exit.

## May touch

- Read source recordings from the original checkout's `sounds/weave/`.
- `game/audio/weave/`, `game/core/audio/adaptive_music_player.gd`, `game/core/data/music_track_def.gd`
- `game/tests/core/test_adaptive_music.gd`
- `game/render/shader_lab_combat_preview.gd`, `game/tests/render/test_shader_lab.gd`
- `game/render/combat_feedback_profile.gd` (hit sound gain adjustment requested during audio playtest)
- This ticket and `docs/tasks/README.md`

## Done when

- [x] Weave entry plays the clap and muffles the music. Release and cancellation restore the mix.
- [x] Individual signs trigger cleaned and level-matched clips. A successful weave plays the recorded success cue.
- [x] Shader Lab live combat uses the same recording and music mix.
- [x] Godot imports the clips and relevant tests pass.

## Notes

- Exported the entry clap, four individual hand-sign clips, and the success cue as mono 48 kHz WAVs. Applied high-pass filtering, mild denoising, short fades, and short-window RMS matching. The source files are untouched.
- Regular weaving settles at an 850 Hz low-pass cutoff with 8 dB of music attenuation. Twin weaving retains its deeper track-specific cutoff and stem behavior. The mix recovers on release or cancellation.
- Success plays on recipe preparation. Cues can overlap on the separate Weave bus.
- Godot imported the clips successfully. All 201 GUT tests passed, including the cue sequence and mix restoration regression test. Live listening approved by the human. Independent agent review completed before merge.
- The Shader Lab binds the same adaptive player and Shibuki track to Fluid Combat / Live Controls. Switching to a model inspection mode mutes the lab soundtrack and cues. The Shader Lab regression test verifies music playback, weave filtering, recovery, and mute on mode change.
- After the Shader Lab hookup, all 202 GUT tests passed.
- Silent-lab report traced to checkout mismatch. The original PixelMages checkout remains on main without T-070. Launched the T-070 Shader Lab through the real WASAPI audio driver and verified live Music and Weave bus output. The entry clap peaked at -8.4 dBFS. This checkout is the playtest target until human merge.
- Playtest feedback clarified that hit effects work but are too quiet. Increase the default hit sound gain from 0.2 to 0.4 (+6 dB).
- All eight combat feedback tests pass after the gain adjustment. Reopened Shader Lab with the updated hit volume.
- 2026-11-29: Human approved the live mix and requested merge. Independent agent review approved with no blocking findings.

# T-125 animation and effect audition

Run from this worktree in PowerShell with GODOT set to the Godot 4.7 console executable.

- `./art/animation_audition/launch.ps1` opens the Shader Lab presentation comparison.
- Add `-Arena` for the frozen arena presentation comparison.
- Add `-Capture` to either presentation mode for matched PNGs and automatic exit.
- Add `-Live` for normal arena gameplay with the existing follow camera and right-stick orbit. F9 toggles the extra spark. Normal movement and attack controls apply. Escape exits.
- Add `-Verify` to run live input, confirmed hit, disabled effect and whiff assertions, capture live_hit.png/live_whiff.png, and exit.
- Add `-VerifyControls` to test presentation controls through viewport input dispatch and exit.

Presentation controls are 1 captured roundhouse, 2 authored roundhouse, 3 existing idle, 4 existing run, E spark on/off, Space pause, C proposed contact, Escape exit. Idle and run are existing references. New external locomotion has not been retargeted.

The presentation phase uses 0.34 from Wind Step for the authored clip. Captured extension is estimated by maximum horizontal Foot_R reach from Hips over 121 samples. This is a reproducible pose comparison rather than a collision contact event. Presentation spark is foot anchored.

Live mode uses the player's actual confirmed_contact signal. Its depth-tested 32px billboard stays fixed in the world at the target's near surface at chest height, with a 0.45m offset toward the attacker. The burst plays eight frames at 14fps with a 0.028m pixel size. F9 affects new sparks, existing bursts finish. Existing feedback remains visible so this is an additive audition. Neither its source animation nor a combat timing resource is modified. Normal arena waves remain active in interactive live mode. Verification replaces them with a training dummy for deterministic hit and whiff conditions.

The audition uses each scene's configured camera. Live arena play keeps the follow camera and right-stick orbit. Earlier paired topdown PNGs document the rejected overhead trial. Current live_hit.png and live_whiff.png use the restored follow camera.

## Source and license

Downloaded 2026-12-07 from https://yema7582.itch.io/tiny-pixel-fx-vol1 by yema7582. Original ZIP and license are in source/. Runtime texture is unchanged sheets_32px/hit_spark_mono.png. CC0 1.0, commercial use permitted. ACCAD capture credit remains in art/characters/shinobi/mocap/README.md.

## Verification and findings

Import and script parse checks passed. lab-topdown.log and arena-topdown.log record successful paired captures. controls-check.log verifies clip switching, effect toggle, pause/resume and contact pose through root viewport input. live-verified.log verifies one hit with effect enabled, another hit with effect disabled, then a whiff. Two contacts produced exactly one new spark. Every render pass reports the existing stencil/ghost-trail warning.

The small white spark is restrained at this scale and can overlap the player's hands and the existing contact burst. Its geometric near-surface placement is an approximation for targets with different body shapes. These trials establish input dispatch, rendering and event timing, while art approval, controller hardware input, multi-direction visual review and motion-transition quality remain unverified. The captured kick remains a presentation reference, while live mode uses the current authored combat clips.

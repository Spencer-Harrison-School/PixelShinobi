# T-125 animation and effect audition

Run `./art/animation_audition/launch.ps1` from this worktree in PowerShell. GODOT must point to the Godot 4.7 console executable. Add `-Arena` for the arena presentation pass, or `-Capture` to save four matched PNGs and exit. Controls are 1 captured roundhouse, 2 authored roundhouse, 3 existing idle, 4 existing run, E spark on/off, Space pause, C proposed contact phase, Escape exit.

This is an art-side SceneTree capture helper loading the existing Shader Lab or arena. The original GLB, gameplay clips, input system and combat feedback are unchanged. The arena pass freezes gameplay and samples the player's animation for presentation. It does not validate hits, whiffs, collisions, movement transitions or controller timing. Idle and run are existing clips, included for reference. No new external locomotion has been retargeted.

The spark is a depth-tested, camera-facing 32px sprite, anchored to Foot_R, at 14 fps. The authored trigger uses phase 0.34 from Wind Step. Captured kick timing uses maximum horizontal Foot_R reach from Hips, sampled at 121 phases. This finds extension, but collision contact still needs live validation. It is an audition setting, not a measured contact event. First captures exposed how strongly visibility changes with facing and garment overlap. The trial needs a target-relative placement pass and live combat comparison before adoption.

Source downloaded 2026-12-07 from https://yema7582.itch.io/tiny-pixel-fx-vol1 by yema7582. Original ZIP and license are in source/. Runtime asset is the unchanged sheets_32px/hit_spark_mono.png. CC0 1.0, commercial use permitted. ACCAD capture credit remains in art/characters/shinobi/mocap/README.md.

Evidence PNGs are matched on/off samples from the same clip time and scene. Lab and arena logs record successful completion. Import and --check-only passed. Both scenes report a ghost-trail stencil warning. This trial has not been approved as a visual upgrade.

The audition camera uses a fixed 45 degree overhead orthographic view with size 10, following the human direction on 2026-12-07. This applies to both trial scenes. Production camera configuration is a separate change.

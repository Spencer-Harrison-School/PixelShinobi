# T-125: Roundhouse and hit-spark audition

- **Owner:** codex
- **Status:** review
- **Branch:** codex/T-125-animation-fx-audition
- **Depends on:** none

## Goal
Audition the existing mocap roundhouse with and without a CC0 hit spark using the Shader Lab and verify arena rendering. Keep the trial reversible.

## May touch
- This ticket and docs/tasks/README.md
- art/animation_audition/** (source, license, capture helper, launchers, evidence)
- game/render/animation_audition/** (exported runtime textures only)

## Done when
- [x] Source and license recorded.
- [x] Reproducible Shader Lab comparison at normal speed and paused contact.
- [x] Arena render verified, limitations recorded.
- [x] Import and script checks pass, outcome recorded for human review.

## Outcome, 2026-12-07

Built isolated launcher and Node input bridge, with captured/authored kicks, idle/run references, spark toggle, pause and proposed extension pose. Downloaded CC0 source archive and unchanged runtime hit-spark strip. Both scenes captured successfully using Forward+ on RTX 4060. The human requested angled overhead combat framing, so this audition uses a fixed orthographic 45 degree camera, size 10. Evidence in art/animation_audition/evidence/.

Godot import and script parse check passed. Logs lab-topdown.log and arena-topdown.log confirm all four clips, Foot_R, measured captured extension phase 0.3333 and saved captures. Both report a stencil/ghost-trail warning. Arena freezes gameplay for rendering comparison, so actual combat timing and hit/whiff behavior remain unverified. Keyboard bridge is code-reviewed, manual input behavior remains unverified. Spark visibility depends on facing and garment overlap, and the current small burst needs tuning. No adoption as a visual upgrade is claimed.

Independent agent review caught SceneTree input callback dispatch and locomotion loop holds, both corrected. Source changes remain isolated on codex/T-125-animation-fx-audition for human review and merge. Production camera changes and new external locomotion retargeting remain subsequent work.

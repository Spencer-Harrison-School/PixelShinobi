# T-125: Roundhouse and hit-spark audition

- **Owner:** codex
- **Status:** done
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

## Continuation

Human requested continued ticket work. Extend the art-side helper with live arena contact signals, input dispatch checks and hit/whiff evidence using the existing player controller.

- [x] Live confirmed hits emit sparks at a fixed world position, whiffs emit none.
- [x] Input bridge dispatch verified through the viewport.

## Verified continuation outcome

Added live.gd and -Live/-Verify launcher modes. Interactive live mode keeps normal arena waves and player input active under a fixed overhead camera. Confirmed-contact signals create world-anchored sprites on the target's near surface. F9 toggles future sprites. This geometry is an approximate target surface placement, not a mesh collision point.

Ran the real Forward+ arena verification with normal LIGHT input. One enabled hit created one spark, one disabled hit created none, and the subsequent out-of-range attack created none. Final counts contacts=2, spawned=1. Captures live_hit.png and live_whiff.png saved. The viewport input bridge passed F9 toggling. Separate presentation control checks passed clip switches 1-4, E, Space pause/resume and C contact sampling. Godot script check passed. Existing stencil warning persists.

Reviewer review_t125 independently checked code, logs and live screenshot and found no code blocker for the reversible trial. Updated README documents commands and verification boundaries. White spark contrast against the pale training dummy remains limited. Hardware controller input, multiple facing angles, live captured-clip replacement and external locomotion retargeting were not validated by this ticket. Ticket stays in review for human art judgment and merge.

## Human approval

2026-12-07: Human reviewed the launched live audition, said "looks good" and explicitly instructed merge back to main. Trial deliverables approved. Independent code review and checks recorded above.

## Camera correction

Human prefers the existing follow camera with right-stick orbit. Reopen T-125 to remove the audition overhead overrides and use each scene's configured camera.

Removed both helpers' camera overrides. Live mode retains the native ThirdPersonCamera follow and right-stick orbit. Verified active perspective camera processing and reran successful live hit/disabled-hit/whiff checks. Independent reviewer passed the correction. Refreshed live screenshots show follow framing. Physical controller input remains untested.

# T-063: Readable enemy telegraphs, threat hierarchy and recovery

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-063-enemy-telegraphs`
- **Depends on:** T-062

## Goal

Player animation aims for satisfying output; enemy animation aims for readable output (the
Dreamscaper talk). Wind-ups should be clear rather than long. They need a distinct, physical
anticipation pose, a sound cue, and VFX only as support. Recovery should be visible in the
enemy's body, so the player can see when it's safe to punish.

## What we have now

The grunt telegraphs with a colour change and a small lean (`windup_lean_degrees`). There's no
sound. Recovery is a still state followed by a silent `attack_recovery` timer.

## May touch

- `game/actors/enemies/`, `game/core/data/enemy_def.gd`, `game/data/enemies/`
- `game/core/audio/` (cue hookup only), `art/audio/` (cue sounds)
- `game/tests/`
- This ticket (in its current task-status folder), `docs/tasks/README.md`
- Human expansion (2026-11-30): `game/core/movement/`, `game/core/data/` movement profiles,
  `game/data/movement/`, `game/actors/player/player_controller.gd`, `player_animator.gd`.
  Shared player/enemy ground movement, locomotion animation logic, and low-surface traversal.

## Done when

- [x] Each enemy attack has a wind-up pose that shows what follows (strike, sweep, lunge,
      projectile, area). It reads from the silhouette at game zoom without the colour flash.
- [x] A pre-attack sound cue per attack, louder or deeper for more dangerous attacks. It works
      for enemies off screen or hidden behind effects. Chakra gathering gets its own cue for
      enemy jutsu.
- [x] A threat hierarchy in data (minor, strong, special, boss), so the most dangerous attack
      on screen is the loudest and clearest. Not every attack gets the same drama.
- [x] Recovery is part of the attack's motion (overextended, off balance, slow to re-guard),
      not a still pose plus a hidden timer.
- [x] Almost all player attacks start faster than enemy attacks, so the player can interrupt an
      enemy wind-up. This is checked by a test over the data.
- [x] Hooks for higher ranks (feints, delayed or varied timing, shorter recovery) as `EnemyDef`
      data, unused for now.
- [x] Headless import and the full GUT suite pass.
- [x] Enemy approach movement uses the player's acceleration, movement-facing, launch/run/skid
      behavior and speed-matched locomotion animations, preserving enemy attack telegraphs.
- [x] Player and enemies share collision-safe low-step traversal: walk/dash onto and off the
      Shader Lab pedestal, while tall walls and low ceilings still block movement.
- [x] Verify shared movement and pedestal traversal in the actual Shader Lab and arena.

## Notes

- 2026-11-30 (human scope expansion): also fix enemy movement to use the player's current
  animation/movement logic, and let the player traverse low surfaces such as the lab pedestal.
  These additions stay on T-063 and its branch; existing enemy data still sets pursuit speed,
  attack timing and resistance. No new dash/attack AI is being added.
- 2026-11-30 (Codex): started from T-083 commit `71c4752` at the human's request to
  finish the tool/enemy lane. Worktree `C:/Users/Spenc/Projects/PixelMages-T-063`, branch
  `codex/T-063-enemy-telegraphs`. T-082 and T-083 remain separate reviewed commits below it.
- Current live enemies have one melee lunge. Future strike/sweep/projectile/area silhouettes,
  chakra-gathering cues and rank timing hooks are presentation/data scaffolding only; this
  ticket does not add new enemy attack gameplay.
- Enemy clips aim to be easy to read, not satisfying. Timing rules in [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md), section 8.
- 2026-11-29 (claude, T-077): `grunt_test_room.tscn` and the enemy reaction lab were removed.
  Tune single telegraphs in the Shader Lab (Fluid Combat mode, sparring partner AI on). Check
  the threat hierarchy with a full wave in the arena. Add any new lab controls to the Shader Lab.

## Outcome (Codex, 2026-11-30)

Implemented the original ticket and the human's shared-movement/traversal additions on
`codex/T-063-enemy-telegraphs`. Started from T-083, then rebased onto main `373b618` after the
T-082/T-083 closeout and other lanes landed. Main's updated model, tool rig, Overcharge attack
rate cap/buffer clocks, and Water Prison trapped visual overlay are preserved. Only the task
board needed a merge resolution. The human merges this ticket.

- `EnemyDef` stores attack intent, threat tier, per-attack/chakra cue overrides, and neutral
  higher-rank feint/delay/variation/recovery hooks. Current AI does not consume rank hooks.
- `EnemyAttackPose` samples authored load, contact and overextension/re-guard keys. All five
  intents have separate resources; current live enemies still use their existing melee lunge.
  `EnemyAttackTelegraph` applies root/arm presentation and owns one spatial warning per wind-up.
  It never changes attack damage or phase duration. Interrupts remove the cue and fallback
  attack-arm pose; resisted hits preserve the warning. Contact is visible on the first active
  frame, and the rig samples gameplay phase progress instead of an independent animation clock.
- `EnemyTelegraphProfile` gives minor/strong/special/boss attacks progressively louder,
  deeper cues and stronger poses. Six small original WAV exports include a distinct rising
  chakra cue. Rebuild with `py -3 art/audio/enemy_cues/build_enemy_cues.py`; runtime exports are
  beside enemy resources. Visibility does not gate audio. Color is optional support.
- `RunMotion` now owns the player's existing launch/run/release-skid state for both actors.
  Player public tuning and the existing skid-VFX direction accessor are preserved. Enemy
  pursuit faces travel, accelerates with the shared helper, and uses the player's launch,
  run and skid clips with actual-speed playback. Enemy data retains pursuit speed and attack
  timings. The enemy's voluntary velocity is separate from decaying knockback; AI cancellation
  and explicit lab velocity resets clear cached run/lunge/skid state without losing first launch.
- `GroundMovement` uses the actor's actual collision shape and mask for low steps. The shared
  profile defaults to 0.3 m step height / 0.35 m floor snap. A clear raised path, headroom and
  walkable world landing are required; actors are never steps. A short forward probe handles
  the capsule's rounded toe when accelerating from a blocked standstill. Player walking/dashing
  and enemy pursuit use the same traversal, with normal collision still owning horizontal travel.

## Validation and review

- Final Godot 4.7.2 headless import passes. New `.uid` and WAV import files are included.
- Final full GUT after rebase: **441/441 tests passed**, **9,242 assertions**. There are 30 new
  focused tests: 17 telegraph/data/phase tests and 13 movement/collision/lifecycle tests.
- Data coverage checks all 14 current light/tool moves against every authored enemy wind-up.
  All currently start faster. Tests cover hidden-enemy cues, threat ordering, distinct chakra
  audio, interruptions, real scene adapters, phase/contact alignment and non-accumulating rig keys.
- Movement tests exercise both actor shapes across a 20 cm platform, dash over a 14 cm step,
  descent, tall walls, low ceilings, airborne rejection and actor-step rejection. They verify
  enemy facing, launch/run/skid and playback rate, residual knockback through recovery, lunge
  cancellation, full-run/lunge reset, actual Shader Lab pedestal crossing and arena pursuit.
- Forward+ / Vulkan captures were inspected in the Shader Lab and arena after the rebase.
  They include color-disabled wind-up/contact/early/late recovery, all five intent poses,
  mixed threat tiers, player/enemy pedestal traversal and arena pursuit. Reproduce with
  `game/tests/capture_t063_telegraphs.gd`; PNGs live outside the repo at
  `C:/Users/Spenc/Projects/PixelMages-T-063-captures`.
- Independent read-only agent review completed with no remaining actionable findings.
  Fixes from review cover fallback arm reset, knockback feedback, cancelled lunge velocity,
  and lab reset run/skid history. Main-relative integration review confirmed T-090/T-092
  behavior remained intact. `git diff --check main` passes.
- Main baseline diagnostics were checked separately: the existing headless null-material
  cleanup errors and Water Prison freed-target casts reproduce on unmodified main. The
  focused main baseline is 25/26 (an existing skeleton-update timing assertion in
  `test_tool_mount.gd` failed); T-063's final full run is 441/441. GUT also reports existing
  unfreed-child warnings and a deprecated wait helper. These are outside this ticket's gameplay
  changes. The graphical capture process retains the pre-existing 7-texture shutdown warning.

## Pose review at game zoom

- Pass: anticipation predicts the live lunge and remains readable without tint; hands load
  clear of the torso. Check `lab_windup` at wind-up 70% (about frame 25 at 60 Hz).
- Pass: first-active contact pose and locked direction agree with gameplay; commitment scales
  by threat. Check `lab_contact` at active 80% (about frame 46).
- Pass: overextension and slow re-guard visibly differ. Check `lab_recovery_early` at recovery
  25% (frame 60), and `lab_recovery_late` at 85% (about frame 89). Recovery remains vulnerable.
- Pass: existing player launch/run/skid poses and transitions are reused for enemy locomotion;
  actual-speed playback is verified in tests and both scene captures. Reactions and hit flash
  retain their existing priority over telegraphs.
- Prototype limitation: these are procedural warning/follow-through layers over the existing
  palm clip, not newly authored enemy clips. Fine foot-plant and overlapping-action polish on
  the exaggerated attack layer is not claimed. Dedicated enemy clips can replace the keys
  without changing gameplay. Final sound/music balance and controller feel remain human playtests.

2026-11-30: the human accepted the work and explicitly requested merging to main. Ticket
closed with the original telegraph work and the appended shared-movement/traversal fixes.

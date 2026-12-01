# T-082: Ninja tools 1: tool data, ammo, kunai and shuriken

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-082-ninja-tools-kunai-shuriken`
- **Depends on:** T-080, T-081

## Goal

Add ninja tools as data, the shared ammo system, and the two throwing tools. Testers can then
play X → Y → X chains and throw, pick up and recharge kunai and shuriken.

## May touch

- `game/core/data/`: a new `NinjaToolDef`
- `game/core/combat/`: the new ammo component, tool projectiles
- `game/data/tools/` (new)
- `game/actors/player/player_controller.gd`, `player_animator.gd`
- `game/jutsu/shapes/`: only to reuse the projectile collision setup
- `game/ui/combat_hud.*`: an ammo readout
- `game/tests/`

## Done when

- [x] **`NinjaToolDef`** resource (`.tres` per tool): link move, B action, ammo count, recharge
  time per item, projectile settings. Adding a tool needs no change to `game/core/`.
- [x] **Ammo component (pure, tested):**
  - each thrown item has its own recharge timer, started on throw;
  - picking an item up skips the rest of its timer;
  - an item stuck in an enemy returns when that enemy is hit or dies.
- [x] **Kunai:** 3 ammo, about 3–4 s recharge each. Y is a stronger melee link; B throws a kunai
  that sticks in enemies.
- [x] **Shuriken:** 6–8 ammo, about 1.5–2 s recharge each. Y is a quick slash; B throws rapidly.
- [x] **Floor pickup:** missed items land on the floor and are picked up by walking over them,
  with a small pull radius.
- [x] **Hits:**
  - Links and throws are **direct** hits: they build chakra and apply stacks (T-081).
  - Throws use left-stick aim and aim assist.
  - Projectiles use the existing generous-against-enemies, small-against-world collision.
- [x] **Chain:** X → Y → X and X → B → X resume at light 2 (T-080's chain hooks).
- [x] An ammo readout on the HUD (placeholder is fine).
- [x] The tool is selectable in the run picker; checked in the Shader Lab and the arena.

## Notes

- 2026-11-30 (Codex): started in `C:/Users/Spenc/Projects/PixelMages-T-082`.
  T-080 and T-081 implementations are merged on main; their remaining human checks stay
  tracked on those tickets. Placeholder moves here; authored clips remain Claude's lane.

- Placeholder animations and meshes are fine: reuse existing strike clips for the links, and
  primitive meshes for the projectiles.
- The mark over enemies with a stuck item is round 2.

## Outcome and review (Codex, 2026-11-30)

Implemented on `codex/T-082-ninja-tools-kunai-shuriken`, isolated worktree
`C:/Users/Spenc/Projects/PixelMages-T-082`.

- `NinjaToolDef` owns read-only move, ammo and projectile tuning; definitions resolve by
  filename under `data/tools/`. Kunai has 3 items / 3.5 s, shuriken has 8 / 1.75 s.
- `ToolAmmo` owns independent per-item timers and unique pickup tokens. Recharge starts at
  projectile release, so cancelling startup spends nothing. Old pickups cannot restore new
  throws or another tool's items.
- `ToolCombatRouter` shares phase timing and the one-slot input buffer with the light chain;
  accepted tools leave the light position unchanged. X > Y > B input priority is preserved.
- Throws sweep separate enemy/world volumes and require line of sight to the target, so a
  generous enemy volume cannot reach through a thin wall. Misses fall and pull toward nearby
  players along a clear path. Stuck items return on another direct/jutsu hit, any killing hit,
  host removal, or their own recharge; their impact never retrieves itself unless it kills.
- `HitResolution.report()` adds only the step-8 stuck-item return hook. Tool links and throws
  use direct hit classes, active enhancement tags and normal chakra flow.
- Player simulation owns ammo and projectile time before local hit-stop scaling. Lab pause,
  speed and substeps therefore control both; the lab's generic child tick cannot double-step
  projectiles. Death, player removal and tool selection clean up outstanding projectiles.
- HUD ammo updates through signals. Both existing run pickers select working kunai/shuriken.
  Links/throws reuse existing palm clips and primitive projectile meshes; authored tool clips
  remain T-096 to T-099. No model/rig or render-adapter edits.

Validation:
- Godot 4.7.2 headless import passes, including new class registrations and `.uid` files.
- Full GUT: **363/363 passed**, 8,605 assertions (25 new tests).
- Scene integration tests instantiate the real Shader Lab and arena, exercise both run picks,
  throw/recharge and the arena ammo HUD; Shader Lab pause is covered. This is automated scene
  verification; a human controller/feel check is still useful before merging.
- `git diff --check` passes.
- Independent read-only agent review (`review_t082`) completed with no remaining actionable
  findings after fixes to close-wall occlusion and simulation/lifecycle ownership.
- Existing suite warning remains: the legacy jutsu-shape test reports two unfreed children.

Review notes and follow-up:
- The Shader Lab's manual Reset retains the current tool inventory/throws; player death clears
  them. Full scene respawn starts fresh.
- Existing selection-only/pending wording in `game/render/run_picker.gd` and
  `game/render/shader_lab_controller.gd` is stale now. Those files are outside this ticket's
  May touch list, so no edits were made there; a narrow follow-up scope expansion can correct
  the legends.
- Human merges. Leave this ticket in review until then. Per the lane dependency rule, T-083
  starts after T-082 is merged; T-063 follows T-083.
- 2026-11-30 (claude, review and merge): reviewed against the done criteria and merged to main
  at the human's request.

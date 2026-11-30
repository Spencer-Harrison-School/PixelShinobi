# T-082: Ninja tools 1: tool data, ammo, kunai and shuriken

- **Owner:** codex
- **Status:** todo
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

- [ ] **`NinjaToolDef`** resource (`.tres` per tool): link move, B action, ammo count, recharge
  time per item, projectile settings. Adding a tool needs no change to `game/core/`.
- [ ] **Ammo component (pure, tested):**
  - each thrown item has its own recharge timer, started on throw;
  - picking an item up skips the rest of its timer;
  - an item stuck in an enemy returns when that enemy is hit or dies.
- [ ] **Kunai:** 3 ammo, about 3–4 s recharge each. Y is a stronger melee link; B throws a kunai
  that sticks in enemies.
- [ ] **Shuriken:** 6–8 ammo, about 1.5–2 s recharge each. Y is a quick slash; B throws rapidly.
- [ ] **Floor pickup:** missed items land on the floor and are picked up by walking over them,
  with a small pull radius.
- [ ] **Hits:**
  - Links and throws are **direct** hits: they build chakra and apply stacks (T-081).
  - Throws use left-stick aim and aim assist.
  - Projectiles use the existing generous-against-enemies, small-against-world collision.
- [ ] **Chain:** X → Y → X and X → B → X resume at light 2 (T-080's chain hooks).
- [ ] An ammo readout on the HUD (placeholder is fine).
- [ ] The tool is selectable in the run picker; checked in the Shader Lab and the arena.

## Notes

- Placeholder animations and meshes are fine: reuse existing strike clips for the links, and
  primitive meshes for the projectiles.
- The mark over enemies with a stuck item is round 2.

# T-110: Hades-style taijutsu targeting, longer reach and air-force attack effects

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-110-taijutsu-range-lock-and-air-force`
- **Depends on:** T-108

## Goal

Make taijutsu more forgiving and satisfying by at least doubling its effective reach, selecting the nearest eligible enemy in a broad forward cone or a close full-circle zone, and visibly carrying the force of each kick or palm strike from the limb toward the enemy. Retain the existing impact effect on the enemy.

## Targeting contract

For the move being started, let **R** be its authored maximum attack range, measured horizontally from the player:

- The outer zone is a **120-degree total cone** centered on the requested facing (60 degrees to either side), extending to R.
- The inner zone is a **360-degree circle of radius 0.5 R**. An enemy in this circle can be selected even behind the player; turn the player to face it when the attack starts.
- Eligible targets are the union of those zones. Select the **nearest enemy**, with deterministic tie-breaking. Close targets naturally take priority over farther targets in the front cone; angle does not outrank distance within the eligible set.
- Acquire/commit the direction at attack start; each next chain move can choose a new target. With no target, attack in the requested direction as normal.
- Derive targeting range, actual damage reach and VFX extent from the same authored move data. A stationary eligible target at maximum range must be hittable; selection must not promise a hit beyond the damage volume.

## May touch

- `game/core/data/taijutsu_style.gd`, `taijutsu_move.gd` (exported targeting, reach and visual tuning)
- `game/core/combat/taijutsu_selector.gd`, `melee_hitbox.gd` (pure target selection and authoritative contact volumes)
- `game/actors/player/player_controller.gd`, `player_animator.gd` (target acquisition/facing and presentation integration)
- `game/data/taijutsu/` (Wind Step and Gentle Palm resources)
- `game/render/vfx/` and `game/render/shaders/` (taijutsu air-force effects and their resources)
- `game/render/shader_lab_controller.gd`, `shader_lab_combat_preview.gd`, `shader_lab_review.gd` (existing lab range/targeting inspection and capture helpers)
- `game/tests/` and generated `.uid` files
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [ ] Measure and record the existing effective reach of each Wind Step and Gentle Palm light-chain move. Give each at least **2x its current effective reach**, using exported resource tuning. Do not merely double the existing assist-search radius while leaving hit reach unchanged.
- [ ] Implement the targeting contract above for both styles: front cone through full range, close 360-degree selection through half range, nearest eligible target, and immediate facing toward the acquired target at move start.
- [ ] Filter dead/invalid/untargetable enemies and respect world obstruction; no lock or extended pressure hit through walls. Preserve attack commitment, chain order, input buffering and defensive cancels. Existing aim-assist disable/strength settings have a coherent documented behavior.
- [ ] Keep the player's footwork and authored kick/palm identity. Extra reach comes from the strike's pressure/air force extending beyond the limb, rather than a large teleport or hidden movement toward the enemy.
- [ ] Build better attack-effect shaders, using the weapon trails as a quality reference: a readable kick sweep or palm pressure burst starts at the actual striking limb and extends outward along the committed attack direction toward the target/range endpoint. It should look like the limb is pushing air.
- [ ] Effects communicate the attack's actual striking distance and width at gameplay zoom, including on a miss. Their timing follows startup/contact/recovery, with restrained persistence and clean cancellation; visual effects do not own damage or targeting.
- [ ] Keep the existing enemy impact/contact effects, hit stop, reactions, chakra flow and enhancement behavior. The limb and extended-force volume are one direct taijutsu attack with shared hit identity, so overlapping visual/contact paths cannot double-hit a target.
- [ ] Shared selector/hitbox changes do not unintentionally widen tool links/throws, enemy attacks or jutsu. Check both styles, all chain moves, tools between light inputs, and attack-speed modifiers.
- [ ] Pure tests cover cone edges, half-range rear/side targets, exact maximum range, just-outside boundaries, nearest-target and tie selection, target removal, no-target behavior and blocked targets. Scene integration verifies turning plus actual contacts at the new range without duplicate damage.
- [ ] Extend the existing Shader Lab to inspect the cone, inner circle and actual hit reach; verify the same behavior and readable air-force/impact effects in the arena. No standalone test scene.
- [ ] Full GUT and import pass; provide Shader Lab/arena captures and independent review before merge.

## Notes

- Requested by the human on 2026-12-01. This is a future implementation ticket; no targeting, taijutsu range or air-force effect changes are implemented during ticket creation.
- Decision 48 records the requested departure from the locked design's narrow assist cone. Locked design docs remain unchanged until reconciliation.
- This is a shared taijutsu targeting/range/VFX-system pass over existing moves, not a new ability or a change to their damage/chakra balance. Keep each move's reach/visual shape data-driven and preserve the distinction between the kick and palm styles.
- Source metaphor: the physical kick/palm pushes a short blast of air toward the enemy, with the familiar impact effect still appearing at contact.

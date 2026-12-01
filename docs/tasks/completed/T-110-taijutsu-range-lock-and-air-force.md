# T-110: Hades-style taijutsu targeting, longer reach and air-force attack effects

- **Owner:** claude (reassigned from codex at the human's request, 2026-12-01)
- **Status:** done
- **Branch:** `claude/T-110-taijutsu-range-lock-and-air-force`
- **Depends on:** T-108

## Goal

Make taijutsu more forgiving and satisfying by at least doubling its effective reach, selecting the nearest eligible enemy in a broad forward cone or a close full-circle zone, and visibly carrying the force of each kick or palm strike from the limb toward the enemy. Retain the existing impact effect on the enemy.

## Targeting contract

For the move being started, let **R** be its authored maximum attack range, measured horizontally from the player:

- The outer zone is a **225-degree total cone** centered on the requested facing (112.5 degrees to either side), extending to R.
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

- [x] Measure and record the existing effective reach of each Wind Step and Gentle Palm light-chain move. Give each at least **2x its current effective reach**, using exported resource tuning. Do not merely double the existing assist-search radius while leaving hit reach unchanged.
- [x] Implement the targeting contract above for both styles: front cone through full range, close 360-degree selection through half range, nearest eligible target, and immediate facing toward the acquired target at move start.
- [x] Filter dead/invalid/untargetable enemies and respect world obstruction; no lock or extended pressure hit through walls. Preserve attack commitment, chain order, input buffering and defensive cancels. Existing aim-assist disable/strength settings have a coherent documented behavior.
- [x] Keep the player's footwork and authored kick/palm identity. Extra reach comes from the strike's pressure/air force extending beyond the limb, rather than a large teleport or hidden movement toward the enemy.
- [x] Build better attack-effect shaders, using the weapon trails as a quality reference: a readable kick sweep or palm pressure burst starts at the actual striking limb and extends outward along the committed attack direction toward the target/range endpoint. It should look like the limb is pushing air.
- [x] Effects communicate the attack's actual striking distance and width at gameplay zoom, including on a miss. Their timing follows startup/contact/recovery, with restrained persistence and clean cancellation; visual effects do not own damage or targeting.
- [x] Keep the existing enemy impact/contact effects, hit stop, reactions, chakra flow and enhancement behavior. The limb and extended-force volume are one direct taijutsu attack with shared hit identity, so overlapping visual/contact paths cannot double-hit a target.
- [x] Shared selector/hitbox changes do not unintentionally widen tool links/throws, enemy attacks or jutsu. Check both styles, all chain moves, tools between light inputs, and attack-speed modifiers.
- [x] Pure tests cover cone edges, half-range rear/side targets, exact maximum range, just-outside boundaries, nearest-target and tie selection, target removal, no-target behavior and blocked targets. Scene integration verifies turning plus actual contacts at the new range without duplicate damage.
- [x] Extend the existing Shader Lab to inspect the cone, inner circle and actual hit reach; verify the same behavior and readable air-force/impact effects in the arena. No standalone test scene.
- [x] Full GUT and import pass; provide Shader Lab/arena captures and independent review before merge.

## Notes

- Requested by the human on 2026-12-01. This is a future implementation ticket; no targeting, taijutsu range or air-force effect changes are implemented during ticket creation.
- Decision 48 records the requested departure from the locked design's narrow assist cone. Locked design docs remain unchanged until reconciliation.
- This is a shared taijutsu targeting/range/VFX-system pass over existing moves, not a new ability or a change to their damage/chakra balance. Keep each move's reach/visual shape data-driven and preserve the distinction between the kick and palm styles.
- Source metaphor: the physical kick/palm pushes a short blast of air toward the enemy, with the familiar impact effect still appearing at contact.

## Outcome (claude, 2026-12-01)

Full GUT and import pass (518 tests). The "freed object" errors from `WaterPrisonShape` and `StormRushShape` teardown also happen on `main`, and their count varies from run to run. Captures are done. The 225-degree follow-up validation and independent review are recorded below.

### Reach: measured, then at least doubled

`game/tests/measure_t110_reach.gd` binary-searches the farthest stationary sparring partner that the real player move hits. It measures enemy center distance straight ahead, with assist off and the move's own step included.

| Move | Before | `pressure_reach` R | After (measured) | Ratio |
|---|---|---|---|---|
| Wind Step `light_1` (mawashi geri R) | 1.74 m | 3.5 m | 3.85 m | 2.21x |
| Wind Step `light_2` (mawashi geri L) | 1.74 m | 3.5 m | 3.85 m | 2.21x |
| Wind Step `light_3` (ushiro mawashi geri) | 2.17 m | 4.4 m | 4.75 m | 2.19x |
| Gentle Palm `gp_opening_palm` | 1.53 m | 3.1 m | 3.45 m | 2.25x |
| Gentle Palm `gp_piercing_palm` | 1.77 m | 3.6 m | 3.95 m | 2.23x |
| Gentle Palm `gp_double_palm` | 1.67 m | 3.4 m | 3.75 m | 2.25x |

"After" is R plus the enemy's body radius. R alone is already at least 2x "before", and the tests assert that.

### How it works

- **Data (`TaijutsuMove`, group "Reach and air force"):** `pressure_reach` is R. Also `pressure_width`, `pressure_height`, `pressure_start`, `air_force_shape` (kick sweep or palm burst), `air_force_sweep` (crossing side), `air_force_travel` and `air_force_linger`. `pressure_reach = 0` (the default) keeps a move limb-only, so every ninja-tool move is unchanged. `TaijutsuStyle` adds `lock_cone_degrees = 225` and `lock_inner_fraction = 0.5`. Validation rejects bad pressure data.
- **Selection (`TaijutsuSelector.lock_target`, pure):** an enemy is eligible in the 225-degree front cone out to R, or anywhere within R/2. Both edges are inclusive. The nearest eligible enemy wins. A tie within 1 mm goes to the smaller angle from the requested direction, then to the lower index. An optional `is_clear` callback rejects blocked candidates, checking nearest first. The lock is acquired at move start, and every chain move chooses again. The player faces the target fully and immediately.
- **Eligibility (`PlayerController.is_lockable`):** an enemy must be alive (not a `Grunt` in `DEAD`), on the enemy collision layer, not queued for deletion, and not opted out by an `is_targetable()` method. A ray at chest height must not cross world geometry (layer 1).
- **Damage volume (`MeleeHitbox.pressure_box`):** one unscaled lane box from `pressure_start` out to R along the committed direction. It is anchored where the strike started, so selection, damage and VFX all measure R from the same point. The lane is cut short where a wall stands (`_clear_reach`), and each pressure hit needs a clear sight line. Limb boxes and the lane go through one query and one `RehitTracker`, with one attack id per swing, so an enemy can't be hit twice.
- **Timing (gameplay owns it):** the lane grows from contact with the authored `air_force_travel` curve (`TaijutsuMove.pressure_extent`). A far enemy is hit on the frame the air reaches it. The VFX reads the same function, so its front crosses the enemy on that frame. The first capture pass showed the far enemy flashing before the effect arrived, which is why I changed this.
- **No hidden chase:** `TaijutsuSelector.pressure_pull` keeps T-065's small step adjustment only for enemies the step itself can reach. For a far enemy there is no pull; the air carries the reach. Footwork and authored travel are unchanged.
- **Aim-assist settings:** see the `aim_assist_strength` doc comment.
  - With assist disabled, or strength 0: no lock and no pull. The strike still carries its full R in the requested direction.
  - With strength above 0: the full lock, and strength scales only the startup pull.
  - Tool moves keep the T-065 assist exactly.

### Air-force effect

`render/vfx/taijutsu_air_force_vfx.gd` and `render/shaders/taijutsu_air_force.gdshader` draw a fan from the striking limb (sampled at contact) to the reach endpoint, at the full lane width. The style is ink and paper like the blade trails: pale air with ink outlines, hard edges and ordered-dither alpha.

- **Kicks:** a crescent front leaning toward the sweep side, with curved streamlines.
- **Palms:** a bowed push front with concentric pressure rings.
- **Range readout:** ink rails show the width, and a reach-cap line appears as the front lands, including on a miss.
- **Timing:** nothing shows in startup. The front follows the gameplay front. The spent air lingers for `air_force_linger` with stepped fade. A dash, hit, weave, channel or death fades it within 0.05 s. A style change clears it.
- **Kept as before:** impact feedback, hit stop, reactions, chakra flow and enhancement. A hit carried by the air places the impact on the near side of the enemy's body instead of at the limb.

### Shader Lab and captures

Combat mode has a new **Show taijutsu reach** check:

- amber: the 225-degree cone to R
- cyan: the 360-degree circle at R/2
- white: the real, wall-capped hit lane of the strike under way
- red: the locked enemy

The Target range slider now goes to 5 m. Captures from `game/tests/capture_t110_taijutsu.gd` are in `C:/Users/Spenc/Projects/PixelMages-T110-captures`. They cover the Shader Lab with the overlay and the arena, at front and landed frames, for a kick lock at 35 degrees, a back-kick lock, a palm lock and a palm miss. Front/landed comparison sheets are in its `sheets/` folder.

### Tests

`tests/core/test_taijutsu_target_lock.gd` has 25 tests.

- **Pure:** cone edges, rear and side targets at half range, exact R and just outside it, nearest and tie selection, removal, no target, blocked targets, the pull, lane geometry and data validation.
- **Scene:** every move of both styles hits at exactly R and misses at R + 0.45 m. Limb and air overlap without a double hit. A rear lock turns the player and lands. A cone-edge target at R is locked and hit. Each chain move relocks. Dead and off-layer enemies are never locked. Walls block both the lock and the air. Assist-off reach works. Attack speed is covered. A far hit lands after a near one and within the front's travel. Tool moves between light inputs get no air lane.
- **VFX:** extent, origin at the limb, no startup flash, linger end, and cancel.

Two existing tests now reflect the new contract:

- `test_enemy_outside_cone_is_ignored` uses 2.5 m, because 1.5 m is inside the new half-range circle.
- The Wind Step flyback test checks that flyback clears every pre-T-110 limb reach, and that the follow-up's air lands only within its reach.

### For the reviewer

- `data/taijutsu/*.tres` now carry the new pressure fields. The locked combat doc section 2 still describes the old narrow cone; decision 48 covers the change until the docs are reconciled.
- The kick sweep sides are authored as `light_1` +1, `light_2` -1 and `light_3` -1 (the spinning back kick crosses left to right). Flip them in data if the clips read the other way.

## Human-requested snap-angle follow-up (2026-12-01)

- User requested a 225-degree total taijutsu snap sector on main, widening the original 120-degree sector to 112.5 degrees either side of facing. Applied to both Wind Step and Gentle Palm, with explicit authored resource values and the default kept aligned.
- Half-range full-circle targeting, nearest selection, obstruction, attack reach and gameplay timing remain unchanged. Shader Lab overlay reads the style value; its tooltip now reports 225 degrees.
- Follow-up branch: `codex/T-110-snap-225` (separate worktree, preserving the original implementation branch).
- Boundary regressions now cover full-range targets at both inclusive 112.5-degree edges, rejection at 112.6 degrees, both sides/rear quarters, and real Wind Step/Gentle Palm contacts at opposite edges. The older outside-cone fixture now uses a 121-degree enemy beyond the inner circle.
- Independent review `review_t109` found no actionable findings in the angle follow-up, including final tooltip/fallback consistency and the corrected older test fixture.
- Forward+/Vulkan captures from the existing helper show widened-edge strikes locking and landing in both Shader Lab and arena. Captures are in `C:/Users/Spenc/AppData/Local/Temp/t110-snap225-captures`; no graphical script errors, same pre-existing shutdown texture warnings.
- Follow-up validation: Godot 4.7.2 import passed; full GUT **525/525 tests, 9,817 assertions**. Human explicitly requested this tuning on main; merged after independent review. Ticket closed with both the original implementation and snap-angle follow-up on main.

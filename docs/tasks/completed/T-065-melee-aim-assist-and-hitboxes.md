# T-065: Melee aim assist and forgiving player hitboxes

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-065-melee-aim-assist`
- **Depends on:** T-060

## Goal

When the player is slightly off target, hits should still connect, because rewarding their
intent feels better. This must not take away the need to position (the talk's "purposeful
action" pillar). Player attacks get generous hitboxes; enemy attacks get precise ones.

## What we have now

`melee_direction()` is the right stick if held, else facing. The style's context cone (50°,
3.5 m) only picks which move to play; it doesn't steer the strike. Each move has one hitbox box.

## May touch

- `game/core/combat/melee_hitbox.gd`, `taijutsu_selector.gd`, `game/core/data/taijutsu_move.gd`,
  `taijutsu_style.gd`, `game/core/data/jutsu_def.gd` (collision fields only)
- `game/actors/player/player_controller.gd`, `game/actors/enemies/` (enemy hitboxes)
- `game/tests/`
- `docs/tasks/in-progress/T-065-melee-aim-assist-and-hitboxes.md`, `docs/tasks/README.md`

## Done when

- [x] At move start, the strike direction snaps toward the best target inside an assist cone.
      The cone angle and range are exported, with a player setting for strength (accessibility),
      and assist can be turned off.
- [x] Magnetism is limited: at most a small, per-move pull during startup, never a dash to the
      target. It's supported by the move's own forward step (`lunge` and `travel_curve`), so the
      character never slides.
- [x] Player strikes can have more than one hitbox per move and lean generous. Enemy attack
      hitboxes are tightened, and a test checks a near miss doesn't hurt the player.
- [x] Projectiles have separate volumes for hitting enemies (generous), the environment (small,
      so they don't snag) and breakables.
- [ ] Headless import and the full GUT suite pass (done: 218/218). The human checks with a
      controller (pending).

## Outcome (claude, 2026-11-29)

- **Assist:** `TaijutsuSelector.assist_target` / `assist_direction` (pure). At move start the
  player turns the requested direction toward the best enemy inside `TaijutsuStyle`
  `assist_cone_degrees` (35°) and `assist_range` (3 m). Best = closest to the aimed direction,
  distance only breaking near-ties, so a deliberate aim at a farther enemy is kept. Chained
  moves still respect `pivot_degrees`. Player settings on `PlayerController`:
  `aim_assist_enabled` and `aim_assist_strength` (0–1, default 0.75).
- **Magnetism:** `TaijutsuMove.magnetism` (default 0.25 m) caps how much
  `TaijutsuSelector.magnetism_pull` may stretch or shorten the startup step so the primary box
  lands on the target. The cap is also never more than the move's own startup travel, it
  scales with assist strength, and it is zero for moves with no lunge. The pull is spread over
  startup in step with `travel_at()` (so it follows `travel_curve`), which means it only moves
  the character while the move itself steps.
- **Player hitboxes:** `TaijutsuMove.extra_hitboxes: Array[AABB]` (same local frame as
  `hitbox_offset`) and `TaijutsuStyle.hitbox_scale` (1.2) on every player box.
  `MeleeHitbox.move_boxes` builds them. No move data was changed; authoring extra boxes for
  specific moves is a tuning pass.
- **Enemy hitboxes:** the grunt's reach went from 0.8 to 0.75 m (center to center), and it
  must be inside a 40° arc in front of the locked lunge direction (`GruntProfile.hit_radius`,
  `hit_arc_degrees`, `Grunt.hit_connects`). A sidestep out of the lane, or standing just past
  the tip, is now a clean miss (`test_enemy_near_miss_does_not_hurt_player`).
- **Projectiles:** the bullet has three volumes sized from new `JutsuDef` collision fields:
  enemies `enemy_hit_scale` 1.4×, world `world_hit_scale` 0.5×, breakables
  `breakable_hit_scale` 1.0×, all of rank size. Breakables are new collision layer 6
  (`JutsuShape.LAYER_BREAKABLES`, group `breakables`, take hits through `take_hit`). No
  breakable props exist yet.
- **Outside the file list:** `game/jutsu/shapes/bullet.gd` and `jutsu_shape.gd` had to change
  for the projectile criterion (the volumes live on the shape). Both are in Claude's default
  ownership and no other agent had them open. The reviewer should confirm this is fine.
- **Tests:** `game/tests/core/test_melee_aim_assist.gd` (14 tests).
- **For the controller check:** light strikes with an enemy ~20–30° off your facing should
  turn onto it. Set `aim_assist_enabled` off on the Player to compare. Grunt lunges should miss
  when you sidestep at the last moment.
- 2026-11-29 (claude, T-077): merged into `main` (66a79de). Kept in review only for the human's
  controller check in the arena. Move it to `completed/` when that's done.

- 2026-11-30 (Codex, T-080): switching requested direction to left-stick/facing. Preserving assist and magnetism; strikes commit at start. Based on merged main in isolated T-080 worktree.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.

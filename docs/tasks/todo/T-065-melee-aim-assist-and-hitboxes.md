# T-065: Melee aim assist and forgiving player hitboxes

- **Owner:** claude
- **Status:** todo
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
- `docs/tasks/todo/T-065-melee-aim-assist-and-hitboxes.md`, `docs/tasks/README.md`

## Done when

- [ ] At move start, the strike direction snaps toward the best target inside an assist cone.
      The cone angle and range are exported, with a player setting for strength (accessibility),
      and assist can be turned off.
- [ ] Magnetism is limited: at most a small, per-move pull during startup, never a dash to the
      target. It's supported by the move's own forward step (`lunge` and `travel_curve`), so the
      character never slides.
- [ ] Player strikes can have more than one hitbox per move and lean generous. Enemy attack
      hitboxes are tightened, and a test checks a near miss doesn't hurt the player.
- [ ] Projectiles have separate volumes for hitting enemies (generous), the environment (small,
      so they don't snag) and breakables.
- [ ] Headless import and the full GUT suite pass. The human checks with a controller.

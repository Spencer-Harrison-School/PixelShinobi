# T-063: Readable enemy telegraphs, threat hierarchy and recovery

- **Owner:** codex
- **Status:** todo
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
- `docs/tasks/todo/T-063-enemy-telegraphs-and-recovery.md`, `docs/tasks/README.md`

## Done when

- [ ] Each enemy attack has a wind-up pose that shows what follows (strike, sweep, lunge,
      projectile, area). It reads from the silhouette at game zoom without the colour flash.
- [ ] A pre-attack sound cue per attack, louder or deeper for more dangerous attacks. It works
      for enemies off screen or hidden behind effects. Chakra gathering gets its own cue for
      enemy jutsu.
- [ ] A threat hierarchy in data (minor, strong, special, boss), so the most dangerous attack
      on screen is the loudest and clearest. Not every attack gets the same drama.
- [ ] Recovery is part of the attack's motion (overextended, off balance, slow to re-guard),
      not a still pose plus a hidden timer.
- [ ] Almost all player attacks start faster than enemy attacks, so the player can interrupt an
      enemy wind-up. This is checked by a test over the data.
- [ ] Hooks for higher ranks (feints, delayed or varied timing, shorter recovery) as `EnemyDef`
      data, unused for now.
- [ ] Headless import and the full GUT suite pass.

## Notes

- Enemy clips aim to be easy to read, not satisfying. Timing rules in [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md), section 8.
- 2026-11-29 (claude, T-077): `grunt_test_room.tscn` and the enemy reaction lab were removed.
  Tune single telegraphs in the Shader Lab (Fluid Combat mode, sparring partner AI on). Check
  the threat hierarchy with a full wave in the arena. Add any new lab controls to the Shader Lab.

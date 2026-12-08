# T-139: Golden move: Gentle Palm finisher through the four gates

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-139-golden-move-double-palm`
- **Depends on:** T-138, T-127

## Goal

Rebuild `gp_double_palm` (the third hit of the Gentle Palm chain) through the four gates of
decision 60, with the human signing off each one. The result is the reference every later move
is tuned against, and the answer to "the combo lacks oomph".

## May touch

- `art/characters/ronin_shinobi/` (the clip's source script) and the generated
  `game/actors/player/model/shinobi_mage.glb` (re-export only, never hand-merged)
- `game/data/taijutsu/gentle_palm.tres` (this move's timing, travel and reaction fields)
- `game/data/vfx/`, `game/data/combat/` feedback resources used by this move
- `docs/animation_notes/gp_double_palm.md`
- This ticket and `docs/tasks/README.md`

## Gates

| Gate | Delivered | Human sign-off |
|---|---|---|
| 1. Key poses | Pose sheet: anticipation, contact, follow-through | pending |
| 2. Blocking | Stepped clip in the lab, hit stop on, against the dummy | pending |
| 3. In-betweens | Arcs, overlap, overshoot and settle | pending |
| 4. Polish | Smear, effects, sound, enemy reaction | pending |

## Done when

- [ ] All four gates are signed off, in order.
- [ ] The finisher reads as the chain's payoff: a stronger reaction class and more commitment
      than lights 1 and 2.
- [ ] Its start pose fits the end of `gp_piercing_palm`.
- [ ] Contact and recovery points are measured in review mode, not guessed.
- [ ] Tests pass. Checked in the Shader Lab and the arena.

## Notes

- If the gates work here, lights 1 and 2 follow as their own tickets.

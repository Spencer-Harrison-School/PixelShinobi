# T-086: Nature jutsu: Furnace Breath, Water Prison and Storm Rush

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-086-nature-jutsu`
- **Depends on:** T-081, T-084

## Goal

Replace Wall and Martial Infusion with one big jutsu per nature:
- each jutsu uses up the stored power words when cast;
- jutsu hits count as hits for the enhancement rules.

## May touch

- `game/jutsu/` (shapes, spawner)
- `game/core/weave/jutsu_cast.gd`
- `game/core/data/jutsu_def.gd`
- `game/data/jutsu/`, `game/data/natures/`
- `game/actors/player/player_controller.gd`: channelled-jutsu state
- `game/tests/`

## Done when

- [ ] **The cast:**
  - a slot press spends chakra;
  - `JutsuCast` carries the power words it used up;
  - Might scales damage and Reach scales radius, width or length.
- [ ] **Loadout:** the jutsu slot is chosen by nature. Wall and Martial Infusion leave the
  loadout, and their data can stay.
- [ ] **Fire: Furnace Breath**
  - a 3 s flame stream from the character's front;
  - the player **keeps walking** with the left stick;
  - the stream follows facing at a **slowed turn rate** (exported);
  - rapid hits stunlock and add up to high damage;
  - the dash ends it.
- [ ] **Water: Water Prison**
  - traps enemies in floating water spheres for 3 s: trapped state, stunned, damage ticks;
  - targeting per T-079, or an area at the aim point if T-079 leaves it open.
- [ ] **Lightning: Storm Rush**
  - zips through up to about 6 enemies (exported), with low contact damage;
  - the player is invulnerable during the rush;
  - an aftershock stuns each enemy for 3 s.
- [ ] **Hit classes:**
  - jutsu hits are the jutsu class: they add stacks and trigger enhancement effects;
  - ticks and aftershocks follow T-079 (after-effects unless it says otherwise).
- [ ] Chakra costs are exported, with starting guesses recorded in Notes.
- [ ] Placeholder VFX are fine. Checked in the arena for each nature, with and without power
  words.

## Notes

Record playtest notes on the costs and on how each jutsu works with its enhancement.

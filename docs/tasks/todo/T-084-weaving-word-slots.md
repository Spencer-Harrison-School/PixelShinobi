# T-084: Weaving v0.5: three word slots, enhancement words and power words

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-084-weaving-word-slots`
- **Depends on:** T-080

## Goal

Replace the single active chakra word with v0.5's three word slots:
- one nature enhancement, lasting 30 s;
- two power words (Might, Reach), stored until the next jutsu uses them both up.

## May touch

- `game/core/combat/chakra_word_state.gd`, `chakra_word_effects.gd`
- `game/core/weave/`
- `game/core/data/chakra_word_def.gd`
- `game/data/chakra_words/`
- `game/actors/player/player_controller.gd`, `overhead_weave_display.gd`
- `game/ui/combat_hud.*`
- `game/tests/core/`

## Done when

- [ ] **Word slots (pure, tested):**
  - 1 enhancement slot with a 30 s timer; weaving it again refreshes the timer;
  - 2 power-word slots; a new power word replaces the oldest when both are full;
  - a method that uses up both power words and returns them for a cast;
  - death or a nature change clears everything.
- [ ] **Word data:**
  - Each nature's enhancement word keeps its current recipe (Fire ↑ → ↑, Water ← ↓ →,
    Lightning → ↑ →). Its effect is replaced by T-085.
  - **Might** (↓ ↓ ↑) and **Reach** (← → ←) are generic power-word resources: a damage
    multiplier and a range multiplier.
- [ ] **Doubling:** the same power word twice applies double strength, capped by an exported
  value.
- [ ] **Weaving costs no chakra.** Whether a fizzle still costs 2 is left as an exported value
  (open in design §11).
- [ ] **The old buffs are gone:** Blaze Detonation, Abyssal Cleave, Volt Velocity, Iron Bastion
  and Rending Squall no longer apply. `ChakraWordEffects` is emptied or removed.
- [ ] **HUD:** shows the enhancement and its time left, and the two stored power words.
  Placeholder is fine.
- [ ] Tests pass headless; checked in the Shader Lab and the arena.

## Notes

The enhancement only needs to report "active" for T-085 to read. Applying power words to a jutsu
is T-086.

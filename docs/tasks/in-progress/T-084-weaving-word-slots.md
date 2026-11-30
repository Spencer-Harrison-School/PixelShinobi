# T-084: Weaving v0.5: three word slots, enhancement words and power words

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-084-weaving-word-slots`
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

- [x] **Word slots (pure, tested):**
  - 1 enhancement slot with a 30 s timer; weaving it again refreshes the timer;
  - 2 power-word slots; a new power word replaces the oldest when both are full;
  - a method that uses up both power words and returns them for a cast;
  - death or a nature change clears everything.
- [x] **Word data:**
  - Each nature's enhancement word keeps its current recipe (Fire ↑ → ↑, Water ← ↓ →,
    Lightning → ↑ →). Its effect is replaced by T-085.
  - **Might** (↓ ↓ ↑) and **Reach** (← → ←) are generic power-word resources: a damage
    multiplier and a range multiplier.
- [x] **Doubling:** the same power word twice applies double strength, capped by an exported
  value.
- [x] **Weaving costs no chakra.** Whether a fizzle still costs 2 is left as an exported value
  (open in design §11).
- [x] **The old buffs are gone:** Blaze Detonation, Abyssal Cleave, Volt Velocity, Iron Bastion
  and Rending Squall no longer apply. `ChakraWordEffects` is emptied or removed.
- [x] **HUD:** shows the enhancement and its time left, and the two stored power words.
  Placeholder is fine.
- [x] Tests pass headless; checked in the Shader Lab and the arena.

## Notes

The enhancement only needs to report "active" for T-085 to read. Applying power words to a jutsu
is T-086.

## Outcome

- Updated `ChakraWordDef` to `WordKind.ENHANCEMENT` (30 s) and `WordKind.POWER` (damage/range multipliers + exported doubling caps).
- Updated Fire (`Combustion`), Water (`Chakra Flow`), and Lightning (`Overcharge`) enhancement `.tres` resources (keeping recipes and 30 s duration) and added generic power-word resources `power_might.tres` (↓ ↓ ↑) and `power_reach.tres` (← → ←).
- Replaced `ChakraWordState` with the 3-slot store (1 timed enhancement + 2 FIFO power-word slots, `consume_power_words()`, `compute_multipliers()` with doubling + exported cap, `clear()` on death/nature change).
- Emptied `ChakraWordEffects` to a no-op stub and removed all v0.4 buff hooks from `PlayerController`.
- Wired `PlayerController` (`weave_fizzle_cost` export, 0-chakra weaving, `power_words_changed` signal, attaching and consuming power words on `JutsuCast` only after `chakra_bar.spend()` succeeds) and `CombatHUD` (enhancement timer + 2 power-word slot labels).
- Note on file list: updated `game/tests/render/test_shader_lab.gd` (outside initial "May touch" list) because its legacy test asserted the retired v0.4 Tide Abyssal Cleave heal buff.
- Verification: `godot --headless --path game --import` clean; full GUT suite passed (36 scripts, 290/290 tests, 8147 asserts); both `arena_main.tscn` and `shader_lab.tscn` smoke-tested headless.

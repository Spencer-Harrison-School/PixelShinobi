# T-058: Spark (lightning) becomes violet, VFX included

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-058-spark-violet`
- **Depends on:** T-053

## Goal

The nature sheet's Lightning (Raiton) is violet, while the game's Spark jutsu effects were yellow.
On 2026-11-28 the human chose violet everywhere: change the VFX to match.

## Done when

- [x] Spark's `effect_color` is violet (b58cff), the colour every jutsu shape, infusion,
      ground patch, weave display and the renderer's glow read.
- [x] No yellow is left hard-coded for Spark. The shader lab's secondary attack-shader colour is
      now pale violet.
- [x] `natures.json` is the single source: `natures_to_game.py` now writes `effect_color` too,
      at Godot's own precision.
- [x] GUT 185/185, and checked in the shader lab (Ember vs Spark mid-attack).

## Notes

- The legacy Shinobi palettes (`art/characters/shinobi/palettes.json`) still list a yellow Spark
  effect. Nothing in the game reads that file any more.

# T-108: Weapon Cohesion Pass (Kunai Wire Pull, Shuriken Fan, Giant Shuriken Hold & Speed, Sword 3-Hit Combo & Ink Trails)

- **Owner:** codex (continuing gemini's work at the human's request)
- **Status:** done
- **Branch:** `gemini/T-108-weapon-cohesion-pass`
- **Depends on:** T-106

## Goal

Give all four ninja tools distinct, high-juice v0.5 combat identities as specified by the human:
1. **Kunai:** Always trails a `WireRope` from the Ronin's hand; pressing Y yanks the wire to pull all enemies with stuck kunai into melee range.
2. **Shuriken:** Y shoots up to 6 shuriken in a fan spread instead of a melee slash.
3. **Giant Shuriken:** Larger model; Y is a held frontal AoE attack (arc from the right into a 45° spinning hold while Y is held, release to stop); faster throw, faster wire steering, faster return, and tighter wire with less slack.
4. **Sword:** 3-hit double-sword Y combo (1: bottom-left → top-right, 2: bottom-right → top-left, 3: double cross X-slash finisher) with exaggerated sakuga poses, juice, and ink-black + white-outline slash trails traced from the tip of each blade.

## May touch

- `art/tools/build_tools.py` & `game/actors/tools/model/` (larger giant shuriken export)
- `art/characters/ronin_shinobi/tool_clips.py` & `game/actors/player/model/shinobi_mage.glb`
- `game/core/data/ninja_tool_def.gd`, `game/core/data/animation_catalog.gd`
- `game/core/combat/ninja_tool_projectile.gd`, `game/core/combat/giant_shuriken_projectile.gd`
- `game/core/combat/tool_combat_router.gd` (scope approved by the human 2026-12-01)
- `game/actors/player/player_controller.gd`, `game/actors/player/player_animator.gd`
- `game/actors/tools/rig/` (`kunai.tres`, `sword.tres`, `giant_shuriken.tres`)
- `game/data/tools/` (`kunai.tres`, `shuriken.tres`, `giant_shuriken.tres`, `sword.tres`)
- `game/render/shaders/blade_ink_trail.gdshader`, `game/render/vfx/blade_slash_trail.gd`
- `game/tests/`
- `docs/tasks/`

## Done when

- [x] Kunai throws always display a `WireRope` attached from `Hand_L` palm to the kunai; pressing Y pulls all enemies with stuck kunai toward the player to melee range.
- [x] Shuriken Y fires up to 6 shuriken in a fan spread (spending up to 6 available ammo).
- [x] Giant Shuriken is visibly larger; Y arcs from the right into a 45°-angled spinning frontal AoE hold while Y is held (releasing Y stops the attack); throw speed, wire turn speed, and return speed are significantly faster with tighter wire slack.
- [x] Sword Y cycles a 3-hit double-sword combo (`tool_sword_strike`, `tool_sword_strike_2`, `tool_sword_strike_3`) with both `sword` and `tanto` drawn and ink-black + white-outline trails traced from both blade tips.
- [x] All clips baked into `shinobi_mage.glb`, registered in `AnimationCatalog`, visually verified in Shader Lab, and full GUT test suite passes.

## Notes

- 2026-12-01 follow-up requested by the human: giant-shuriken Y automatically stops after at most 2 seconds of active spinning in actor time (independent of attack-speed buffs); keeping Y held does not repeat it. Release and press again to start another attack. User also authorized committing and merging T-107/T-108 to main.

- Requested directly by the human on 2026-11-30 following T-106 merge.
- 2026-12-01: Codex took over the existing branch and uncommitted changes at the human's request. Original working diff backed up outside the repo. Router scope approved for held attack timing and input buffering. Unrelated audio, mocap and preview changes will be preserved.

## Outcome and validation (Codex, 2026-12-01)

- Continued Gemini's existing branch, source animation work, exported models and wire tuning. Completed player gameplay integration rather than replacing that work.
- Kunai Y yanks each distinct stuck host using its CharacterBody3D collision sweep; walls block the pull. All outstanding kunai retain a palm-to-tool wire, including floor pickups.
- Shuriken Y spends up to six currently available items at release, launches a centered fan with real models and independent recharge tokens, and has no extra melee hit. Cancelling startup spends nothing.
- Giant-shuriken Y arcs into the authored frontal hold, spins the model while held and repeats direct-hit contacts through the existing re-hit tracker. Release ends damage and enters recovery (including releases before startup connects); dash and other interrupts use normal cancellation. Router phase boundaries preserve buffers, animation recovery timing and total travel even in large/accelerated ticks.
- Sword Y cycles three authored double-blade strikes. Both jian and ninjato draw for all three; repeated buffered presses cannot skip a step. Idle resets the tool combo while tool actions preserve the taijutsu chain. Both real blade tips trace short black ribbons with white outlines during the cut. Trails clear on interruption and selection changes.
- Godot 4.7.2 headless import completed successfully; new script/shader UID files included.
- Full GUT: **493/493 passing, 9,638 assertions**, including 14 new weapon regressions. Existing animation and recharge expectations updated for the changed behavior/tuning.
- Forward+/Vulkan captures inspected in **both Shader Lab and arena** for kunai wire/yank, six-item fan, giant hold and all three sword strikes. Reproduce with `game/tests/capture_t108_weapons.gd`; PNGs are outside the repo in `C:/Users/Spenc/Projects/PixelMages-T108-captures`.
- Independent agent review (`review_t108`) completed with **no remaining actionable findings** after fixing held-release animation time, buffered held starts and aggregate travel reporting.
- Existing headless cleanup logs include null-material messages and WaterPrison freed-object casts; these also occur on the separate main-based T-107 worktree (479/479 tests pass there). Graphical capture shutdown reports the same seven texture RIDs in both worktrees. No runtime script errors in the graphical captures.
- Preserved unrelated pre-existing audio, mocap, poses, sounds and tool-preview changes; they are excluded from this ticket's commit.
- Merged into main on 2026-12-01 at the human's explicit request, after independent review of the two-second cap and verification in both scenes. T-107's small HUD follow-up is isolated on `codex/T-107-lab-hints` in `C:/Users/Spenc/Projects/PixelMages-T-107`.

## Merge outcome (2026-12-01)

The giant-shuriken active hold is capped at 2.0 actor seconds, independent of attack-speed buffs. Timeout ends damage and enters normal recovery; the same held Y input never repeats the attack. Focused weapon tests: 14/14. Full suite before merge: 493/493, 9,638 assertions. Forward+/Vulkan captures verify the hold and automatic stop in the Shader Lab and arena. Independent review found no actionable issues. Main merge: ee61e3d.

Combined main verification after merging T-107 and T-108: headless import succeeds; full GUT **493/493, 9,642 assertions** (the four extra assertions are the T-107 HUD checks). Existing cleanup warnings noted above remain.

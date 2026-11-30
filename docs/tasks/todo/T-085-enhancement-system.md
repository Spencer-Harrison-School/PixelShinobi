# T-085: Enhancement system scaffolding

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-085-enhancement-system`
- **Depends on:** T-081, T-084

## Goal

Build the shared enhancement system that the three nature tickets plug into:
- an enhancement def resource;
- the player-side rules node that receives hit results;
- the hooks each nature uses.

This ticket proves the system with a test enhancement. It doesn't build Combustion, Chakra Flow
or Overcharge themselves (T-088, T-089, T-090).

## May touch

- `game/core/combat/`: the enhancement rules node and the hook interface
- `game/core/data/`: `EnhancementDef`
- `game/data/enhancements/` (new), `game/data/chakra_words/`: linking each nature's
  enhancement word to its def
- `game/actors/player/player_controller.gd`: owning the rules node, `on_hit_resolved`, and
  stat-modifier hooks for movement and attack speed
- `game/core/combat/chakra_bar.gd`: a bonus-chakra entry point that can skip the ×0.65
  diminishing
- `game/ui/`: the pip display (from T-081), colored per nature
- `game/tests/core/`

## Done when

- [ ] **`EnhancementDef` resource:**
  - stack id, pip color, decay time;
  - a behaviour script reference;
  - all tuning as exported fields.
- [ ] **Rules node** (a player child, not an autoload):
  - receives `on_hit_resolved` (combat-model §2);
  - adds stacks on enhancement hits only while the enhancement from T-084 is active;
  - calls the behaviour hooks.
- [ ] **Behaviour hooks** a nature can implement:
  - `on_gain(enemy, count)` and `on_payoff(enemy)`;
  - `on_enhancement_hit(enemy, hit)`;
  - `end_of_frame()`, with access to the enemies that gained this frame (for Fire's spread);
  - `tick(delta, tagged_count)` (for Lightning's speed).
- [ ] **Shared plumbing:**
  - Payoff and explosion damage go out as **after-effect** hits through a shared helper.
  - The player exposes movement-speed and attack-speed multipliers that a behaviour can set,
    with an optional cap.
- [ ] **Proof:** a test enhancement in `game/tests/` exercises every hook. Tests cover:
  - no stacks while inactive;
  - existing stacks keep decaying after the enhancement ends;
  - payoff hits are after-effects;
  - the end-of-frame same-frame exclusion.
- [ ] Tests pass headless; checked in the Shader Lab with the test enhancement.

## Notes

The old chakra-word buff effects are already removed by T-084. This ticket gives the
enhancement words something to turn on.

# T-140: Cut the Y tool link; tools act on B only

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-140-tools-on-b-only`
- **Depends on:** T-127

## Goal

Remove the tool's melee link from play (decision 59). X is the Gentle Palm chain, B is the
tool's one action, and Y does nothing. Follow the giant shuriken precedent (T-120): dropped
from play, with code, data and clips kept dormant.

## May touch

- `game/actors/player/player_controller.gd`, `game/core/input/game_input.gd`
- `game/core/data/ninja_tool_def.gd`, `game/core/data/animation_catalog.gd`
- `game/data/tools/*.tres`
- `game/render/run_picker.gd`, `game/render/shader_lab_controller.gd`, `game/ui/combat_hud.gd`
- `game/tests/**` (expectations that assumed a link move)
- This ticket and `docs/tasks/README.md`

## Done when

- [ ] Pressing Y does nothing in the arena and the Shader Lab; no prompt or HUD slot shows it.
- [ ] Kunai and shuriken: B throws, with ammo, recharge, pickup and throw snap unchanged.
- [ ] Sword: B is the twin spin, unchanged.
- [ ] The light chain no longer has "held through a tool link" behaviour to keep; a B press
      still keeps the chain position.
- [ ] Link clips (`tool_kunai_link`, `tool_shuriken_slash`, `tool_sword_strike*`) are off the
      lab's animation list and recorded as retired, like the Wind Step kicks.
- [ ] Tests pass. Checked in the Shader Lab and the arena.

## Notes

- **For the human to judge after this lands:** the sword loses its three-hit link chain
  (T-124) and becomes "palms plus a spin". It may be too thin to keep as a tool, or it may be
  the first candidate for a second moveset later.
- T-119's review table lists the link clips; mark them retired there, not reviewed.

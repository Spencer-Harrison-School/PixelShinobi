# T-095: Ninja tool attachment rig: grips, carry spots and wire hookup

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-095-tool-attachment-rig`
- **Depends on:** T-094

## Goal

Give every ninja tool a place on the Ronin, in hand and carried, so the per-move animation
tickets (T-096 to T-104) and the gameplay tickets (T-082, T-083) can drop tools in without
re-solving attachment. The sword is the jian + ninjato pair (decision 45).

## May touch

- `art/characters/ronin_shinobi/export_game_glb.py`: grip finger poses, attach bones if needed
- `art/tools/build_tools.py`: saya (ninjato scabbard), jian scabbard, kunai and shuriken pouch
- `game/actors/tools/` (new scripts and scenes): a `ToolMount` that places tools on the model
- `game/actors/player/model/` (re-export only)
- `game/render/shader_lab_tools_preview.gd`, `game/render/shader_lab_controller.gd`
- `game/tests/`
- `docs/tasks/`

## Done when

- [ ] **Hand mounts:** each tool's `Grip` socket lines up with the palm of `Hand_R` / `Hand_L`
  (a per-tool grip offset, as data, not code). Jian in the right hand, ninjato in the left.
- [ ] **Grip poses:** closed-hand finger poses for a sword grip, a kunai grip (forward and
  reverse), a shuriken pinch and the giant shuriken's hub grip. They layer over every existing clip
  while a tool is drawn.
- [ ] **Carry spots:** jian and ninjato in scabbards on the back or hip, kunai in a thigh holster,
  shuriken in a pouch, giant shuriken folded on the back. Visible on the character, so the build
  reads at a glance (design §3).
- [ ] **Draw / stow:** a `ToolMount` API to move a tool between its carry spot and a hand, usable
  by animation events. Sheathing between links stays out of scope (design open question).
- [ ] **Wire:** `WireRope.start_target` hooks to the throwing hand; the end to the tool's `Wire`
  socket.
- [ ] Every tool checked on the Ronin in the Shader Lab (in hand and carried, all clips) and in
  the arena; tests pass.

## Notes

- Hand bones: `Hand_L`, `Hand_R` (palm-normal local Z, knuckles along local X: see `rig.py`).
- Tool conventions (T-094): origin at the top of the handle, blade along Godot +Y, edge toward
  +X, sockets `Grip`, `Tip`, `Wire`, `Pommel`.

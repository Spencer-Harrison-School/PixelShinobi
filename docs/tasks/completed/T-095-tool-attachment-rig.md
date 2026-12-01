# T-095: Ninja tool attachment rig: grips, carry spots and wire hookup

- **Owner:** claude
- **Status:** done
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
- `game/actors/player/player.tscn`: one added `ToolMount` node (added 2026-11-30, see notes)
- `game/render/shader_lab_tools_preview.gd`, `game/render/shader_lab_controller.gd`
- `game/tests/`
- `docs/tasks/`

## Done when

- [x] **Hand mounts:** each tool's `Grip` socket lines up with the palm of `Hand_R` / `Hand_L`
  (a per-tool grip offset, as data, not code). Jian in the right hand, ninjato in the left.
- [x] **Grip poses:** closed-hand finger poses for a sword grip, a kunai grip (forward and
  reverse), a shuriken pinch and the giant shuriken's hub grip. They layer over every existing clip
  while a tool is drawn.
- [x] **Carry spots:** jian and ninjato in scabbards on the back or hip, kunai in a thigh holster,
  shuriken in a pouch, giant shuriken folded on the back. Visible on the character, so the build
  reads at a glance (design §3).
- [x] **Draw / stow:** a `ToolMount` API to move a tool between its carry spot and a hand, usable
  by animation events. Sheathing between links stays out of scope (design open question).
- [x] **Wire:** `WireRope.start_target` hooks to the throwing hand; the end to the tool's `Wire`
  socket.
- [x] Every tool checked on the Ronin in the Shader Lab (in hand and carried, all clips) and in
  the arena; tests pass.

## Notes

- Hand bones: `Hand_L`, `Hand_R` (palm-normal local Z, knuckles along local X: see `rig.py`).
- Tool conventions (T-094): origin at the top of the handle, blade along Godot +Y, edge toward
  +X, sockets `Grip`, `Tip`, `Wire`, `Pommel`.

- 2026-11-30 (claude): ready for review.
  - **Data, not code.** `ToolRigLibrary` (`game/actors/tools/rig/tool_rigs.tres`) maps the run's
    tool id (`PlayerController.ninja_tool`) to a `ToolRigDef`: its `ToolPiece`s (model, carry bone,
    carry offset, holder, copies shown), each with `ToolGrip`s (hand bone, tool offset in hand
    space, `GripPose`). The sword is two pieces: jian in `Hand_R`, ninjato in `Hand_L`
    (decision 45 holds; nothing in the rig argued otherwise).
  - **Grip poses** (`sword_grip`, `kunai_grip` for both kunai grips, `shuriken_pinch`, `hub_grip`):
    `GripPoseModifier` (a `SkeletonModifier3D` on the skeleton) replaces that hand's finger
    rotations while a tool is drawn, blended over 0.08 s, over every clip. Only finger bones; the
    wrist and arm still come from the clip, which is T-096+'s job.
  - **Grip offsets** put each tool's `Grip` socket on the palm centre (`ToolMount.palm_offset_*`,
    hand space (0, 0.08, 0.032)); a test checks it. Kunai: `forward` and `reverse` grips
    (`ToolMount.set_grip`). Shuriken are pinched at the index side. Giant shuriken: the fist closes
    on the hub ring and the star hangs below the hand in the palm's plane, so with the arm down it
    stands beside the leg.
  - **Carry spots:** jian in a bronze-fitted scabbard across the back, hilt over the right
    shoulder; ninjato in an oxblood saya level across the small of the back at the obi, hilt left,
    edge up; giant shuriken folded (new `giant_shuriken_folded.glb`) diagonally on the back;
    shuriken pouch on the obi, back right (shows 2 stars); kunai holster with 3 kunai.
  - **Change from the ticket: the kunai holster hangs from the obi on the right hip, not on the
    thigh.** The over-robe flares about 25 cm out from the thigh bone, so a thigh-strapped holster
    either sinks into the robe or floats off the leg in kicks. On `Hips` it sits on the robe
    surface and reads from the front and side. Easy to move back (one carry offset) if the human
    prefers.
  - **API (`ToolMount`, on the player and in the lab):** `equip(id)`, `draw(piece, grip)`,
    `stow(piece)`, `draw_all()`, `stow_all()`, `set_grip()`, `is_drawn()`, `tool_node()`,
    `socket(piece, &"Wire"|&"Tip"|...)`, `palm(hand)`, `hook_wire(wire, piece)`,
    `set_stock(piece, n)` (the holder shows what fits; for T-082's ammo), `detach(piece, parent)`
    (hands the drawn model to a projectile), `carried_visible()`. Signals `tool_drawn`,
    `tool_stowed`, `tool_equipped`. All take plain arguments, so animation method tracks can call
    them. Sheathing between links stays out of scope.
  - **Wire:** `hook_wire` sets `WireRope.start_target` to the throwing hand's palm anchor and
    `end_target` to the piece's `Wire` socket (works after `detach` too).
  - **Carry gear models** (`art/tools/build_tools.py`): `jian_scabbard`, `ninjato_saya`,
    `kunai_holster`, `shuriken_pouch`, `giant_shuriken_folded`. Holders carry `Tool`/`Tool0..n`
    sockets that seat the tool with no per-tool maths. Sockets may now carry a rotation. Preview:
    `art/tools/previews/carry_gear.png`. Leather is mid tan so the gear reads on the dark robe.
  - **No GLB re-export needed:** grips are a runtime modifier and attachments are
    `BoneAttachment3D`s, so `shinobi_mage.glb` is untouched.
  - **Outside the file list:** `player.tscn` gets one `ToolMount` node (`controller` = the player),
    so the arena shows the run's tool and follows `tool_changed`. Nothing else in the player
    changed. `ShaderLabToolsPreview._stylize` now calls the shared `ToolModelStyler`.
  - **Shader Lab:** Shinobi Mage mode has a Tool row (tool, Drawn, grip) under the model picker;
    every clip plays with it. Captures: `-- --capture-tool-rig --capture-dir=<dir>` (each tool
    carried back and front, drawn in idle, side, `light_1` and run, plus kunai reverse).
  - **Arena:** checked; the mount equips the run's tool (default kunai) and swaps on
    `set_ninja_tool`. Tools are small at arena zoom: worth a human look.
  - **Open for the animation tickets:** idle and run arm poses don't hold tools convincingly yet
    (blades hang where the clip puts the hand); weave clips need open hands, so T-096+ should
    `stow` or lower the grip before a weave.
  - Tests: `game/tests/actors/test_tool_mount.gd` (13 tests).
- 2026-11-30: the human merged it to main without a second-agent review (asked in conversation).

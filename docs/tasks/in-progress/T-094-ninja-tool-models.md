# T-094: Ninja tool 3D models and shuriken wire physics

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-094-ninja-tool-models`
- **Depends on:** none (feeds T-082 and T-083)

## Goal

Build the 3D models for the ninja tools: a ninjato and a Chinese jian (sword), a dagger-sized
kunai, a throwing shuriken and the giant shuriken. Add the shuriken wire: a thin white string
with real rope physics (Verlet), so it whips, sags and wraps on impact. Rigging the tools onto
the character and its animations is a later ticket.

## May touch

- `art/tools/` (new): Blender build script, previews
- `game/actors/tools/` (new): exported GLBs, wire rope node
- `game/core/combat/wire_rope_solver.gd` (new): pure rope solver
- `game/render/shader_lab_controller.gd`: a "Ninja Tools" model mode
- `game/render/shader_lab_tools_preview.gd` (new): that mode's stage
- `game/tests/core/test_wire_rope.gd` (new)
- `docs/tasks/`

## Done when

- [x] `art/tools/build_tools.py` builds all five tools procedurally in Blender, renders toon
  previews and exports one GLB per tool to `game/actors/tools/model/`.
- [x] **Ninjato:** straight single-edged blade, square tsuba, cord-wrapped handle.
- [x] **Jian:** straight double-edged blade with a centre ridge, ornate bronze guard and pommel.
- [x] **Kunai:** dagger-sized (about 39 cm after the 15% scale), leaf blade, wrapped grip, ring pommel.
- [x] **Shuriken** (4-point, centre hole) and **giant shuriken** (4 broad blades, centre hub).
- [x] Every tool has a grip origin and named sockets (`Grip`, `Wire`, `Tip`) for rigging later.
- [x] **Wire:** a pure, tested Verlet rope solver (length constraint, gravity, damping, pinned
  ends, sphere collision) and a node that draws it as a thin white line between two nodes.
- [x] Checked in the Shader Lab ("Ninja Tools" mode); headless tests pass.

## Notes

- 2026-11-30 (claude):
  - **Build:** `blender --background --factory-startup --python art/tools/build_tools.py`
    (add `-- --no-previews` to skip the renders). Previews land in `art/tools/previews/`,
    including `lineup_scale.png` next to the Ronin for scale.
  - **Sizes** (after `TOOL_SCALE` = 1.15, a 15% readability boost over real size): ninjato 97 cm,
    jian 111 cm, kunai 39 cm, shuriken 15.6 cm across, giant shuriken 87 cm across.
  - **Conventions for rigging:** origin is the top of the handle, blade along Godot +Y, flat
    facing -Z, edge toward +X; shuriken lie flat in XZ. Sockets are Node3D children `Grip`,
    `Tip`, `Wire` (swords also have `Pommel`). Each GLB has its own clean socket names.
  - **Wire:** `WireRopeSolver` (`game/core/combat/`) is a pure Verlet string with one-sided
    constraints (pulls, never pushes), anchor interpolation across substeps (fast throws stay
    stable), sphere colliders, floor and friction. `WireRope` (`game/actors/tools/`) pins it
    between two nodes, reels out to follow the tool, has `impact()` for an extra kick, and
    draws a 1-pixel white line strip. 10 tests in `test_wire_rope.gd`; suite 325/325.
  - **Shader Lab:** model mode "Ninja Tools & Wire" shows the rack and a looping demo
    (giant shuriken orbits a post, bites in, wire whips; kunai arcs into the ground). Capture
    stills with `-- --capture-tools --capture-dir=<dir>`. Not in the arena yet: the tools have no
    gameplay until T-082/T-083.
  - Imported materials are swapped to `StylizedMaterial` with metallic off (a metallic toon
    surface goes black without reflections); steel gets a specular band instead. T-082/T-083
    should reuse `ShaderLabToolsPreview._stylize` or move it somewhere shared.
  - **Follow-ups:** ninjato saya (scabbard), jian tassel (could hang on a short `WireRope`),
    hand attachment and animation (separate ticket).

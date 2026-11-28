# T-027: Live Hot-Reloading Shader Lab Window

- **Owner:** gemini
- **Status:** done
- **Depends on:** T-009, T-010, T-012, T-018, T-019, T-026
- **Branch:** `gemini/T-027-live-shader-lab`

## Goal

Provide a standalone, live hot-reloading Godot preview window (`game/render/shader_lab.tscn`) where shaders can be written/edited on disk and immediately seen on our animated models (Shinobi Mage with all 15 T-018 animations, Grunt dummy, and animated Attack VFX arc meshes) inside the real 3D pixel-art pipeline, with live uniform controls, slow-motion scrubbing, turntable orbit, and nature swapping.

## Scope & Files

- `game/render/shader_hot_reloader.gd` — polls `.gdshader` files on disk and hot-reloads `Shader.code` live without restarting Godot
- `game/render/shaders/lab/attack_chakra_surge.gdshader` — starter attack body overlay (`next_pass`) shader
- `game/render/shaders/lab/attack_chakra_slash.gdshader` — starter sweeping attack slash arc VFX shader
- `game/render/shader_lab_controller.gd`, `game/render/shader_lab.tscn` — interactive preview stage, animation/combo player, curved slash arc mesh, and live uniform inspector UI
- `tools/launch_shader_lab.ps1` — launcher script for the live desktop window
- `game/tests/render/test_shader_lab.gd` — GUT tests for hot reload and Shader Lab controller

## Done when

1. Editing any `.gdshader` file in `game/render/shaders/lab/` hot-reloads live in the open Shader Lab window within ~0.25s with visual reload feedback.
2. Users can switch models, play all 15 animations or Combo Loop, scrub/slow-mo playback, orbit/zoom, swap Ember/Tide/Spark nature, switch shader target mode (`Paired`, `Model Overlay`, `Model Replace`, `Attack Arc`), and tweak shader uniforms live.
3. Godot `--import` and all GUT tests pass cleanly, and the live Shader Lab window launches cleanly on desktop.

## Notes

- 2026-11-27: Task created from user request; branch `gemini/T-027-live-shader-lab` created from `main`.
- 2026-11-27: Built `ShaderHotReloader`, starter attack shaders (`attack_chakra_surge.gdshader` and `attack_chakra_slash.gdshader`), `ShaderLabController` + `shader_lab.tscn`, `tools/launch_shader_lab.ps1`, and `test_shader_lab.gd`. Verified with Godot 4.7.2 `--import`, GUT suite (15 scripts, 102/102 tests, 456 asserts, 0 orphans), and Forward+ visual captures.

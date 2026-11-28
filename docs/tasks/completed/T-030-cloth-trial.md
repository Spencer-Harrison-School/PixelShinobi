# T-030: GPU cloth trial (go / no-go)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-030-cloth-trial`
- **Depends on:** none

## Goal

Decide whether the GPU Cloth Simulation addon (`alien-life/gpu-cloth-sim`, MIT, v3.0.x,
vendored at commit `2b978bac`) can drive real fabric on the Shinobi Mage in our project. The
human approved downloading and evaluating it (2026-11-27). This is an evaluation only: nothing
here changes the hero's GLB, rig or shaders.

## May touch

- `game/addons/godot_gpu_cloth/` (the vendored addon, unmodified, plus its LICENSE)
- `game/debug/cloth_trial/` (new trial scenes, scripts and test garments)
- `game/tests/debug/` (a headless-safety test, if needed)
- `docs/tasks/T-030-cloth-trial.md`, `docs/tasks/README.md`

## Done when

- [x] The addon loads on Godot 4.7.2: the headless import and the full GUT suite still pass with
      it present.
- [x] A cloth solver runs on 4.7.2 with a real GPU (a basic falling or pinned cloth).
- [ ] A test poncho, pinned by vertex weights, follows the current rig through idle, run,
      dash and a kick, inside our 640×360 pixel SubViewport.
- [x] Frame time is measured (CPU and, if available, GPU) with the cloth on and off.
- [x] A go / no-go note with the problems found (shader integration, pixel stability, fast
      motion, headless behavior).

## Notes

- 2026-11-27 (claude): Trial run on Godot 4.7.2 (Vulkan Forward+, RTX 4060). Scene:
  `game/debug/cloth_trial/cloth_trial.tscn`. At runtime it copies the hero's Cloak (+Trim) and
  Scarf surfaces into their own skinned meshes, paints cloth weights into vertex color R, and
  gives each a `GPUClothSolver`. It also builds a hidden body-only collision mesh. The GLB and
  rig are unchanged. The poncho test garment did **not** pass: see below.

### Verdict: the addon works; this asset can't be simulated as it is

**What worked**
- With the addon present, the headless import is clean and all 102 GUT tests pass. With no GPU
  device it logs an error and does nothing, so tests never create solvers.
- It runs on 4.7.2 and follows the rig through run, dash and kicks, and the scarf tails trail
  on a dash.
- Timings, scripted 15 s routine, 1600×900 window, vsync off:

  | Setup | Frame time | Changed pixels per frame when frozen (640×360) |
  |---|---|---|
  | No cloth | 0.93 ms | 0 |
  | Poncho + scarf, 8 substeps × 8 iterations, manual capsules | 12.5 ms | 8 avg / 78 max |
  | Poncho + scarf, 8 × 2, fitted capsules + triangle shell | 11.7 ms | 28 / 239 |
  | Poncho only (same) | 6.0 ms | 12 / 65 |
  | Scarf only (same) | 7.1 ms | 8 / 87 |
  | Poncho + scarf, 4 × 2, fitted capsules only | **2.6 ms** | 28 / 147 |

  The cost is GPU dispatch overhead (one dispatch per substep × iteration × constraint color
  group, plus the triangle collider), not particle count. The scarf needs 66 color groups.

**What failed, and why**
1. **The garment meshes aren't built for cloth.** They're low-poly, flat-shaded, and made of
   separate pieces:
   - The trim is an offset band that isn't connected to the cloak. Left separate, it floats away
     as dark arcs. Welded at 2 cm, it merges neighboring cloak vertices and tears the cloak into
     shards.
   - The scarf is a neck wrap of stacked tubes, plus tails with only about 60 free particles. The
     obi sash at the waist is part of the same surface.
   - The poncho cone rests on the arms in the rest pose, so the body colliders push it out into
     a tent and it drapes as a sheet over the arms.
   - The neck wrap's partly free vertices get pushed out by the neck capsules, and the wrap
     swells into a collar.
2. **The cloth never settles.** With the character frozen, 8–28 pixels still change every frame
   at 640×360 (max 78–239), against 0 without cloth. That shows as edge shimmer in pixel art.
   It needs a sleep or settle threshold, which the addon doesn't have.
3. **One material per solver.** The addon puts a single material on every cloth surface of a
   solver (the trim took the cloak's color). It also replaces any custom shader that isn't at
   one of its own paths, so Gemini's lighting ramp can't be used without patching the addon.
   Separate fabric textures need either one solver per garment or a fabric-ID shader, plus that
   patch.
4. **Minor:** "Attempted to free invalid ID" errors at exit (an addon bug, harmless).
   `max_travel_distance` defaults to 0.1 m, which pins cloth almost rigidly; the trial uses 0.6
   to 1.2.

**What adopting it would need:** cloth-ready garments, built by script in `art/`:
- each garment one connected surface, with the trim part of the cloak's own topology;
- scarf tails as flat strips with enough segments;
- the neck wrap and obi as separate rigid pieces;
- weights painted from the shoulders and neck down.

On top of that, a settle threshold for pixel stability, and a cloth version of Gemini's shader
(an addon patch). Budget about 3 ms for two garments at 4 substeps.

**Cheaper option for gameplay scale:** Godot's built-in `SpringBoneSimulator3D` on the existing
poncho and scarf bones (`PonchoFront`/`PonchoBack`, `ScarfLong`/`ScarfSecond`/`ScarfWind` 1–3).
It works with the current mesh as it is, costs next to nothing, settles fully, and needs no
addon. It gives follow-through, not real folds.

- 2026-11-28: Closed during board cleanup at the human's request. Trial code was not merged; it is kept at tag `archive/T-030-cloth-trial`. Follow-up is T-037.

# T-078: Dash rework: powerful lunge, purple smoke puff and ghost trail

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-078-dash-lunge-smoke-trail`
- **Depends on:** T-059 (ninja run), T-060 (dash cancels)

## Goal

Rebuild the dash so it matches the T-059 ninja run. It should start with a burst of purple
smoke, become a strong forward lunge pose, and end with a landing that leads back into the run.
A ghost-trail post effect leaves afterimages of the model behind it during the dash.

## Where things are today

- **Clip:** `dash` is still the old Shinobi `rig_and_animate.dash(t)`
  (`art/characters/shinobi/rig_and_animate.py:1204`). It is a single `sin(pi*t)` bump with no
  lunge or landing. `export_game_glb.py` bakes it onto the Ronin rig at 0.3 s. It was never
  rebuilt for the Ronin, while the run was (`art/characters/ronin_shinobi/locomotion.py`).
- **Playback:** `PlayerAnimator.play_dash(duration)` squeezes the whole clip into
  `dash_duration` (0.16 s) through `speed_scale`. A landing tail would get squeezed the same
  way, so it needs its own handling (see below).
- **Movement:** `PlayerController` State.DASH moves 4.0 m over 0.16 s, with a 0.12 s i-frame
  window and a 0.5 s cooldown. Dash cancels anything (T-060). **None of this changes:** the
  rework is visual only, and control never waits on the animation.

## The animation

Author the clip for the Ronin's rig and proportions, next to the run in
`art/characters/ronin_shinobi/` (a new `dash.py` module, or a section of `locomotion.py`). Don't
tune it on the old Shinobi.

Phases:

1. **Burst (frame 0):** a hard push-off from the back foot. No wind-up, because the dash must
   read on its first frame. The smoke puff covers this frame.
2. **Lunge (most of `dash_duration`):** a long, low, held power pose. Front knee driving, back
   leg fully extended, torso pitched hard forward, arms swept back as in the run (the same
   silhouette family). It should read as one strong pose at game zoom, not a motion.
3. **Land (after `dash_finished`):** the front foot plants, the hips drop and absorb, then the
   body rises into the run's contact pose (or idle if there is no stick input). Cloth and scarf
   overshoot on the plant.

Split it into two clips so the timing stays honest:

- `dash`: burst + lunge. It is still stretched to `dash_duration` the way it is now.
- `dash_land`: a short (about 0.15–0.2 s) tail at its natural rate. It plays when the dash
  ends and is **fully interruptible**: moving blends it straight into `run`, and attacks,
  weaves and dashes cancel it. It never extends State.DASH and never delays input.

Add `dash_land` to `AnimationCatalog` and to the Shader Lab review-mode clip list.

## The purple smoke puff

Use the human's smoke shader (pasted in the T-078 conversation, kept below) as a new
`game/render/vfx/dash_smoke.gdshader`. Spawn a short `GPUParticles3D` burst at the dash
origin on `dash_started`:

- **Colour:** violet, matching the Spark nature's violet (T-058) and the shinobi palette. A
  gradient texture goes from bright violet at birth to deep purple-black as it fades.
- **Dissolve:** the shader drives `ALPHA_SCISSOR_THRESHOLD` from particle `COLOR.a`, so the
  particle colour ramp's alpha *is* the dissolve over lifetime. Use that, not fading
  translucency, because a hard-edged dissolve suits the pixel look.
- **Textures:** a tiling Voronoi noise and an alpha-curve texture, both made in Godot
  (`NoiseTexture2D` cellular, `CurveTexture`). No imported binaries.
- **Shape:** a fast outward puff that hugs the ground, mostly behind the dash direction, and
  lasts about 0.35–0.5 s. Optionally add a smaller puff at the landing spot.
- Shader fixes when porting: name things consistently (`Fresnel`, `Gradient`, `Emission`), and
  remove the unused `Fernal_Power` or implement it.
- All tuning (colour, count, lifetime, size, emission) goes in a `DashVfxProfile` resource
  (`.tres`), not in constants.

```glsl
shader_type spatial;
render_mode depth_prepass_alpha;
uniform vec4 Color:source_color;
uniform sampler2D Color_Gradiant:source_color;
uniform sampler2D Vor_Noise:source_color;
uniform sampler2D Alpha_Curve:source_color;
uniform float Fernal_Power;
uniform float Vor_Scale = 3.0;
uniform float Vor_Speed = 1.0;
uniform float Emmision_Power = 1.0;
uniform float Alpha_Clip:hint_range(0.0, 1.0, 0.02) = 1.0;
void fragment() {
	vec2 Move_UV = fract(UV + TIME * Vor_Speed);
	vec4 Sample_Vor_Noise = texture(Vor_Noise,Move_UV * Vor_Scale);
	vec4 Gradiant_Color = texture(Color_Gradiant,vec2(COLOR.a,COLOR.a));
	ALBEDO = Color.rgb * Gradiant_Color.rgb;
	ALPHA_SCISSOR_THRESHOLD = COLOR.a;
	ALPHA = texture(Alpha_Curve,vec2(Sample_Vor_Noise.r,0.0)).r * clamp(Color.a,0.01,0.99);
	EMISSION = Emmision_Power * Color.rgb * Gradiant_Color.rgb;
}
void light(){}
```

## The ghost trail

Use the human's `CompositorEffectGhostTrail` (pasted in the T-078 conversation) as
`game/render/compositor/ghost_trail_effect.gd`, and write the compute shader it loads. Only
the GDScript was provided, so the `.glsl` is ours to write. The effect keeps a persistent
`prev_frame` texture, reprojects it with motion vectors, decays it by `length`, tints it with
`glow_color` and composites it over the colour buffer.

Points the implementation has to settle:

1. **Write the GLSL** (`ghost_trail.glsl`, compute, 8×8 local size, bindings 0 = colour,
   1 = prev_frame, 2 = velocity, push constant = 8 floats). It reads the colour, samples
   `prev_frame` at `uv - velocity`, decays and tints it, writes `max(colour, trail)` (or an
   additive blend) back to colour, and stores the result in `prev_frame` for the next frame.
   The pasted GDScript never writes `prev_frame` itself, so the shader must.
2. **Limit it to the player.** A full-screen trail would also smear enemies, jutsu and the
   whole room whenever the camera moves. Options, in order of preference:
   - a **mask**: render the player into a separate layer or stencil (or use a
     dash-only material flag) and only accumulate masked pixels;
   - **gate it in time**: turn the effect on for `dash_started` → `dash_finished` + fade, and
     zero out the camera's own motion so the background doesn't ghost.
   Pick one, explain the choice in Notes, and make sure enemies never ghost.
3. **Pixel camera snapping** (rendering spec): the snapped render camera produces whole-pixel
   jumps in the velocity buffer. Check that this doesn't make the room ghost. Subtract camera
   motion, or rely on the mask.
4. **Place it in the low-res world.** Attach the `Compositor` to the `WorldViewport` camera at
   640×360, so the trail is pixelated the same way the model is. The rendering spec disables
   motion blur, and this is a deliberate, scoped exception. Record it in Notes and add a
   one-line `PROPOSED` row to `docs/decisions.md` for the human.
5. **Defaults:** `glow_color` violet, to match the smoke (not the pasted blue). `gain` and
   `length` go in the `DashVfxProfile` and are pushed into the effect.
6. **Fallback:** if `RenderingDevice` is null (the Compatibility renderer or headless tests),
   the effect does nothing, and tests must still pass headless.
7. Add a visual settings toggle (F2 panel and Shader Lab) to turn the ghost trail off.

## May touch

- `art/characters/ronin_shinobi/` (new dash module, `export_game_glb.py` clip list, `review/`
  captures)
- `art/characters/shinobi/rig_and_animate.py` (only to retire the old `dash`)
- `game/actors/player/model/shinobi_mage.glb` (re-export only)
- `game/actors/player/player_animator.gd`, `player_controller.gd` (the dash/land clip handoff
  and the VFX hooks only; no changes to dash movement, timing or i-frames)
- `game/core/data/animation_catalog.gd` (add `dash_land`)
- `game/render/vfx/` (new: smoke shader, puff scene, `DashVfxProfile`)
- `game/render/compositor/` (new: ghost trail effect + `.glsl`)
- `game/render/pixel_render_controller.gd` (attach the compositor / mask layer)
- `game/render/shader_lab_*.gd`, `game/render/shader_lab.tscn` (review clip list, toggle, a
  dash preview hotkey if missing)
- `game/rooms/arena_main.tscn` (only if the compositor must be wired there)
- `game/tests/actors/`, `game/tests/render/`
- `docs/decisions.md` (the `PROPOSED` row only), `docs/tasks/todo/T-078-*.md`,
  `docs/tasks/README.md`

## Done when

- [x] `dash` (burst + lunge) and `dash_land` are built by script for the Ronin rig, with arms
      swept back as in the run. The lunge reads as a strong held pose at game zoom
      (side-by-side captures in `review/`).
- [x] The landing plants without foot sliding and blends into `run` (with stick input) or
      `idle` (without). It is fully interruptible by movement, attack, weave and dash. A test
      shows that `dash_land` never delays the state machine or input. *(Changed by the human
      mid-task: the landing is now a skid stop, see Notes.)*
- [x] Dash movement, duration, i-frames, cooldown and T-060 cancels are unchanged (the existing
      dash tests still pass untouched). *(The skid adds a short slide after a standing dash.)*
- [x] A purple smoke puff spawns at the dash origin on the first frame. It uses the ported
      shader, dissolves through alpha scissor, and is tuned from a `DashVfxProfile` `.tres`.
- [x] A violet ghost trail follows the model during the dash and fades shortly after. Enemies,
      jutsu and the room never ghost, including while the camera moves and snaps.
- [x] The trail renders at internal resolution (pixelated like the model), can be turned off
      in the visual settings, and does nothing safely without `RenderingDevice`.
- [ ] Checked against the T-067 combat animation checklist (readability, overlap, no sliding).
- [ ] Verified in the Shader Lab (review mode at F1 game zoom and close-up) and in the arena
      with a controller. Headless import and the full GUT suite pass. *(Lab captures and the
      suite done; arena with a controller still to do.)*
- [x] The decision-log row for the scoped motion-trail exception is filed as `PROPOSED` (#42).
- [ ] The human signs off on the feel.

## Open questions for the human

- (Answered: the trail is always the smoke's purple.)
- After the skid stop's braced crouch, the game blends to `idle` (0.1 s). Should the crouch
  hold longer, or should idle itself become a lower ready stance?
- (Answered: the skid stop kicks up a smaller puff where the lead heel digs in.)

## Notes

**2026-11-30, claude.**

- **Animation** (`art/characters/ronin_shinobi/dash.py`, baked by `export_game_glb.py`):
  - `dash` (0.3 s authored, stretched to `dash_duration`) is BURST → held LUNGE → REACH. It uses
    the run's IK and leg geometry. The hips drop 21 cm, the stride is about 1.5 m and the torso
    is pitched around 58°. The last beat is the run's own REACH pose (`RUN_ENTRY` = 0.85, within
    1.8 cm). With the stick held, `PlayerAnimator.play_dash_exit` starts `run` at that phase, so
    the lunge's front foot lands as the run's next touchdown.
  - `dash_land` (22 frames) became a **skid stop** at the human's request ("over-exaggerate…
    sliding to a stop, legs angled forward… no gentle rise to standing"). The lead heel slams
    down far in front with the toes up and braced. The back knee drops, the torso is thrown back,
    the arms fling forward and the coat and scarf overshoot. It ends in a low braced crouch.
  - To make it a real slide, `PlayerController` carries a standing dash on by
    `dash_slide_distance` (0.9 m) over `dash_slide_duration` (0.24 s), decelerating linearly.
    Any stick input, attack, weave, dash or hit ends it. The feet are pinned in skeleton space
    while the body slides, so they skid with it.
  - `check_dash.py` measures reach, hip height, the hand-over to the run and planted-foot shift
    (0.5 cm). `review/T-078_strip_*.png` are the capsule strips.
- **Smoke** (`game/render/vfx/`): the human's shader is ported as `dash_smoke.gdshader`. Names
  are cleaned up and the unused Fresnel power is now implemented, so edges erode first. The
  particle colour's alpha is its age, which drives both the gradient and the alpha-scissor
  dissolve. Low-poly sphere puffs, violet, thrown back along the floor on `dash_started`, plus a
  smaller skid puff. All tuning is in `DashVfxProfile` (`default_dash_vfx_profile.tres`).
- **Ghost trail** (`game/render/compositor/`): the human's `CompositorEffectGhostTrail`, with the
  `.glsl` written here, plus a mask and ping-pong history.
  - **Player only, via stencil:** while the trail feeds, `DashVfx` puts an invisible overlay
    material on the model that writes stencil `0x5A`. A raster pass inside the effect turns
    that stencil into a mask (Godot 4.7's depth buffer has stencil, verified in the lab), and
    only masked pixels stamp the history.
  - **No camera ghosting:** the history is reprojected with the velocity buffer, so camera
    motion and pixel snaps move it with the room. Godot's velocity is (previous − current); with
    the other sign the trail ran ahead of the player.
  - Attached by `DashVfx` to the active camera's `Compositor` (lab and arena alike, no scene
    edits). Feeding starts one frame into the dash, so the pre-dash pose isn't printed. Defaults:
    `length` 0.6 (0.82 lingered far too long for a 0.16 s dash), `gain` 2.2, 4 alpha bands.
  - Toggles: F2 panel ("Dash Smoke Puff", "Dash Ghost Trail") and the Shader Lab combat
    controls.
- **Files outside the original list:** `game/ui/visual_settings_panel.gd` and
  `game/render/shader_lab_controller.gd` (the toggles), `art/characters/ronin_shinobi/check_run.py`
  (a `__main__` guard so `check_dash.py` can import it), and
  `art/characters/ronin_shinobi/capture_dash.gd` (lab capture helper:
  `godot --path game -s <repo>/art/characters/ronin_shinobi/capture_dash.gd -- --out=<dir> [--moving]`).
- **Tests:** `tests/actors/test_dash_animation.gd` and `tests/render/test_dash_vfx.gd`. The full
  suite passes (257).
- **Still open:** the arena check with a controller, the T-067 checklist pass, and the human's
  sign-off on the feel.

**2026-11-30, claude (second pass, the human's feedback).**

- **One purple:** the trail no longer has its own colour. `DashVfxProfile.trail_color()` is the
  smoke's mid-life colour as the shader draws it (base tint × gradient), and the trail always
  uses it. `ghost_color` is removed and `ghost_gain` is 1.5.
- **Smoke ×3 volume:** 28 puffs instead of 16, about 25% larger (≈3.4× the volume), with wider
  spread. Skid puffs go from 7 to 14.
- **Run skid stop:** letting go of the stick after a real run (≥ 4.5 m/s for ≥ 0.18 s) now skids
  to a stop exactly like the dash. It plays the same `dash_land` clip, blended in from the run,
  slides 0.6 m over 0.2 s (starting at run speed) and kicks up the skid puff. A quick tap still
  stops dead. Tunables: `run_skid_enabled`, `run_slide_distance`, `run_slide_duration`,
  `run_skid_min_speed`, `run_skid_min_time`. The controller's skid is now one `start_skid()`
  for both cases, and it emits `skid_started(from_dash)`.
- Tests added for the run skid, the tap and stick cancel. The full suite passes (260).
  `capture_dash.gd --run-stop` captures it, saved as `review/T-078_lab_run_stop.png`.

**2026-11-30, claude (third pass: run launch, approved by the human).**

- **`run_launch`** (`dash.py make_run_launch`, 10 frames at its natural rate): from a standstill
  the Ronin loads low over the left foot, then explodes off it. The drive leg is long behind on
  its ball, the right knee punches up and the arms and cloth are flung back. It lands on the
  run's DRIVE beat (`LAUNCH_ENTRY` = 0.66), and `PlayerAnimator` hands over to `run` at that
  phase.
- **Trigger** (`PlayerController._check_run_launch`): the stick goes from neutral to pushed
  while in MOVE, below `run_launch_max_speed` (1.5 m/s) and not mid-skid. Returning to MOVE from
  a dash, attack or weave needs a neutral stick first, so a dash with the stick held still hands
  straight to the run. It's visual only: movement reaches full speed in ~2 frames regardless (tested).
- **Smoke kick:** `run_launched` makes `DashVfx` throw a purple puff back off the driving foot
  (`launch_puff_count` 12, `launch_puff_scale` 0.6).
- Tests for the launch, no launch on a held-stick dash, the hand-over pose and the smoke. The
  full suite passes (264). `capture_dash.gd --launch` captured it, saved as
  `review/T-078_lab_run_launch.png`.

**2026-11-30, claude (fix: skid stop missed on stick release, reported by the human).**

- Cause: movement is analog (deadzone 0.2), and a released stick springs back to centre over a
  few frames. On those half-tilt frames the body slowed below `run_skid_min_speed` before the
  stick read exactly zero, so the skid never fired. When it did fire, any leftover tilt or
  overshoot past centre cancelled it, switched the animator back to `run` and could flip the
  facing. The dash-end skid/run choice had the same zero-only check.
- Fix: below `run_release_threshold` (0.4 tilt) the stick counts as released. The run is
  remembered through a `run_release_grace` window (0.12 s), and the skid uses the remembered run
  direction. During a skid only a push past `skid_cancel_threshold` (0.55) cancels it; weaker
  readings neither steer, turn the model nor change the animation. The dash end and the launch
  use the same release tilt.
- Tests: an analog release springing back, overshoot during the skid, and a near-centre stick
  at dash end. All three fail on the previous controller. The full suite passes (267).

**2026-11-30, claude.** At the human's request, the default gameplay zoom (ortho size) is now
**9** (was 18) in `VisualStyleProfile`, `default_visual_style_profile.tres` and the arena, and 9
is added as the closest zoom step (9 / 12 / 18 / 24). The Shader Lab keeps its own 5.4
close-up. The human asked for this branch to be merged to `main`.

**2026-11-30, claude.** Dash cooldown, at the human's request: the next dash is allowed **0.4 s
after the previous press** (it was 0.16 s dash + 0.5 s cooldown = 0.66 s). `dash_cooldown` now
means press-to-press time (never shorter than the dash itself). Test added; the suite passes (268).

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.

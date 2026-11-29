# T-069: Soft, floaty cloth on the Ronin's coat and scarf (bone-chain physics)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-069-soft-cloth-chains`
- **Depends on:** T-056 (Ronin cloth springs), T-059 (the run)

## Goal

The coat and scarf should float behind the ninja and follow rough physics: they swing out on
turns, stream back on runs and dashes, and settle when he stops. The cloth is softer than
today's stiff hinged panels, but fidelity is matched to our 3D pixel art at a fixed, distant
camera. The human asked for this on 2026-11-29 and wants the coat flare kept, not calmed.

## Approach (agreed in chat, 2026-11-29)

No mesh-cloth simulation for gameplay. T-030 showed the GPU cloth addon costs at least 2.6 ms,
never settles (pixel shimmer at 640×360), forces one material per solver and needs rebuilt
meshes. T-037 keeps that option for close-up cutscenes only. Instead:

1. **Longer bone chains:**
   - Each coat (over robe and under robe) panel gets a 4–6 bone chain down its length, in
     place of today's single clamped hinge. Each scarf pennon goes from 3 to 5–6 bones.
   - Skin weights blend smoothly between segments.
   - This is a rig and export change in `art/characters/ronin_shinobi/`. Materials and
     textures stay as they are.
2. **A small chain solver** (Verlet or damped springs, a `SkeletonModifier3D`, no addon):
   - inertia from the character's world velocity and yaw, so a turn swings the cloth out and
     a dash streams it back;
   - gravity, air drag and low stiffness (floaty);
   - angle limits, and simple capsule colliders for the thighs, shins and torso, so the coat
     never passes into the legs.
3. **Side links:** neighbouring coat panels are tied hem to hem with soft distance limits,
   so the skirt moves as one drape, not separate flaps.
4. **Pixel-stable at rest:** a sleep threshold (as `ClothPanelModifier` already has), so a
   standing character renders identical frames.
5. **The physics leads:** the cloth signals baked into the clips (the run's `PonchoBack` and
   `Scarf*` offsets, and `map_cloth_pose` in the exporter) drop to a small bias or zero.
6. **All tunables are data,** in `ClothSpringProfile` and its chain resources: stiffness,
   drag, gravity, inertia scale, limits and sleep.

## May touch

- `art/characters/ronin_shinobi/` (cloth bones and weights, `export_game_glb.py`, `locomotion.py`
  cloth offsets only)
- `game/actors/player/model/shinobi_mage.glb` (re-export)
- `game/actors/player/cloth_springs.gd`, `cloth_panel_modifier.gd`, a new chain modifier in
  `game/actors/player/`
- `game/core/data/cloth_*.gd`, `game/data/cloth/`
- `game/render/` (a cloth tuning panel in the shader lab, if needed)
- `game/debug/cloth_springs/` (the cloth lab: point it at the new modifier, add a wobble metric)
- `art/characters/ronin_shinobi/fabric.py`, `studio.py` (bones per panel)
- `game/tests/actors/`
- `docs/tasks/todo/T-069-soft-cloth-chains.md`, `docs/tasks/README.md`

## Done when

- [x] Coat panels and pennons have chains of the lengths above, with smooth weights and no
      creases at the bone joints in close-up.
- [x] Running, the coat and scarf trail back and flutter. On a 180° turn they swing out and
      come round behind. On a dash they stream straight back. On a stop they overshoot a little
      and settle. Shown in `review/` captures and checked by tests (trail direction
      against velocity, swing-out on turn).
- [ ] No coat or scarf vertex enters the legs or torso in the run, dash, kicks and palms
      (measured over every catalog clip).
- [x] Standing still for 1 s gives identical frames at 640×360 (0 changed pixels).
- [ ] The cloth costs under 0.3 ms a frame for the player.
- [x] The baked cloth offsets are reduced so the physics leads. The run still reads as
      before or better.
- [ ] Headless import and the full GUT suite pass. The human signs off in the lab and arena.

## Notes

- The coat flare stays (human). If the legs are hidden at game zoom, tune the drape, not the
  amount of coat.
- Check the springs with the live combat preview in the lab: turns and dashes matter most.
- 2026-11-29 (claude), first pass:
  - **Solver:** `ClothChainModifier` (`game/actors/player/cloth_chain_modifier.gd`) replaces
    both Godot's `SpringBoneSimulator3D` (pennons) and the single-hinge `ClothPanelModifier`
    (4 coat panels). It drives all 19 chains: 8 over-robe and 7 under-robe panels, plus 4
    pennons.
    - Each joint and the hem is a Verlet point in world space.
    - Forces: a spring toward the clip (`stiffness`), `damping` relative to the clip, and
      `air_drag` relative to the world, which is what makes the cloth trail.
    - Constraints, in order: segment length, a swing limit per segment, soft links between
      neighbouring panels (`link_group`, which opens up to 1.25×, with no link across the
      open coat front), then body capsules last.
    - A collision push doesn't add speed, so cloth slides off a leg instead of bouncing.
    - It writes only local bone rotations.
    - A chain sleeps when nothing moves, so a still body draws identical frames.
    - `ClothPanelSpring` and `ClothPanelModifier` are deleted. `ClothSpringChain` and
      `ClothSpringProfile` are rewritten for it.
  - **Rig:** `fabric.PANEL_BONES = 5`: every panel and pennon now has 5 bones (157 bones in
    all, was 119), with weights blended along the grid. Fray and rags weight to the last bone.
    The exporter spreads the clips' 3-segment cloth signals over 5 bones at the same total bend.
  - **Profile** (`shinobi_cloth_springs.tres`):
    - Back and side coat panels: stiffness 18, air drag 2.2, 70° limit (floaty).
    - Under robe: a little firmer.
    - Pennons: stiffness 9, air drag 3, 110° limit (they stream).
    - The four front panels (over and under robe 01/02): stiffness 45, damping 6, air drag 1,
      40° limit. The thighs swing straight through them every stride: when they were soft
      they buzzed 4.5–8.4° per frame, and now it's 1.1–2.3°, like every other panel.
    - Capsules on the hips, spine, chest, head, thighs and shins.
  - **Run:** the clip's baked cloth lean drops to a small bias (`PonchoBack` 34→10, scarf
    about a third), so the physics leads.
  - **Measured:**
    - Cloth lab routine: frozen body, 0 changed pixels at 640×360; deflections up to 129°
      on turns and dashes; per-frame wobble ≤ 2.3°.
    - `test_cloth_springs.gd` (10 tests): trails back on a run, swings out more than 25° on
      a fast turn, never enters the body (under 2 cm), sleeps with identical frames, resets
      on a teleport, stays finite on odd frame lengths, cost.
    - GUT 191/191.
  - **Cost:** 0.43 ms a frame with every chain awake, in the debug build the tests and lab
    run on. That's over the 0.3 ms target. A release build runs GDScript faster, and chains
    sleep when still. If it's still over in release, the next steps are one substep for
    distant characters, or moving the solver loop to a GDExtension.
  - **Review images:** `review/cloth/` has run, turn, stop, dash, after-dash and light_3, in
    close-up and at game zoom.
  - **Not done yet:**
    - The no-penetration check covers run, turn and stop motion on a held pose, not every
      catalog clip (the kicks and palms move the legs much more).
    - Cost under 0.3 ms isn't met in the debug build.
    - The human's sign-off.
- 2026-11-29: The human confirmed completion. The earlier debug timing measurement and full-motion clipping caveats remain in the notes.

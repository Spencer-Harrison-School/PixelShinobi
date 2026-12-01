# T-038: Animation and combat feel in the shader lab

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-038-animation-combat-feel`
- **Depends on:** T-036 (fluid combat in the shader lab)

## Goal

Improve how attacks look and feel, working in the live shader lab
(`tools/launch_shader_lab.ps1`). The specific changes are to be agreed with the human
before work starts.

## May touch

- `game/render/` (shader lab and shaders)
- `game/actors/`, `game/data/`
- `art/characters/shinobi/`
- `game/tests/`
- `docs/tasks/in-progress/T-038-animation-combat-feel.md`, `docs/tasks/README.md`

## Done when

To be refined with the human. Carried over from closed tickets, none verified yet:

- [ ] Actual-model lab and arena evidence reviewed at pixel scale (T-032 to T-035).
- [ ] Human visual and controller acceptance of free chaining, both animation libraries,
      melee exchanges and infusion (T-032 to T-035).
- [ ] Human review of cloth follow-through at gameplay zoom and in close-up (T-031).
- [ ] Polished locomotion, weaving, cast, dash, hit and death animations; contact, hit
      feedback and performance checks. Full list in
      [T-029](../completed/T-029-fluid-combat-animation.md).
- [ ] Headless import and the full GUT suite pass.

## Notes

- Generated-motion tooling is in `art/characters/shinobi/motion_generation/`. Full-body
  fitting and retargeting to the shinobi are still pending.
- 2026-11-28: Created during board cleanup.
- 2026-11-28 (human, agreed scope, first increment): attacks use the hand-authored sakuga kicks
  (`light_1/2/3`, charged Mae Geri), not generated clips. Generated motion may later serve
  locomotion or in-between frames only. Add an anime ink hit-splat at contact, a very short hit
  stop on connect, and a small screen shake on impact (not on whiffs). Melee strikes go in the
  character's facing unless the right stick is held, then along the stick.
- 2026-11-28 (claude, branch `claude/T-038-animation-combat-feel`):
  - `wind_step.tres` is now the four hand-authored kicks: light_1 → light_2 → light_3 (via
    `kick_1`/`kick_2` stances), and charged_heavy (Mae Geri) as the heavy from any of them.
    Contact markers are where the foot whips through the front of the body (measured), because
    the authored roundhouse extension points sideways. Input buffer is 0.3 s so presses during a
    kick still chain. The `ws_*` clips stay in the GLB.
  - `impact_burst.gdshader` is now a camera-facing ink starburst: tapered spikes, speed-line
    spikes, droplets, pale rim and a one-frame flash core, leaning along the strike. Selectable
    in the lab's shader list for live tuning.
  - Hit stop: attacker freezes move timer, travel and pose (attack presses still buffer); the
    target freezes AI, timers and knockback. Light 0.055 s, heavy or finisher 0.09 s.
  - Shake: only from confirmed contact. 1 px for light hits and 2 px for heavy hits, snapped to
    whole pixels. The tunables are on `CombatFeedbackProfile`.
  - `PlayerController.melee_direction()`: right stick if held, else facing. Mouse aim steers
    jutsu only. Left stick during a chain steers the next kick within `pivot_degrees`.
  - 162/162 GUT tests pass. Lab capture confirms all four kicks connect with the dummy.
  - Human feedback: light_3 hung on the hit. The source had a 16° "moving hold" at impact
    (`ushiro_mawashi_geri` in `rig_and_animate.py`). The spin is now one continuous-velocity
    curve: it accelerates into the tuck, the extended heel sweeps through the front at speed,
    then it overshoots ~4° past 360 and settles. GLB rebuilt with Blender 5.3. Light finishers
    now use the light hit stop; heavy_hold is for heavy inputs only. Regression test checks the
    heel never stalls across the contact window.
  - `rig_and_animate.py` used to regenerate both style `.tres` files. It now only writes
    `wing_chun.tres`, because `wind_step.tres` is hand-curated.
  - Slash effects are off (human request): `PlayerController.slash_vfx_enabled = false`, and the
    lab's arc, spin-ring and linear-smear meshes are behind an "Attack Slash" checkbox in the FX
    row, off by default.
  - Shinobi-fast pass (human): Wind Step phase timings scaled to 85%. Contact markers are
    unchanged, so hits still land on the same frames.
  - New style, Gentle Palm (`data/taijutsu/gentle_palm.tres`), Baguazhang-inspired, hand-keyed
    in `rig_and_animate.py` (`opening_palm`, `piercing_palm`, `double_palm` → clips
    `gp_opening_palm`, `gp_piercing_palm`, `gp_double_palm`). Each clip ends on the next one's
    first pose, and the double palm returns to the opening stance (tested). Contacts come from
    measured palm reach: about 0.65 m forward, on the centerline, at chest height. The heavy
    temporarily reuses the double palm at charged timing. Selectable as the third style in
    the lab.
  - Next candidates: a dedicated Gentle Palm heavy, the second new style, per-move hip pivot so the held roundhouse extension lands on the target,
    and new styles authored at this fidelity.
  - Human renamed the style to Gentle Palm (file `gentle_palm.tres`, clips and moves `gp_*`).
    Flowing Hands (Wing Chun) keeps its name. The locked design's planned "Flowing Palm" style
    is renamed via PROPOSED decision #37 in `docs/decisions.md` (the AGENTS.md route for
    locked-doc changes; outside this task's file list). Design docs are not edited.
  - Human review: the opening palm is good, but the piercing palm was weak. Reworked from their
    bow-stance reference. The thread winds the waist up (+34°), then the whole body whips clockwise
    into a deep side-on lunge (-60°, hips 0.57 m, both ankles measured on the floor). The right palm
    pierces 0.72 m out at head height while the left arm pulls hard back (0.5 m behind). The double
    palm is now a continuous clockwise palm change. One monotone-cubic yaw track turns about 250°
    with left then right stepping, arms open wide, a back-to-target coil, then the push square on,
    and the turn settles one full circle later. A test checks that the turn never stalls or reverses.
  - Cloth pilot (human chose "Pilot A"): T-031's springs were already in place. The clipping came
    from the poncho cone being skinned only to the chest, so arms went through it in nearly every
    attack, run and weave frame. `mantle_weights` in `rig_and_animate.py` now skins the poncho
    near each arm to that arm (full within 0.14 m, none past 0.27 m, collar kept on the chest,
    hem below the elbow on the forearm). Arm centre lines through the poncho: 0 of 485 sampled
    frames (was nearly all). Remaining: a ~4 cm forearm graze near the elbow in guard poses, and
    with both arms forward (double palm) the sides lift and show the undershirt. Arm slits or a
    garment rebuild (T-037) are the next step if that reads badly. Human approved and asked to
    merge.
- 2026-11-29 (claude, T-067): new and reworked clips are checked against [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md) (section 9 checklist, section 10 lab review).
- 2026-11-29 (claude, T-077): the standalone labs are gone. Review everything in the Shader Lab
  (Fluid Combat mode for the actual model against the sparring partner, F2 for review mode) and
  confirm in the arena (`rooms/arena_main.tscn`). New tooling extends the Shader Lab.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.

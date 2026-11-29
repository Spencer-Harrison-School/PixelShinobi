# T-059: Ninja-run locomotion for the Ronin Shinobi

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-059-ninja-run-locomotion`
- **Depends on:** T-056 (Ronin in the game), T-040 (review mode)

## Goal

Replace the placeholder `run` with a proper shinobi run that looks natural and cool: arms
swept behind the back, a slight forward lean from the hips, and light, deft steps, so it reads
as a ninja at game zoom. This is the top animation priority (human, 2026-11-29). The human is
drawing key-frame sheets to work from.

## Where the clip comes from today

`run` is `rig_and_animate.run(t)` in `art/characters/shinobi/rig_and_animate.py` (0.8 s
loop). `art/characters/ronin_shinobi/export_game_glb.py` adapts it onto the Ronin rig. The new
run should be authored for the Ronin's skeleton and proportions: the 41-bone rig with its
collarbones, forearm twist and toes. Don't tune it on the old Shinobi and hope it carries over.

## May touch

- `art/characters/ronin_shinobi/` (new locomotion module, `export_game_glb.py`, `reference/locomotion/`
  for the human's sheets, `review/` captures)
- `art/characters/shinobi/rig_and_animate.py` (only to retire or hand over the old `run`)
- `game/actors/player/model/shinobi_mage.glb` (re-export only)
- `game/actors/player/player_animator.gd`, `player_controller.gd` (locomotion blending and the
  speed-to-cycle match only)
- `game/tests/actors/`
- `docs/tasks/todo/T-059-ninja-run-locomotion.md`, `docs/tasks/README.md`

## Done when

- [ ] The human's key-frame sheets are in `art/characters/ronin_shinobi/reference/locomotion/`,
      and every key pose on them has a matching frame in the clip (side-by-side images in
      `review/`).
- [x] A looping `run` clip is built by script for the Ronin. It has the arms trailing behind
      the back, a forward lean, and light ball-of-foot contacts, with clear contact, down,
      passing and up poses.
- [x] No foot sliding: stride length × cadence matches `move_speed` (6 m/s), and the planted
      foot stays put during contact (measured, with a test).
- [x] Overlapping action, not a puppet: the hips lead, then the torso, shoulders and head, and
      the arms and cloth trail behind. Nothing starts and stops on the same frame. The scarf,
      coat panels and rags drag behind the spring bones.
- [x] Starting and stopping stay responsive. Movement never waits on the animation, and the
      idle↔run blend is short. A start or stop accent is optional, but it must not delay control.
- [ ] Reviewed in the lab's review mode at game zoom (F1) and close-up, and checked against the
      readability list in T-067. It has to read as a ninja run from the silhouette alone.
- [x] Every other clip still plays (the run is not reused by attacks). Headless import and the
      full GUT suite pass.
- [ ] The human signs off in the lab and in the arena with a controller.

## Open questions for the human

- Does the run keep its arms-back pose while the player aims or weaves? Or does weaving
  override the upper body (an upper-body layer)?
- Do we want a separate walk or slow jog for small stick tilts? Or does the run just play
  slower?
- Should the cycle speed up slightly during a dash recovery or a chain, or stay fixed?

## Notes
- Review against the [combat animation principles](../../tech/combat-animation-principles.md), especially the locomotion section and checklist.

- Design direction from the Dreamscaper talk (see T-060): keep movement acceleration near
  instant, with no turn-in-place animation. Weight comes from the pose and the overlap, not
  from making the player wait.
- 2026-11-29 (claude), first pass:
  - **Reference:** the human's sheets are in `reference/locomotion/` but left untracked (they
    look like a commercial game's animation keys); `beats.md` is our own reading of the run row.
    The human decides whether the images get committed.
  - **Built** in `locomotion.py` and baked by `export_game_glb.py` (replaces the old Shinobi
    `run` on the Ronin):
    - Each step is STRETCH → FLIGHT → GATHER → DRIVE, as on the sheet.
    - The feet follow planned paths and the legs are solved with two-bone IK on the Ronin's
      real leg lengths, so the planted ball is fixed in the world at 6 m/s.
    - Everything else is keyed to the same phase with staggered lag: pelvis, then spine, chest,
      head, arms, hands, then cloth.
  - **Human feedback mid-pass:** "really exaggerate the anime style movement with stronger
    dashes. that looks pretty soft." So it's now bounding dash-steps:
    - 0.7 s cycle, about 2.1 m a step, short ball-of-foot contacts, 52 % of the cycle in flight;
    - 5 cm pelvis surge at push-off;
    - a hunched gather (about 75° torso lean) against a long, flat flight (about 50–60°);
    - knee drive and reach pushed out; arms straighter and streaming back.
  - **Measured** (`check_run.py`, skeleton only): worst slide 1.2 cm (at the frame the foot
    meets the floor), max reach 98.5 %, pelvis 0.75–0.95 m. GUT `test_locomotion.gd`: the
    planted ball slides under 2 cm, each foot lands once per cycle, there is real flight, the
    torso leans over 35°, the hands trail behind the chest, and the loop is seamless.
  - **Speed match:** `PlayerAnimator.set_locomotion_speed()` plays the run at
    ground speed / `run_cycle_speed` (clamped 0.55–1.3), so acceleration and analog tilt don't
    slide the feet. Idle and every other clip are untouched. GUT 188/188.
  - **Review images** in `review/locomotion/`: `run_v1_mannequin.png` (first, soft) and
    `run_v4_mannequin.png` (dash) on the bare skeleton; `run_gamezoom.png` (the real 640×360
    pixels, 4× enlarged) and `run_closeup.png` from `capture_run.gd`.
  - **Open:**
    - At game zoom the coat panels, flared back for drag, hide much of the scissoring legs.
      Should the flare be calmer so the legs read, or does the streaming coat stay?
    - Two frames dip a toe tip slightly into the floor near touchdown (`check_run.py` reports
      it); fix in the next pass.
    - Not yet reviewed by the human in the lab's review mode or the arena.
- 2026-11-29 (claude), second pass. The human said the deep step-down (the GATHER beat) read as
  hopping, and asked for the angular shape of a sprinter reference instead:
  - The pelvis stays level: it rises and falls 7 cm (was 20 cm), with a 2 cm surge.
  - The push-off leg locks into one straight diagonal behind at toe-off, and the drive thigh
    comes up near horizontal with the shin hanging below the knee. That's the sprinter
    silhouette, on the toe-off frame.
  - The torso is a straight line leaning about 34° from the hips: no spine curl, no hunch
    oscillation.
  - Same 0.7 s cycle and planted feet (0.0 cm slide on the skeleton bake).
  - The new GUT check `pelvis glides, not hops` keeps the pelvis range under 8 cm.
  - `run_v5_mannequin.png` and fresh `run_gamezoom.png` / `run_closeup.png` captures.
  - Arms are still swept back (the ninja direction). The sprinter reference pumps bent arms:
    that's the human's call.
- 2026-11-29: The human confirmed completion of the ninja-run ticket.

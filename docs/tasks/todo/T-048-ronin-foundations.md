# T-048: Ronin Shinobi phase 0: foundations and whole-outfit blockout

- **Owner:** claude
- **Status:** in progress (D0 blockout awaiting sign-off)
- **Branch:** `claude/T-048-ronin-foundations`
- **Depends on:** T-047

## Goal

Prepare the references (crops, index, silhouette masks), rebuild the body to the design's proportions, extend the skeleton with five-finger hands, and build the tooling (build.py, layer shells, pattern drape, weight transfer, compare.py, fit_check.py). Then block out the whole outfit at D0, check it against the turnaround, and settle the open decisions.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 0. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-048-ronin-foundations.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-28 (claude):
  - **References:**
    - `crop_references.py` cuts both sheets into 24 named crops (`reference/index.json`,
      `reference/crops/`, with a check montage).
    - It traces front, side and back silhouette masks. Enclosed gaps, such as between the legs,
      stay empty, and the floor shadow is stripped.
  - **Skeleton** (`rig.py`): 54 bones. That is T-046's body plus five fingers of three bones per
    hand. Index and middle move independently for seals. Finger rolls are set so a turn about
    local X curls into the palm.
  - **Body** (`body.py`): a Skin-modifier body with a flat palm. Heat weights are solved on a
    10x-scaled copy and copied back, because the solver fails on fingers at real size. 0
    vertices fell back. Tested open, fist and seal; the thumb needs its own opposition axis
    when the gloves reach D1.
  - **Tooling:**
    - `build.py` builds the parts in layer order. Each module in `parts/` declares its name,
      layer, pass and skinning: weights copied from the 4 nearest body vertices, or rigid on a
      bone.
    - `shapes.py` has loft (rings with an open-front gap and ragged hems), tube, ribbon and
      ellipsoid.
    - `compare.py` poses the turnaround stance, aligns renders to the masks by height and leg
      centre, scores the overlap, and writes `review/D0_{front,side,back,three_quarter}.png`
      and `review/scores.json`.
  - **D0 blockout:** all 17 parts. The build and compare take about 6 s. Overlap scores:
    front 0.835, side 0.699, back 0.828 (the D0 target is 0.85). Much of the side gap is the
    sheet's own drawing: its side view is deeper and leans more than its front view implies.
    The remaining real misses are hood shape and torso depth.
  - **Not done yet in Phase 0:** the pattern-drape tool and `fit_check.py`. Both are needed for
    D1, and come next, after the human signs off on the blockout.
- 2026-11-28 (claude), after the human's review of the first blockout:
  - **Their verdict:** it looked like a balloon animal, nothing like the flat-shaded, sleek toon
    shinobi. Agreed. Three causes:
    1. Previews used glossy studio lighting.
    2. Nearly every part was a fat, smooth tube.
    3. The silhouette score can't judge style, so 0.83 hid it.
  - **Previews:** now flat toon (`toon.py`), with three bands of each colour and ink outlines
    (inverted shells), close to the game's StylizedMaterial and edge pass. The light term is
    computed from the normal in the shader. Scene lights contributed nothing in background
    EEVEE renders: tested on a sphere with both sun directions.
  - **Shapes, rebuilt thin and sharp:**
    - The outer robe skirt is 7 separate layered panels with gaps and sharp, uneven torn
      points (`shapes.teeth`, `shapes.sector`). The mid robe skirt is 5 panels.
    - The armour is faceted slats.
    - The scarf is a drape, flat wrapped bands, a cowl and thin torn tails.
    - The trousers are separate pleated (faceted) legs.
    - The hood tucks under the scarf, with a shade band so the face sits in shadow.
    - The palette is darker, closer to the sheet's charcoal and purple.
  - The overlap scores dropped slightly (0.77, 0.69, 0.78), because the panels now leave gaps.
    That is expected; style is judged by eye from the toon renders, not by the score.

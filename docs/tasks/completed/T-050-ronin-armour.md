# T-050: Ronin Shinobi phase 2: armour

- **Owner:** claude
- **Status:** done (human signed off, 2026-11-28)
- **Branch:** `claude/T-050-ronin-armour`
- **Depends on:** T-049

## Goal

Build the lamellar shoulder plates with their under-pad (tiers on chains from Clavicle and UpperArm), the forearm guards and the shin guards, through D1 to D3.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 2. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-050-ronin-armour.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-28 (claude), first armour pass, built against the sheet's three armour close-ups
  (`review/closeup_shoulder|forearm|shin.png` beside `reference/crops/detail_*`):
  - **`limb.py`:** pieces built around a limb.
    - `spiral_wrap`: helix strips whose turns lap like shingles.
    - `cross_ties`, `cord_band`, `knot`, `buckle`.
    - `tubes` and `studs`: many small cords or rivets as one mesh.
    - `add_bone`.
  - **Shoulder lamellar, D3:** four broad lames from the shoulder cap to mid upper arm, each a
    row of 7-10 plates with stepped edges and grooved joints. Each lame has a brass lower lip,
    a woven horizontal lace, vertical joint lacing and a rivet per plate, over a quilted pad.
    Each lame has its own bone (`Lame {side}{n}`: the top one on the clavicle, the rest on the
    upper arm), ready for D5 springs to fan the tiers (T-054).
  - **Forearm guards, D3:** a leather cuff, three diagonal leather wraps lapping each other, a
    red cord band, thin crossed ties and a buckled wrist strap. Weighted from the forearm
    beneath (`armskin`).
  - **Shin guards, D3:** a leather greave under a 4.5-turn cloth wrap, a linen top binding,
    thick red cords crossing in three X's, and a knot with tails at the top front. Rigid on
    the shin, and widened 6 mm to clear the calf.
  - **Fit, across 59 takes** (crossings beyond rest, typical pose):
    - plates over the outer sleeves: 0.5 %;
    - bracers over their forearms: 0.1 %;
    - shin guards over the legs: 1.0 %, mostly the heel turning into the greave's lower edge.
  - **Game:** `export_game_glb.py` (T-056) re-exported `shinobi_mage.glb` (119 bones, 44
    clips). Import and GUT pass, 183/183.
  - **Concern for T-054:** the game mesh is now 165k triangles, far above the plan's budget
    (about 60k at LOD0 for close-ups, 15k at LOD1 for gameplay). Levels of detail are needed
    before this ships.

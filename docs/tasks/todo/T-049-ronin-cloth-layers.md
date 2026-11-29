# T-049: Ronin Shinobi phase 1: cloth layers

- **Owner:** claude
- **Status:** in progress
- **Branch:** `claude/T-049-ronin-cloth-layers`
- **Depends on:** T-048

## Goal

Build the real cloth layers, inner to outer, through D1 to D3: inner wrap top, hakama-style trousers, the cross-front mid robe, the three-layer sleeves, and the open outer robe with its hanging panels.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 1. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-049-ronin-cloth-layers.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-28 (claude), first Phase 1 pass, building on Codex's approved Phase 0 portrait model:
  - **Approach:** this keeps the authored, folded panel grids that the human approved rather than
    switching to a cloth-solver drape, which would lose the wind-cut shapes. Folds and fit are
    authored and then checked.
  - **Kimono front (mid robe, D2)** (`garment.py`, which places bands and flaps on a robe's
    surface):
    - The wearer's left lapel laps over the right (decision 2) with a lighter collar band.
    - The right panel's collar shows until it passes under.
    - The inner layer shows in a narrow V, with a light rim.
    - Layers are kept apart by lift: bodice, then flap at 5 mm, then collar at 8.5 mm.
  - **Chest wraps (D2):** now the sheet's crossed X of two linen straps, crossing below the V and
    lifted clear of the lapels. Codex's lapel facings are replaced.
  - **Outer coat (D2):** opens from 80 degrees at the waist to 150 degrees at the neck so the
    kimono front shows, with darker facings on its edges. For D1 fit, its profile now clears the
    bodice by 16 mm everywhere; crossings at rest went from 293 to 10 of 658 triangles.
  - **Outer sleeves (D2):** loose kimono sleeves. They widen to an open, torn end near the
    elbow, with the hanging bag of cloth under the arm. They are rigid on UpperArm until D5.
  - **Trousers (D2):** dense grids (60 by 64 per leg) on Codex's volume profile, with pressed
    pleats, diagonal drag lines and stacked compression folds above the wraps.
  - **All panels (D2-D3):** 2.2 mm cloth thickness, and 193 frayed threads and slivers on the
    torn ends (`fabric.fray_all`). They are added after the fit pass and weighted to each
    panel's last bone.
  - **Tooling:** close-up proofs (`--studio --draft --closeups`: chest, sleeve, hem, trousers).
    `fit_corpus.py` (`--fit-corpus [poses]`) checks each layer against the one beneath it
    across all 59 mocap takes (1,253 poses, about 6 minutes). `--fit-rest` is the quick
    rest-pose version.
  - **Corpus results** (crossings beyond rest, as a share of the outer layer):

    | Pair | Typical pose | Status |
    |---|---|---|
    | Trousers / legs | 0 % (clips only in deep crouches) | OK |
    | Mid robe / body | 0.4 % | OK |
    | Coat / mid robe | 2.1 % before the fit fix | Rest fixed; rerun pending |
    | Outer sleeves / arms | 7 % | Need elbow weights |
    | Kimono sleeves / arms | 11 % | Need elbow weights |
    | Skirt panels / trousers | 3.9 % | Expected until D5 chains |

    The trousers' 861 crossings at rest are the waist and cuff tucks under the obi and the shin
    guards.
  - **Next:**
    - D1 weights for both sleeves at the elbow, then rerun the corpus.
    - D3 on the mid robe and coat edges (turned hems, seam lines).
    - The human's review of `review/portrait.png` and `review/closeup_*.png`.

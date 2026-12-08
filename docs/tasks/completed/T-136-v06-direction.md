# T-136: Record the fixed-camera direction and plan the next tickets

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-136-v06-direction`
- **Depends on:** none

## Goal

Write down what the human decided on 2026-12-08 (a Hades-like on a fixed top-down camera) and
turn the follow-up into decision-log rows and tickets. Docs only; no game code.

## May touch

- This ticket, `docs/tasks/README.md`, `docs/decisions.md` (PROPOSED rows)
- New tickets in `docs/tasks/todo/`

## Done when

- [x] Decision 58 records the fixed top-down camera.
- [x] Decisions 59 (one moveset, tool on B only, natures as the build layer) and 60 (four-gate
      animation pipeline) are proposed.
- [x] T-137, T-138 and T-139 exist in `todo/`.
- [x] Human accepts, revises or rejects decision 59. Approved 2026-12-08 ("Yes, approve 59").
- [x] T-140, T-141 and T-142 exist in `todo/` for decision 59.
- [x] The two items decision 58 leaves open are carried into T-141, which lists them as open.

## Notes

### 2026-12-08, claude

- **Open, the human's call:** the render style (ink print, soft cel or pixel art) and whether
  the jump (decision 56, T-130) stays now that the follow camera it was built for is not the
  default.
- **Decision 59 is approved.** T-140 cuts the Y link, T-141 brings the locked design docs to
  v0.6, and T-142 designs the nature boons. The design docs are not edited on this branch.
- **Numbering:** T-127 (Wind Step retirement) merged to `main` on 2026-12-08 as decision 61,
  renumbered from 57. T-139 and T-140 no longer wait on it.
- `gemini/T-135` holds an uncommitted board row for T-135; this branch skips that number.

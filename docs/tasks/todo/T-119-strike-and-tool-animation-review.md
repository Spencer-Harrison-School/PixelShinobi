# T-119: Review taijutsu and ninja tool animations

- **Owner:** codex
- **Status:** todo
- **Branch:** codex/T-119-strike-and-tool-animation-review
- **Depends on:** T-117

## Goal

Review each clip using the playback and approval procedure in T-117. Deliver a short list of replayable findings for individual human decisions.

## May touch

- This ticket and docs/tasks/README.md for board status.
- New docs/tasks/todo/T-###-*.md implementation tickets for human-confirmed findings, using the next unused board ID.

## Playback

Check each strike on hit and whiff. Compare the contact pose to the active window and reaction. Check tool release against projectile spawn, the returning giant shuriken against its catch, and the sword combo and spin across phase boundaries. Record the retained shuriken slash and both mocap references as Lab-only. Use those references for comparison.

| Clip or state | Ronin Lab | Trial rig Lab | Arena | Finding IDs |
|---|---|---|---|---|
| charged_heavy | pending | pending | pending | |
| gp_double_palm | pending | pending | pending | |
| gp_opening_palm | pending | pending | pending | |
| gp_piercing_palm | pending | pending | pending | |
| light_1 | pending | pending | pending | |
| light_2 | pending | pending | pending | |
| light_3 | pending | pending | pending | |
| mocap_cross_r | pending | pending | pending | |
| mocap_light_1 | pending | pending | pending | |
| tool_giant_catch | pending | pending | pending | |
| tool_giant_sweep | pending | pending | pending | |
| tool_giant_sweep_hold | pending | pending | pending | |
| tool_giant_throw | pending | pending | pending | |
| tool_giant_wire_hold | pending | pending | pending | |
| tool_kunai_link | pending | pending | pending | |
| tool_kunai_throw | pending | pending | pending | |
| tool_shuriken_slash | pending | pending | pending | |
| tool_shuriken_throw | pending | pending | pending | |
| tool_sword_spin | pending | pending | pending | |
| tool_sword_spin_end | pending | pending | pending | |
| tool_sword_spin_start | pending | pending | pending | |
| tool_sword_strike | pending | pending | pending | |
| tool_sword_strike_2 | pending | pending | pending | |
| tool_sword_strike_3 | pending | pending | pending | |

## Findings and decisions

Assign stable IDs such as T-119-01. Put exactly one sentence in each Issue cell.
Evidence records the revision, model, scene, input sequence, facing, playback speed and
frame or timestamp, plus a capture path when available. Leave Decision pending until the
human explicitly confirms, revises or dismisses that sentence. Record the human's wording
and decision date. A revised sentence needs a fresh decision.

| ID | Issue | Evidence | Decision | Fix ticket |
|---|---|---|---|---|

## Done when

- [ ] Every entry has a result, including clear results and documented playback limitations.
- [ ] Each finding has a stable ID, one sentence describing one visible issue and its gameplay consequence, and a capture or reproducible input, facing and timestamp.
- [ ] The human has reviewed each finding. Record confirm, revise or dismiss individually and resubmit revised wording.
- [ ] Each confirmed finding links to a subsequent scoped fix ticket and a matching before/after check.

## Notes

Awaiting playback review.

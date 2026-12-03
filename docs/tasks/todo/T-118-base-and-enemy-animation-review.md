# T-118: Review locomotion, weaving, reactions and enemy motion

- **Owner:** codex
- **Status:** todo
- **Branch:** codex/T-118-base-and-enemy-animation-review
- **Depends on:** T-117

## Goal

Review each clip using the playback and approval procedure in T-117. Deliver a short list of replayable findings for individual human decisions.

## May touch

- This ticket and docs/tasks/README.md for board status.
- New docs/tasks/todo/T-###-*.md implementation tickets for human-confirmed findings, using the next unused board ID.

## Playback

Check foot plants, loop seams and the transition from dash landing into the next input. Compare the four sign silhouettes while stationary and while moving. Test repeated signs, casting, hit and death. Enumerate the procedural grunt and sparring partner states at the audited revision and add a row for each. Compare the first readable enemy tell with the damage window and check how each reaction settles or recovers.

| Clip or state | Ronin Lab | Trial rig Lab | Arena | Finding IDs |
|---|---|---|---|---|
| cast_release | pending | pending | pending | |
| dash | pending | pending | pending | |
| dash_land | pending | pending | pending | |
| death | pending | pending | pending | |
| hit | pending | pending | pending | |
| idle | pending | pending | pending | |
| run | pending | pending | pending | |
| run_launch | pending | pending | pending | |
| twin_weave | pending | pending | pending | |
| weave | pending | pending | pending | |
| weave_down | pending | pending | pending | |
| weave_left | pending | pending | pending | |
| weave_right | pending | pending | pending | |
| weave_up | pending | pending | pending | |

### Procedural enemy coverage

Check both Grunt and SparringPartner for each inherited state below. Reconfirm the states
at the audited revision and add distinct trapped, recoil or deflection presentations when
they produce additional motion. Mark each scene limitation explicitly.

| State | Grunt Lab | Grunt arena | SparringPartner Lab | SparringPartner arena | Finding IDs |
|---|---|---|---|---|---|
| APPROACH | pending | pending | pending | pending | |
| WINDUP | pending | pending | pending | pending | |
| LUNGE | pending | pending | pending | pending | |
| RECOVER | pending | pending | pending | pending | |
| HIT_STUN | pending | pending | pending | pending | |
| DEAD | pending | pending | pending | pending | |
| STAGGER | pending | pending | pending | pending | |
| FLYBACK | pending | pending | pending | pending | |
| POP_UP | pending | pending | pending | pending | |
| KNOCKDOWN | pending | pending | pending | pending | |

## Findings and decisions

Assign stable IDs such as T-118-01. Put exactly one sentence in each Issue cell.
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

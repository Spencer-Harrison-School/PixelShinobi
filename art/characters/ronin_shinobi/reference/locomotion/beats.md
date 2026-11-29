# T-059: beats read from the human's key-frame sheets

The sheet images (`keyframes_locomotion.webp`, `keyframes_jump_hit.png`) stay local and untracked
until the human confirms they can be committed (they look like a commercial game's animation keys).
This file is our own reading of them, used as motion reference only. The character design is ours.

## Run (8 keys, two steps)

Each step has four beats. `locomotion.py` builds them:

| Beat | Shape | In the clip (cycle share, right-foot step) |
|---|---|---|
| STRETCH | rear leg pushes off far behind, front leg reaches; long, low, torso near horizontal | toe-off, 0.20 |
| FLIGHT | both feet up, legs scissored wide, rear leg trailing high | 0.20–0.50 |
| GATHER | front foot under the body, deep knee, rear heel tucked to the seat; the most compact shape | touchdown 0.0, lowest 0.09 |
| DRIVE | swing knee drives forward and up; the body rises | 0.15 |

Throughout: the torso leans hard from the hips (about 50–75° in the clip), the head stays level
and forward, the arms are swept back and quiet, and the feet land lightly on the balls.
The human's direction on 2026-11-29: "shape change, fluidity, effortless", then "really
exaggerate the anime style movement with stronger dashes". So each step is a bounding
dash-step of about 2.1 m with a pelvis surge, not a jog.

## Other rows (later tickets)

Walk, Turn, Stop, Sneak, Run-Turn, Jump-Land, Jump-Low and Hit are on the sheets too. They are
not in T-059's scope. Stop and Run-Turn are the natural next pieces, and Hit feeds T-062.

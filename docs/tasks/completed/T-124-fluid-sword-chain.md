# T-124: Fluid sword link chain

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-124-fluid-sword-chain`
- **Depends on:** T-123 (stacked branch, human merge pending)

## Goal

Rework the sword's three-hit Y chain into connected, fluid motion using the overhaul fundamentals in `docs/tech/combat-animation-principles.md` and the Skullgirls-informed review procedure in T-117. Keep clear anticipation and fast contact while improving arcs, overlap, weight transfer and follow-through at the current third-person gameplay camera.

## May touch

- `docs/tasks/README.md`, this ticket in todo/in-progress/completed
- `art/characters/ronin_shinobi/tool_clips.py`
- `art/characters/ronin_shinobi/check_sword_chain.py`
- `game/actors/player/model/shinobi_mage.glb` (exported through the established pipeline)
- `game/data/tools/sword.tres` (link animation mapping and movement curve)
- `game/actors/player/player_animator.gd` (only if a measured transition issue needs integration)
- `game/render/sword_chain_capture.gd` and `.uid` (loads the two existing scenes)
- `game/tests/actors/test_sword_chain_fluidity.gd` and `.uid`
- `art/previews/T-124/` (captures and motion metrics)

## Done when

- [x] Three distinct silhouettes show load, strike/contact, follow-through and settle from front/side/rear third-person views.
- [x] The chain has curved hand/blade paths, staggered foot/hip/chest/hand motion, fast contacts and readable overlap.
- [x] Buffered Y1 -> Y2 -> Y3 flows through compatible hand-off poses without returning through neutral guard.
- [x] A front-foot step and rear-foot catch-up explain the existing 0.3 m lunge, with planted support motion measured within 5 cm.
- [x] Measured contact/recovery fractions still match the existing active windows. Input, damage, total travel and defensive cancels remain consistent.
- [x] Check idle/run -> Y, Y -> taijutsu in both styles, Y -> spin, and dash interruption in both existing scenes.
- [x] Export/import, focused regression checks and rendered normal-speed/slow review pass. Record frame/time evidence against the animation-principles checklist.
- [x] Another agent reviews the final changes and findings are resolved. Human owns merge.

## Notes

Human requested a sword-animation ticket and then explicitly authorized implementation on 2026-12-03. This ticket covers the three-hit link ability and its boundaries. The spin's separate clip set remains its own ability under the one-ticket-per-ability rule. The existing startup/active/recovery durations, damage, recharge and total lunge are the baseline. Review at current native-resolution perspective gameplay scale, with silhouette/slow-motion checks informed by the older pixel-scale principles.

## Implementation and animation review

Reauthored the three sword links as a rising diagonal, returning diagonal and crossing finisher. Curved passing poses replace the long static windup and simultaneous torso unwind. Hip drive precedes chest and hands, contact has a short hold, and follow-through carries into the next loaded pose. Immediate entry remains responsive; buffered links no longer reset through guard. A later input still has its own readable anticipation.

The lead foot steps during startup, plants at contact, and the rear foot catches up. The travel curve spends 90% of the existing 0.3 m lunge by contact and completes during active time. The exported skeleton and gameplay curve are checked together: both support phases stay within 5 cm, and hands/feet/hips/chest at every buffered boundary stay within 5 cm and 0.15 radians of the next entry.

| Principle | Evidence |
|---|---|
| Anticipation and staging | Distinct loaded poses; front/side/rear contact stills under `art/previews/T-124/after/`. Reviewed against matching baseline captures at current perspective scale. |
| Timing and spacing | Contact stays at gameplay 0.20 s; active lasts 0.14 s. Source contact frames at 60 fps: 10.50, 10.50, 14.62. Source recovery frames: 18.90, 18.90, 24.08. The animator remaps these markers into gameplay phases. |
| Arcs and overlap | Curved hand passing poses, staggered pelvis/chest/hand drive, short contact hold and eased follow-through. Before/after motion sheets and hit/whiff reels cover both supported scenes. |
| Continuity | Earliest buffered handoff is 0.40 s. Regression samples actual imported bones at all three handoffs, including Y3 back to Y1. |
| Weight and travel | Analytic two-bone leg poses keep the supporting ankle planted while the other foot steps. Thirteen samples per support interval per clip; 0.27 m travel at contact, 0.30 m total. |
| Recovery and responsiveness | Run entry, late Y2, both taijutsu styles, return to Y3, spin entry and dash interruption execute through the normal player/router in Lab and arena. Four transition reels complete all stages. |

Normal-speed 60 fps before/after hit and whiff reels, quarter-speed Lab whiff/arena hit reels, nine contact stills per version and motion-marker JSON are in `art/previews/T-124/`. Transition reels and temporal contact sheets are in its `transitions/` directory. The capture helper loads only the existing Lab and arena and writes raw frames outside the repository.

Only the three sword-link animation channels changed in the 38-clip GLB; independent review compared exported channel data with T-123. Sword damage remains 12/12/16, startup/active/recovery remain 0.20/0.14/0.34 (finisher recovery 0.40), and the normal player-simulation regression confirms all three cuts connect once for 40 damage. Shared animator code and the spin animation retain their existing behavior.

## Validation

- Blender export and final Godot headless import pass. Full GUT suite: **598/598 tests, 10,441 assertions, 69 scripts** (74.18 s). `git diff --check` passes.
- Focused sword regression: 4 tests, 67 assertions pass, including imported bone continuity, support-foot planting, damage/timing, dash cancellation and normal simulation hits.
- Final independent review by `review_sword_chain`: no actionable findings; independently reran 4/4 tests and 67 assertions and reviewed the final capture helper and Lab/arena transition sheets.
- Rendered Lab/arena hit/whiff and both-style transition captures complete successfully. The existing missing-stencil warning disables the optional ghost trail; headless dummy-renderer teardown also emits existing cleanup warnings.

Human merge remains pending with the T-121 -> T-122 -> T-123 -> T-124 stack.

## Outcome

Completed 2026-12-03 on `codex/T-124-fluid-sword-chain`. The three-link sword chain has connected carry poses, staggered motion and planted stepping, with gameplay timings and damage preserved. Independent review passed; ready for human merge after its stacked dependencies.

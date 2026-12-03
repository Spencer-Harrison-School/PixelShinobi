# T-117: Plan the character animation review

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-117-animation-review-plan`
- **Depends on:** none

## Goal

Give the human a reproducible way to judge each animation and approve individual findings before fixes enter the backlog.

## May touch

- This ticket, the two diagnostic tickets T-118 and T-119, and `docs/tasks/README.md`.

## Review procedure

1. Start each diagnostic pass by recording the revision, model and clip inventory. Start with the production Ronin. The alternate TripoSG rig exports the same names; check each clip on that rig in the Shader Lab and label model-specific findings. Include procedural enemy actions and reactions. Record review-only clips and states that cannot be triggered in the arena.
2. Watch the whole action at normal speed first. In the Shader Lab, watch it facing toward, across and away from the gameplay camera. Use slow playback or frame stepping to locate the first frame that explains a visible problem. Play reachable actions in the arena at 640×360, including entry, interruption and exit. Record the input, facing, scene, and frame or timestamp so the human can replay it.
3. Apply the supplied Skullgirls talk alongside `docs/tech/combat-animation-principles.md`. At gameplay size, can you identify the action from its silhouette? Which pose carries its meaning, and does it hold long enough? For strikes, trace anticipation, fast travel, contact and recovery. Check whether drag, cloth follow-through, a smear or a brief overshoot clarifies the path when spacing is wide. These are options. A missing smear alone is no finding.
4. Compare what the motion promises with what the game does. Does player startup register on input? Does an enemy telegraph leave time to react? Does the held impact pose coincide with contact, hit stop and the target's reaction? Do the feet explain the travel? Can the next action read cleanly out of recovery? Judge loops and hand signs against their own purposes.
5. Give every clip or procedural state a coverage row with model, Lab result, arena result and finding IDs. Use “clear” for a checked clip with no key issue, and “unverified” with a reason for missing evidence. Group duplicate observations under one ID only when the same symptom and decision apply.
6. Present findings in small batches. Each row has a stable ID, **one sentence describing one visible issue and its consequence**, a capture or reproducible playback cue, and a decision. Example wording only: “During [clip and phase], [visible event] makes [action or cue] hard to read.” Keep proposed fixes out of the sentence. Human choices are **confirm**, **revise** or **dismiss**. Return revised wording for confirmation. Silence leaves an item pending.
7. Once the human confirms a sentence, create a scoped implementation ticket for the affected ability or shared system. Copy the approved sentence and ID, evidence, files the ticket may touch, and a before/after acceptance check at the same camera, speed and gameplay event. Link the ticket back to the finding. Pending and dismissed rows stay in the review record.

## Done when

- [x] The diagnostic tickets together cover the exported character clips and procedural enemy motion.
- [x] Both tickets specify evidence, individual decisions and the confirmation gate for fix tickets.
- [x] Another agent reviews the plan before the human merges it.

## Notes

Planning only. The baseline export on e823150 has 38 named animations on each player model, including two mocap references. Diagnostic results belong in the two tickets below.

2026-12-03 outcome. Verified all 38 normalized export names against 38 unique coverage rows. Added explicit procedural enemy states and individual findings/decision tables. Independent agent review approved the plan after correcting diagnostic-ticket scope to permit confirmed-issue ticket creation. Staged whitespace checks passed. Playback diagnosis remains assigned to T-118 and T-119.

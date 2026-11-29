# T-055: Document stance progression trees, stance orbs, and 4-jutsu starting loadout

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-055-stance-progression-trees`
- **Depends on:** none

## Goal

Record the human's approved progression direction as Decision `#38` (`PROPOSED`) in `docs/decisions.md`, keeping the locked v0.3 design docs unchanged until a v0.4 reconciliation pass.

## May touch

- `docs/decisions.md`
- `docs/tasks/README.md`
- `docs/tasks/todo/T-055-stance-progression-trees.md`

## Done when

- [x] Decision `#38` (`PROPOSED`) is appended to `docs/decisions.md` covering stance passive trees, stance jutsu trees, stance-colored souls-like orb drops, permanent unlocks with souls-like banking risk, the 4-jutsu starting loadout with cross-stance mixing, the in-run reward shift, terminology mapping, and the deferred chakra-nature footnote.
- [x] Locked v0.3 design docs (`docs/design/00-pitch-and-pillars.md`, `01-combat-and-magic.md`, `02-progression.md`) remain untouched.
- [x] Task board (`docs/tasks/README.md`) is updated and next ticket number is incremented to `T-056`.

## Notes

- Human confirmed in conversation (2026-11-28):
  - **Terminology:** "Stance" maps to existing Taijutsu Style (`Wind Step`, `Gentle Palm`, `Stone Fist`); "Hidden Jutsu" maps to existing Forbidden Jutsu (twin-weave).
  - **Two trees per stance:**
    1. **Stance Passive Tree:** 5 tiers total, 1 passive per tier, culminating in a tier-5 **Mastery** passive; each passive grants a benefit to that stance.
    2. **Stance Jutsu Tree:** unlocks jutsu specific to that stance.
    - *Footnote (deferred):* Chakra nature may later influence these trees, kept out of scope for now.
  - **Stance resource:** Slain enemies drop a stance-specific currency (souls-like orbs colored to the active stance) used to unlock both stance passives and stance jutsu. Unbanked orbs carry souls-like risk during a run (can be lost/recovered before banking); unlocked tree nodes persist permanently across runs.
  - **4-jutsu starting loadout:** Players choose up to 4 jutsu at run start (any mix of normal and hidden/forbidden jutsu, 4 max) from all jutsu unlocked across stances, enabling cross-stance experimentation.
  - **In-run rewards:** With the 4-jutsu loadout set at run start, in-run room rewards focus on seal scrolls, rank-ups, techniques, and chakra rather than jutsu scrolls.
- **Follow-ups (out of scope for T-055):**
  - Reconcile locked v0.3 design docs (`00`, `01`, `02`) into v0.4 alongside Decisions `#34`–`#38`.
  - Specify banking/recovery mechanics for souls-like stance orbs (e.g., banking at floor clear, rest/shop rooms, or boss defeat, and corpse-run/drop recovery rules) and concrete per-stance passive/jutsu tree content in implementation tickets.

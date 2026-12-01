# T-083: Ninja tools 2: giant shuriken with wire, sword with twin spin

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-083-giant-shuriken-wire-and-sword`
- **Depends on:** T-082

## Goal

Add the last two tools on top of T-082's tool data and ammo system:
- the giant shuriken, with its LT wire steering;
- the dual-wield sword, with its twin spin.

## May touch

- `game/core/data/ninja_tool_def.gd`: wire and twin-spin tuning (human approved 2026-11-30)
- `game/core/combat/`: wire steering, twin spin
- `game/data/tools/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`
- `game/ui/combat_hud.*`
- `game/tests/`

## Done when

- [x] **Giant shuriken: Y** is a wide melee sweep (AoE).
- [x] **Giant shuriken: B**
  - throws one slow ranged AoE shuriken (ammo 1);
  - it comes back by itself at the end of its flight;
  - if it stops against a wall, walk over it or wait for its recharge.
- [x] **Wire:**
  - While the giant shuriken is in flight, **holding LT** lets the right stick steer it.
  - Steering bends its path with inertia (exported tuning).
  - The left stick still moves the player.
  - Flight ends at a wall, at lost momentum, or at **6 s**.
  - **Releasing LT drops the wire** and the shuriken comes back.
- [x] **Sword: Y** is a main-blade link with more reach and commitment than taijutsu.
- [x] **Sword: B (twin spin):**
  - moves **half the dash distance**;
  - deals circular AoE damage over its duration;
  - **invulnerable only while spinning**, not during startup or recovery;
  - the dash cancels its recovery.
- [x] **Twin spin charge:** one charge, recharging over 2.5–3 s on T-082's ammo component.
- [x] All hits are direct hits. The chain resumes after Y and B.
- [x] Both tools are selectable in the run picker; checked in the Shader Lab and the arena.

## Notes

- 2026-11-30 (Codex): started from T-082 commit `49d65d7` in isolated worktree
  `C:/Users/Spenc/Projects/PixelMages-T-083`, at the human's explicit request to build on
  that branch before merge. Requested and received scope expansion for `NinjaToolDef`.

Placeholder animation is fine; the dual-wield set and sheathing are round 2. Test the wire with
a controller: the open question is whether the right thumb can get back to the face buttons
quickly enough.

## Outcome and review (Codex, 2026-11-30)

Implemented on `codex/T-083-giant-shuriken-wire-and-sword`, based on T-082's `49d65d7`.
Main is already an ancestor of that base; no other lane's unmerged changes were pulled in.

- `NinjaToolDef` owns exported flight, steering, return, re-hit and twin-spin tuning.
  Giant shuriken: one item, 6 m/s launch, up to 6 s flight, 8 s fallback recharge.
  Sword: one spin charge, 2.75 s recharge, half the player's current dash distance.
- `GiantShurikenProjectile` owns flight and crowd contacts. Its swept enemy capsule pierces
  groups, respects world occlusion, and shares one attack id with a 0.35 s damage re-hit gate.
  LT/right-stick (Ctrl/arrows) bends the heading at a bounded turn rate with momentum loss.
  Releasing an engaged wire, timeout, or low speed recalls the item; wall contact leaves a
  normal floor pickup. Recall is retrieval and deals no extra hits. Disabling live input
  drops the wire, so the lab never retains a stale steering command.
- The player owns wire input without changing movement or committed attack aim. Its existing
  simulation clock advances flight, ammo and the reused `WireRope` visual, including lab pause.
  Death, removal, selection changes and token expiry use T-082's projectile cleanup.
- Sword Y has a longer, committed hit volume. Twin spin has circular contacts throughout
  its active window, with a 0.2 s damage re-hit interval and a single attack id. Charge spends
  at spin activation, invulnerability covers active frames only, and dash cancels recovery
  only. Weaving cannot cancel startup or the spin; startup/recovery can take damage.
- Buffered B rechecks ammo at execution. X/Y/B preserve the light chain for both styles.
  All tool damage uses the existing direct-hit/chakra/enhancement path.
- Router travel notifications preserve each segment's scale and committed direction even
  when accelerated attacks cross phase and follow-up boundaries in a tick. Completed attack
  displacement leaves no residual locomotion velocity.
- Primitive giant-shuriken mesh and existing palm/spin clips remain placeholders. Hand sockets,
  equipped models and authored tool animation stay with T-095/T-100 through T-104.

Validation and remaining human checks:

- Godot 4.7.2 headless import passes; new script `.uid` files included.
- Final full GUT: **385/385 passed**, **8,786 assertions**. `git diff --check` passes.
  The existing legacy jutsu-shape test still reports two unfreed children (one GUT warning).
- Both actual scene pickers exercise all four tools and their recharge/HUD state. The lab
  integration also verifies pause. Added 22 focused T-083 tests, including wire input plus
  simultaneous movement, wall/return behavior, crowd hits, phase/charge gates, and accelerated
  spin travel/redirect regressions.
- Forward+ / Vulkan captures inspected for giant-shuriken wire and sword spin in **both**
  Shader Lab and arena. Reproduce using `game/tests/capture_t083_tools.gd`; output PNGs live
  outside the repo at `C:/Users/Spenc/Projects/PixelMages-T-083-captures`.
- Independent agent review (`review_t083`) completed with no remaining actionable findings
  after fixes for accelerated travel and stale disabled-input wire steering.
- Physical controller/thumb comfort remains a human playtest. At extreme attack speeds,
  melee contacts still use the existing per-physics-tick sampling; accelerated travel tests
  verify displacement and direction, not swept collision invariance at arbitrary rates.
- Existing lab picker/legend text still says tools are pending (already noted by T-082).
  Render adapter files are outside this ticket's scope. The graphical capture process reports
  7 texture RIDs at shutdown; captures render correctly with no runtime script errors.
- Human merges. Keep the ticket in review until merge.

- 2026-11-30 (claude, review and merge): reviewed against the done criteria and merged to main
  at the human's request. Merge reconciled with T-090: `step_simulation` advances swing hits,
  travel and the router at `effective_attack_playback_rate()` (Overcharge's clamped rate, max
  2.2x) with the buffer on real time. Two accelerated-spin tests adapted to the cap: the
  one-tick spin test lifts the animator's cap for itself; the redirect test steps 0.1 s of
  attack time at the capped rate. 411/411.

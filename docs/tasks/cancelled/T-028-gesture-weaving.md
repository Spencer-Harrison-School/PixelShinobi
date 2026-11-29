# T-028: Learnable hand-sign gestures and prepared ninjutsu

- **Owner:** codex
- **Status:** cancelled
- **Branch:** `codex/T-028-gesture-weaving`
- **Depends on:** T-004, T-003, T-006, T-017, T-023, T-027

## Goal

Replace one-flick signs and cast-on-trigger-release with a learnable hand-sign vocabulary.
Each sign is a distinct right-stick gesture; ordered sign recipes prepare a ninjutsu for
later aimed execution. Keep both thumbs on the sticks during ordinary combat by moving
primary combat actions to RB, LB, RT and LT.

## Design contract and decisions

Human direction: gesture patterns produce named hand signs; required signs make a known
ninjutsu available; weaving and casting are separate actions. Learning a sign should help
with several techniques. This is a fixed recipe system, not a free-form spell grammar or
an unordered inventory of sign tokens.

Decision 34 in `docs/decisions.md` records the proposal against the locked v0.3 design.
Do not edit locked design docs. Before implementation, have the human resolve the specific
binding and recipe/progression choices below; record the agreed choices in this ticket
and the decision log. Ticket creation does not approve every suggested default.

### 1. Controller layout and ergonomics

Candidate starting layout: left stick moves, right stick aims, LB dashes, RB handles
taijutsu, LT holds weaving mode, RT executes prepared ninjutsu. Releasing LT never casts.
While LT is held, right-stick gestures temporarily replace aim; releasing LT restores aim
without interpreting the final gesture as an aim command. Require neutral stick re-entry
before accepting a fresh aim deflection so the last sign cannot yank facing sideways.

Resolve the five-actions/four-shoulders conflict explicitly: light, heavy, dash, weave,
and cast currently need separate semantics. Prototype and present a concrete mapping that
preserves light/heavy branches, charging, dash cancellation, and independent aimed casts.
Do not silently drop XY/XXY branches, add thumbstick clicks for frequent actions, or assume
players use four fingers on the shoulders. If tap/hold taijutsu is proposed, demonstrate
immediate light response and explain how heavy branches remain available before adopting it.
Include a practical remappable keyboard/mouse fallback with no mouse-to-arrow-key hand swap.

### 2. Gesture -> sign -> recipe -> prepared technique

- Make hand signs Resources containing stable identity, display name/glyph, gesture pattern,
  recognition tolerances and a sign-pose identifier for T-029. Keep raw motion symbols
  distinct from recognized hand-sign identities in code and UI.
- Pilot three learnable signs and two known ninjutsu, Bullet and Wall, with at least one
  shared sign. Start with short gestures (roughly two or three directional motions) and
  short recipes; final gestures and names are tuning content, not hard-coded engine rules.
- Define gesture boundaries, neutral return, diagonal handling, timeout/reset, and repeated
  direction behavior. Completion must be unambiguous: reject duplicate/prefix-ambiguous
  gesture definitions or use an explicit delimiter that is visible in the lab.
- Preserve an ordered sequence of completed signs when leaving weaving mode. Allow later
  weaving to resume that sequence. An incomplete/invalid gesture does not erase completed
  signs. Provide discoverable undo and clear controls that cannot accidentally cast.
- A valid known recipe makes one ninjutsu ready. Show its name, signs and readiness clearly.
  Finalize preparation explicitly on weave exit so recipe prefixes cannot auto-consume input.
  Validate recipe uniqueness and define prefix behavior rather than relying on asset order.
- Store at most one prepared technique initially. While it is ready, normal movement,
  aiming, taijutsu, dashing and ordinary damage preserve it. Editing/replacing it requires
  an explicit, visible action; further weaving cannot silently overwrite it.
- RT casts using aim at execution time, not the heading from weave entry. A successful cast
  consumes preparation exactly once and spends chakra atomically. Preparation is not chakra.
  Insufficient chakra preserves readiness, spends nothing, and gives clear feedback.
- No automatic expiry in the pilot. Death/scene restart clears preparation. Invalid cast
  requests cannot spawn a jutsu or spend full cost; explicitly settle how the existing small
  fizzle cost applies without penalizing ordinary gesture correction.
- Recharge pauses only during active weaving, not while carrying a prepared technique.
  Dashing exits weaving immediately and discards only the unfinished gesture, preserving
  completed signs or the prepared technique.

### 3. Learning, feedback and lab

- Track learned hand signs separately from known/carried jutsu. Unknown signs cannot be
  added; unknown/non-carried recipes cannot prepare a technique. Keep the four-jutsu limit.
- Supply a small tutorial/debug learning flow: introduce a gesture, practice it, learn it,
  then discover a second recipe reusing it. Expose learn/unlearn/reset controls in the lab.
  Use Resource data and the existing scroll model where appropriate; a full reward draft,
  persistence system or skill tree is outside this task.
- HUD distinguishes gesture progress, completed named signs, matching recipe, prepared
  technique and insufficient chakra. A completed sign has distinct visual and audio
  confirmation; use T-018 placeholders until T-029 supplies real hand poses.
- Extend Weave Lab to display gesture traces, recognition/rejection reasons, learned signs,
  buffered recipe, readiness and explicit cast events. Record raw samples for tuning.
- Existing twin weave must not trigger accidentally under the new shoulder layout. Document
  its compatibility and agree whether it is adapted or explicitly deferred in this pilot;
  do not invent a second ultimate system or leave a hidden conflicting trigger chord.

## Architecture

Keep recognition and matching deterministic and independent of scene nodes:
`WeaveInput -> gesture recognizer -> hand-sign sequence -> JutsuMatcher -> prepared state
-> explicit cast request -> JutsuCast -> JutsuSpawner`.
The matcher remains pure logic. Content stays in Resources; adding signs or recipes must
not require changes to core code. Prepared state is explicit, separate from locomotion and
weaving states, with a single owner and a documented interface for T-029 animation hooks.
Preserve nature verbs, chakra flow, controller hot-plug/device selection and input deadzones.

## May touch

- `game/core/weave/`
- `game/core/input/game_input.gd`
- `game/core/data/hand_sign_def.gd`, `game/core/data/hand_sign_def.gd.uid` (new)
- `game/core/data/jutsu_def.gd`, `game/core/data/scroll_def.gd`
- `game/data/hand_signs/` (new), `game/data/jutsu/`, `game/data/scrolls/`
- `game/actors/player/` except `model/`
- `game/ui/combat_hud.gd`, `game/ui/combat_hud.tscn`
- `game/debug/`
- `game/project.godot` (input mapping only)
- `game/tests/core/`, `game/tests/actors/test_player_combat.gd`, `game/tests/ui/`
- `.uid` sidecars for added/moved scripts and resources within this scope
- `docs/tasks/todo/T-028-gesture-weaving.md`, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [ ] Binding map, gesture/recipe rules, learning defaults, fizzle behavior and twin-weave
      handling are agreed and documented; locked-doc conflicts are recorded in the log.
- [ ] Three distinct signs can be learned and recognized reliably, and shared signs prepare
      Bullet and Wall through data-defined recipes without code changes per recipe.
- [ ] LT release never fires. A player can prepare, aim elsewhere, fight/dash, then explicitly
      cast the prepared jutsu once; insufficient chakra preserves it.
- [ ] Partial gesture failure, undo/clear, recipe ambiguity, ready-state replacement,
      controller disconnect, death and restart all have defined, verified behavior.
- [ ] Pure tests cover clean/noisy gestures, held input/no duplicate signs, ambiguity,
      unknown signs/jutsu, recipe order, resume/clear, and atomic preparation consumption.
      Integration tests cover dash preservation, current cast aim and chakra behavior.
- [ ] Import runs after new class_name scripts; all relevant GUT tests pass; .uid files
      accompany new scripts/resources. Native-window controller routing works in arena_main.
- [ ] Human Xbox-controller playtest: move and weave, release and re-aim, dash and strike,
      cast later; both thumbs remain on sticks and no unintended cast occurs. Record sample
      recognition success, false positives, preparation time and ergonomic feedback.
- [ ] Compare immediate-release casting with preparation in a short encounter; record
      whether players still weave during combat rather than only before rooms. Tune from
      observations before adding expiry or stockpile penalties.
- [ ] Independent agent review completed; status moved to review for human merge.

## Notes

- 2026-11-27: Ticket requested by human after controller playtest and control-system design
  discussion. Implementation has not started. T-029 owns final animation/cloth/impact quality.
- 2026-11-29 (claude, T-077): **Cancelled.** Superseded by decision 39 (T-071 and T-072).
  Active jutsu now cast from static buttons (LB/RB), so weaving no longer prepares a cast.
  Weaving builds a chakra word buff instead. Gesture-pattern signs were never started.
  Decision 34 is marked superseded in decision 40.

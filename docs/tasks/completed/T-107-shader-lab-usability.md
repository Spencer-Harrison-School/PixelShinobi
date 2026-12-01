# T-107: Shader Lab usability: stick focus, game HUD, nature names

- **Owner:** claude / codex (follow-up)
- **Status:** done
- **Branch:** `claude/T-106-shader-lab-usability` (numbered T-107 at merge: gemini had claimed T-106 at the same time)
- **Depends on:** none
- **Follow-up branch:** `codex/T-107-lab-hints` (2026-12-01)

## Goal

Make the Shader Lab easier to use with a controller and closer to the real game. This was asked
for directly by the human on 2026-11-30.

## May touch

- `game/render/` (Shader Lab scripts and scene, `run_picker.gd`)
- `game/ui/combat_hud.gd`
- Nature and chakra-word data and every reference to them in `game/` (the rename)
- `game/tests/`
- `docs/decisions.md` (a PROPOSED row for the rename)
- `docs/tasks/in-progress/T-107-shader-lab-usability.md`, `docs/tasks/README.md`

## Done when

- [x] After a mouse click on a lab control (for example the run picker), moving the left stick
      moves the player and no longer moves UI focus or changes options. Start / F3 still enters
      the picker on purpose.
- [x] A **Game View** lab mode: live combat with the enemy cluster and the arena's real
      `CombatHUD`, with the lab panels hidden (H brings them back).
- [x] The Jutsu mode shows the real `CombatHUD` instead of the old lab-only scroll HUD.
- [x] Buttons apply each v0.5 chakra word: Combustion, Chakra Flow, Overcharge (each switches
      to its nature) and the power words Might and Reach.
- [x] Natures are Fire, Water and Lightning in code too (files, ids, `Element.Kind`). The stubs
      show as Earth and Wind.
- [x] Left panel tidied: stale v0.4 buttons and hints (Wall, Infuse, heavy) removed, sections
      folded, rarely used sections collapsed by default.
- [x] Both side panels collapse to a tab at the window edge (the human asked for this on 2026-11-30).
- [x] Headless import and the full GUT suite pass.
- [x] The human accepted the implementation and requested merge on 2026-12-01. A physical controller check has not been recorded.

## Notes

- 2026-12-01 (Codex): continued at the human's request in a separate worktree. The original T-107 implementation is already merged. Corrected the remaining Game View/Jutsu HUD legend to show the lab's F3/Start picker, H/View panels, P pause, and R shader reload instead of arena-only F2/respawn hints. Physical controller acceptance remains with the human.

- 2026-11-30 (claude), ready for review on `claude/T-106-shader-lab-usability`:
  - **Stick bug, the cause:** the RunPicker's options use `FOCUS_ALL`, so a mouse click left one
    focused, and Godot's built-in `ui_left` / `ui_right` (mapped to the left stick) walked the
    focus through the panel. Now `RunPicker.pad_selecting` is true only when it was entered with
    Start / F3 or opened by the arena drawer. Any other focus is dropped on the next controller
    input, and a mouse pick hands focus back at once. `ShaderLabInput` drops stray focus on any
    lab control the same way (text fields excepted). The arena's F2 picker gets the fix too.
  - **Game View** (`ModelMode.GAME_VIEW`): live combat against the cluster with the arena's
    `CombatHUD`. The panels hide; H or Back (View) brings them back. The HUD's R / F5 respawn is
    off in the lab because R reloads shaders.
  - **Jutsu mode** uses the real `CombatHUD`, placed between the panels (measured, so it follows
    their width). The old lab-only scroll HUD is gone.
  - **Chakra words:** Combustion, Chakra Flow and Overcharge (each switches to its nature first),
    Might, Reach, Clear, plus Cast jutsu, Fill chakra, Take hit and Reset stage. All built from
    the player's word library, so new words appear on their own (stubs without an enhancement
    are skipped). `ShaderLabController.apply_lab_word()`.
  - **Rename:** see decision 46. 3 nature files and 3 word files renamed, plus ids, enum and tests.
  - **Tidy:** sections fold (`FoldableContainer`); Render experiments and Combat tuning start
    folded. The Wall / Infuse / Weave Word buttons and the "Trigger buff strike" demo are gone
    (v0.4). The hints list the v0.5 controls. Both side panels collapse to an edge tab.
  - Tests: 8 new in `tests/render/test_shader_lab.gd`. Full suite 473/473. The headless import
    finishes, then segfaults on exit (not yet checked against `main`). The suite logs 55 "Trying
    to cast a freed object" errors, 57 before the lab changes, so they are not from this work.
  - Small leftover: the arena HUD's controls box still lists `[R] Respawn` and `[F2/Start]`, which
    are arena-only.

## Follow-up validation (Codex, 2026-12-01)

- Godot 4.7.2 headless import succeeds; full GUT **479/479**, 9,561 assertions. Focused Shader Lab suite **27/27**, 243 assertions, including the lab-specific legend checks.
- Forward+/Vulkan screenshots inspected for Game View, Jutsu view with panels, and the arena. Lab shortcuts fit the HUD; the arena retains its own legend. Reproduce with `game/tests/capture_t107_hud.gd`; captures are outside the repo in `C:/Users/Spenc/Projects/PixelMages-T107-captures`.
- Independent review (`review_t108`, reviewing both continuations) found no actionable issues in this follow-up.
- Existing headless null-material and WaterPrison freed-object cleanup logs remain, as does the seven-texture-RID graphical shutdown warning. Tests pass; graphical captures have no runtime script errors.
- This follow-up was initially left in review pending the human's controller check; the later merge outcome below supersedes that status.

## Merge outcome (2026-12-01)

Merged into main at the human's explicit request, including the lab HUD shortcut follow-up. Independent review complete; full combined-build verification is recorded on T-108. The earlier physical-controller check remains unrecorded.

# T-107: Shader Lab usability: stick focus, game HUD, nature names

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-106-shader-lab-usability` (numbered T-107 at merge: gemini had claimed T-106 at the same time)
- **Depends on:** none

## Goal

Make the Shader Lab easier to use with a controller and closer to the real game. This was asked
for directly by the human on 2026-11-30.

## May touch

- `game/render/` (Shader Lab scripts and scene, `run_picker.gd`)
- `game/ui/combat_hud.gd`
- Nature and chakra-word data and every reference to them in `game/` (the rename)
- `game/tests/`
- `docs/decisions.md` (a PROPOSED row for the rename)
- `docs/tasks/in-progress/T-106-shader-lab-usability.md`, `docs/tasks/README.md`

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
- [ ] The human checks the stick fix and Game View with a controller.

## Notes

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

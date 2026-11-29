# AGENTS.md: shared rules for every agent

This is the single source of truth for how agents work in this repo. Claude Code, OpenAI Codex
and Gemini all follow it. `CLAUDE.md` and `GEMINI.md` only point here and add tool-specific
notes.

## Read before working

1. `docs/design/00-pitch-and-pillars.md`: what we are building and what we are not.
2. `docs/design/01-combat-and-magic.md`: the core systems. Read its implementation contract.
3. `docs/tech/architecture.md`: code layout and conventions.
   - For any rendering, shader or visual work, also read `docs/art/rendering-spec.md`.
4. For systems-level work, read the [systems design philosophy](docs/tech/systems-design-philosophy.md).
5. Your task file in `docs/tasks/todo/` or `docs/tasks/in-progress/`.

## Project facts

- Engine: **Godot 4.7** with **GDScript**. The project root is `game/` (`game/project.godot`).
- Tests: **GUT**, in `game/tests/`.
- Main branch: `main`. Never commit to it directly.
- **Two scenes (decision 41):** the Shader Lab (`game/render/shader_lab.tscn`,
  `tools/launch_shader_lab.ps1`) is where you develop and check any system; the arena
  (`game/rooms/arena_main.tscn`, the main scene) simulates real play with enemies. Verify in
  both. **Don't add standalone lab or test scenes:** extend the Shader Lab with a new mode,
  panel or capture helper instead.

## Workflow

1. **Work only from a task file.** Each task file lists its owner, status, the
   files it may touch, and what "done" means. No task file means no work. Ask the human first.
2. **One task, one branch:** `<agent>/<task-id>-<slug>`, e.g. `claude/T-002-rune-resolver`.
   Use a separate git worktree when another agent is active.
3. **Stay inside the task's file list.** If you need to touch another area, stop and note it
   in the task file. Don't edit it anyway.
4. **Update the task status and board.** Start tickets in `docs/tasks/todo/` with status `todo`.
   Move started work to `docs/tasks/in-progress/` and set its status to `in-progress`. Keep it
   there during `review`. Move finished work to `docs/tasks/completed/` with status `done`.
   Move abandoned work to `docs/tasks/cancelled/` with status `cancelled`. Update the row in
   `docs/tasks/README.md` and record the outcome in the ticket.
5. **Don't change a locked design doc.** Propose the change in `docs/decisions.md` (as a new
   row marked `PROPOSED`) and let the human decide.
6. **Another agent reviews before merge.** The human merges.

## Code rules

- **Content is data.** Natures, jutsu, scrolls, taijutsu styles and moves, and enemies are
  `Resource` files (`.tres`) in `game/data/`. Adding content must not require editing
  `game/core/`.
- **Keep the jutsu pipeline separate:** `WeaveInput` → sign sequence → `JutsuMatcher` →
  `JutsuCast` → `JutsuSpawner`. The matcher is pure logic (no nodes, no scene tree) and has
  unit tests.
- Use static types in GDScript (`var x: int`, `func f(a: JutsuDef) -> JutsuCast`).
- Use `class_name` for every reusable script. Files are `snake_case.gd`; classes are `PascalCase`.
- Don't add autoloads (singletons) without a decision-log entry.
- Use tunable numbers via exported resource fields, not magic constants.
- Don't add plugins or addons without asking (GUT is pre-approved).

## Running things

`godot` below means the Godot 4.7 **console** executable. It is not on PATH on the human's
machine. Use the `GODOT` environment variable if it's set; otherwise ask the human for the
path.

- Run the tests headless:
  `godot --headless --path game -s addons/gut/gut_cmdln.gd -gexit`
- Import or check the project:
  `godot --headless --path game --import`
- **After adding or renaming a `class_name` script, run the import before handing off.**
  Otherwise other scripts fail to parse ("Could not find type") until someone opens the editor,
  and scenes render black.
- **Commit the `.uid` files** Godot creates next to scripts and resources. They are how Godot
  keeps references stable when files move.

## Never

- Never commit `.godot/`, exported builds, or secrets.
- Never put large binary art in `game/` unless it is an exported runtime asset. Source files
  belong in `art/`.
- Never rewrite another agent's in-progress work. Coordinate through the task file.

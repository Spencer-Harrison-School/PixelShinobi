# T-001: Install GUT + test runner

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-001-gut-setup`
- **Depends on:** none

## Goal

Add the GUT test framework to the project, and make sure a headless test run works from the
command line.

## May touch

- `game/addons/gut/`
- `game/project.godot` (plugin enable only)
- `game/tests/`
- `game/.gutconfig.json`
- `tools/`

## Done when

- [x] GUT, a version compatible with Godot 4.7, is vendored into `game/addons/gut/`. Ask the
      human before downloading it.
- [x] `game/tests/test_smoke.gd` passes.
- [x] `tools/run_tests.sh` and `tools/run_tests.ps1` run the tests headless and return a
      nonzero exit code on failure.
- [x] The command in AGENTS.md is updated if it differs.

## Notes

- 2026-11-27: Started in isolated worktree `PixelMages-codex-T001`. Prepared smoke test,
  recursive test discovery, and PowerShell/Bash headless runners.
- 2026-11-27: Human approved the download. Vendored official GUT v9.7.1 at commit
  `aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605` (MIT), enabled its editor plugin, and
  committed script UIDs. Godot 4.7.2 import and smoke test passed. Bash and PowerShell
  runners returned 0 for the passing test and 1 for an intentional failing test; the
  temporary failure probe was removed. AGENTS.md's direct command remains valid.
- 2026-11-27: Independent Codex agent reviewed the integrated branch; no remaining
  merge blockers. Human explicitly authorized merging into main in chat.
- Integrated latest local main (T-004) and added a GUT bridge for its standalone
  flick-detector checks, so the common runner covers controller regression checks too.
- Follow-up independent review found that a lone GUT argument bound positionally to
  GodotPath. Disabled implicit positional binding; GodotPath is now named-only and
  remaining arguments pass through to GUT as documented.

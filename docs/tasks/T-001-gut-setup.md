# T-001: Install GUT + test runner

- **Owner:** codex
- **Status:** todo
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

- [ ] GUT, a version compatible with Godot 4.7, is vendored into `game/addons/gut/`. Ask the
      human before downloading it.
- [ ] `game/tests/test_smoke.gd` passes.
- [ ] `tools/run_tests.sh` and `tools/run_tests.ps1` run the tests headless and return a
      nonzero exit code on failure.
- [ ] The command in AGENTS.md is updated if it differs.

## Notes

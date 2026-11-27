# Tests

Set `GODOT` to the full path to the Godot 4.7 console executable, then run either:

```powershell
./tools/run_tests.ps1
```

```bash
./tools/run_tests.sh
```

The runners import the project first, discover `test_*.gd` recursively under
`game/tests/`, and return Godot/GUT's exit code. Extra GUT arguments can be passed
through, for example `'-gselect=test_smoke.gd'` (quote it in PowerShell).

GUT 9.7.1 is vendored from <https://github.com/bitwes/Gut/releases/tag/v9.7.1>,
commit `aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605`, which upstream lists for
Godot 4.7.x. Its MIT license is included in `game/addons/gut/LICENSE.md`.

# Pixel Mages

A fast, room-by-room roguelite brawler. You play a masked ronin shinobi who fights with
taijutsu, builds chakra by landing strikes, spends it on jutsu, and weaves hand signs into
chakra words that empower them, all shaped by a chakra nature. It's 3D rendered as pixel art.

- Design: [docs/design/](docs/design/) (v0.4)
- Decisions: [docs/decisions.md](docs/decisions.md)
- Architecture: [docs/tech/architecture.md](docs/tech/architecture.md)
- Rendering: [docs/art/rendering-spec.md](docs/art/rendering-spec.md)
- Tasks: [docs/tasks/](docs/tasks/)
- Agent rules: [AGENTS.md](AGENTS.md)

## Run

Open `game/project.godot` in Godot 4.7. There are two scenes to run:

- **Arena** (the main scene, real play with enemy waves): press F5 in the editor, or

  ```
  godot --path game
  ```

- **Shader Lab** (the dev and test scene: model, animation review, shaders, live combat,
  jutsu and chakra words):

  ```powershell
  ./tools/launch_shader_lab.ps1
  ```

Tests: see [tools/README.md](tools/README.md).

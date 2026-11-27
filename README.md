# Pixel Mages

A fast, room-by-room roguelite brawler. You play a hooded shinobi mage who fights with
taijutsu, fuels chakra by landing strikes, and weaves hand signs into jutsu shaped by their chakra nature.
It's 3D rendered as pixel art.

- Design: [docs/design/](docs/design/)
- Decisions: [docs/decisions.md](docs/decisions.md)
- Architecture: [docs/tech/architecture.md](docs/tech/architecture.md)
- Rendering: [docs/art/rendering-spec.md](docs/art/rendering-spec.md)
- Tasks: [docs/tasks/](docs/tasks/)
- Agent rules: [AGENTS.md](AGENTS.md)

## Run

Open `game/project.godot` in Godot 4.7.

To preview the player model:

```
godot --path game res://actors/player/model/shinobi_preview.tscn
```

To test controller input and sign weaving (Weave Lab):

```
godot --path game res://debug/weave_lab.tscn
```

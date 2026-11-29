# T-066: Dynamic camera framing

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-066-dynamic-camera-framing`
- **Depends on:** none

## Goal

Keep the fixed arena angle, but frame the fight. When enemies are spread out, pull out so the
player sees the whole room. When they crowd close, push in a little to stress how close the
danger is. Dreamscaper traded a little cinematic impact for always having enough information to
decide. The zoom must keep the pixel-art look: no shimmer, and whole-pixel steps if needed.

## May touch

- The arena camera rig (`game/` camera scripts from T-005 and T-027), `game/render/` (pixel snap only)
- `game/tests/`
- `docs/tasks/todo/T-066-dynamic-camera-framing.md`, `docs/tasks/README.md`

## Done when

- [ ] The camera frames the player plus nearby threats, inside min and max zoom limits, with
      damped motion (exported tunables).
- [ ] Clustered enemies push it in a little; spread or ranged enemies pull it out. Off-screen
      threats are never left out of frame when it's avoidable.
- [ ] Zooming keeps the pixel grid stable (read `docs/art/rendering-spec.md` first). Shake
      still snaps to whole pixels.
- [ ] Can be turned off. Headless import and the full GUT suite pass. The human reviews in the
      arena.

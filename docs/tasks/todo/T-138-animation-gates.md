# T-138: Four-gate animation pipeline and key-pose sheets

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-138-animation-gates`
- **Depends on:** none

## Goal

Replace one-shot clip authoring with the four gates of decision 60, and give the Shader Lab a
way to show gate 1: a sheet of a move's key poses as stills, so the human can accept or reject
poses before any timing exists.

## May touch

- `docs/tech/combat-animation-principles.md` (a new section on the gates; §9 checklist split by
  gate)
- `docs/tasks/_TEMPLATE.md` (an optional gate table for animation tickets)
- `game/render/shader_lab_*.gd` (a key-pose sheet capture helper in review mode)
- `art/characters/ronin_shinobi/` (let a clip script emit key poses only, and stepped blocking)
- `game/tests/**` for the helper
- This ticket and `docs/tasks/README.md`

## Done when

- [ ] The principles doc defines each gate: what is delivered, what is judged, and what is
      deliberately not judged yet.
      1. Key poses: anticipation, contact, follow-through (and any extra extreme) as stills.
      2. Blocking: the same poses with stepped timing, played against the dummy with hit stop.
      3. In-betweens: arcs, overlap down the body, overshoot and settle.
      4. Polish: smear, effects, sound, enemy reaction.
- [ ] Each gate ends with the human's sign-off recorded in the ticket; an agent does not start
      the next gate without it.
- [ ] Review mode can save a key-pose sheet for a clip: each key pose at game zoom and zoomed
      in, from the game camera, with a flat silhouette next to it.
- [ ] A clip script can build poses only, then stepped blocking, without the later stages.
- [ ] Tests pass. Checked in the Shader Lab.

## Notes

- §12.4 of the principles doc says §2's on-screen sizes are out of date. Re-measure them once
  T-137 lands and the render style is chosen, since both change how large the character is.

# T-012: Render Phase 4, illustrative edges, rim and specular

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-012-render-edges`
- **Depends on:** T-010

Spec: `docs/art/rendering-spec.md`, sections "Edges" and "Rim lighting and materials".

## Goal

Build an `EdgePass` post-process: linearized depth plus normal-roughness edges, classified into
convex-lit, convex-away, concave and silhouette, and colored from material tints. Add narrow rim
lighting and quantized specular to `StylizedMaterial`.

## May touch

- `game/render/`

## Done when

- [ ] Edges are 1 internal pixel thick. No edges from background pixels. Materials can opt out.
- [ ] No pure black or white defaults.
- [ ] Readability check with a full room of enemies (and the Shinobi Mage) is in the notes.

## Notes

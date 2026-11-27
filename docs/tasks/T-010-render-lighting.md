# T-010: Render Phase 2, artistic lighting

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-010-render-lighting`
- **Depends on:** T-009

Spec: `docs/art/rendering-spec.md`, sections "Lighting" (1–2) and "Rim lighting and
materials" (material parameters only).

## Goal

Build `StylizedMaterial` with a ramp-lighting shader, plus `EnvironmentLightingController`:
warm key light, hemispherical ambient, quantized direct light, smooth indirect light, and a
quantized shadow penumbra.

## May touch

- `game/render/`
- `art/palettes/`

## Done when

- [ ] Ramp textures are swappable per material, and band thresholds are exported.
- [ ] Shadows tint cool and highlights warm. Shadowed areas keep their material identity.
- [ ] Cloth (poncho, scarf) and emissive (spell, eyes) presets exist.
- [ ] Before/after screenshots under 3 light directions are in the notes.

## Notes

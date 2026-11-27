# T-011: Render Phase 3, environment lighting

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-011-render-environment`
- **Depends on:** T-010

Spec: `docs/art/rendering-spec.md`, sections "Lighting" (3–4).

## Goal

Add subtle, tinted SSAO, contact shadows, and dynamic indirect light. Evaluate SDFGI against
VoxelGI for an arena whose ground changes dynamically.

## May touch

- `game/render/`

## Done when

- [ ] Each feature can be toggled from `VisualStyleProfile`.
- [ ] Objects look grounded; there's no floating look.
- [ ] A GPU-time note for each feature, measured with 200 placeholder enemies.

## Notes

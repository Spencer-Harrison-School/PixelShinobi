# T-111: Enhancement nature models, purple smoke transformations and nature-coloured hits

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-111-enhancement-nature-models`
- **Depends on:** T-053, T-058, T-064, T-078, T-085, T-088, T-089, T-090 (all completed)

## Goal

Casting an enhancement transforms the normal Ronin Shinobi into the corresponding chakra
nature's appearance inside a full-body burst of our existing purple smoke. When the
enhancement runs out, another puff conceals the return to the normal model. Colour the
existing hit shaders to match the attacking shinobi's chakra nature.

## Behaviour and visual direction

- **Inactive:** use the normal/baseline shinobi appearance, regardless of the selected nature.
- **Activation:** on a successful enhancement cast, burst into the existing purple smoke,
  switch to the selected nature's model/appearance while fully concealed, then reveal it as
  the smoke dissolves. Fire uses the Fire appearance, Water the Water appearance, and
  Lightning the Lightning appearance. Start from the authored Ronin nature variants and
  baseline in `art/characters/ronin_shinobi/`; preserve their material detail and markings.
  Reuse the shared rig and runtime material variants where sufficient; separate GLBs are
  only needed if the authored appearance requires different geometry.
- **Expiry:** repeat the full-body purple puff, switch back under cover, and reveal the normal
  model. Drive this from the actual enhancement state, not a separate visual duration.
- **Coverage:** smoke must completely cover the visible character silhouette, including hood,
  scarf, limbs and carried gear at the swap frame. The existing low ground-level dash puff
  alone is insufficient. Tune a dedicated transformation burst using the existing smoke
  shader/texture treatment; smoke stays purple for every nature.
- **Continuity:** retain position, facing, current animation and playback progress, cloth and
  tool attachments. Controls and combat continue during the effect; the transformation adds
  no gameplay lock, invulnerability or changes to enhancement duration.
- **Refresh:** recasting an already active enhancement refreshes its timer without reverting
  to baseline or stacking transformation effects. Default: no extra transformation puff when
  the visible nature has not changed.
- **Cleanup:** death, respawn, nature changes and scene teardown must cancel pending visual
  swaps and clean up smoke. The next valid state must show the correct appearance; no stale
  delayed callback may restore an old nature. A nature change clears enhancement as defined
  by the current word-state rules.
- **Hit shaders:** audit `ImpactFeedback`, `impact_burst` and `impact_style`, plus the current
  taijutsu air-force/contact effects, for hard-coded colours or tint overrides. Existing
  player hit effects should read as Fire orange-red, Water blue or Lightning violet, using
  the attacking nature's data (`Nature.effect_color`). Preserve each effect's shape, timing,
  reaction-class strength and readable light/dark contrast. Hit colour follows the selected
  nature even when enhancement is inactive; transformation smoke remains purple.
- Keep appearance and VFX tuning in Resources/data. Reuse existing render paths and avoid
  shared-material mutation that recolours other actors or previously spawned effects.

## Additional requirements (2026-12-01)

- Adapt the supplied liquid-fill canvas shader to the chakra bar: layered liquid, glass/rim highlights, nature colours and gradual visual refill driven by actual chakra. Spending remains immediate and weaving pause accurate.
- Replace the static cone/fan with an outward-moving stylized cone explosion/gust on the existing gameplay reach and contact clock. Only the chakra shader was initially attached; explosion reference requested.
- User explicitly authorizes merging into main after independent agent review.

## May touch

- `art/characters/ronin_shinobi/` (baseline/nature appearance data, export tooling and review captures)
- `game/actors/player/model/` (generated runtime exports and their import metadata only)
- `game/actors/player/player_controller.gd`, `player_animator.gd`, `player.tscn`
- `game/core/combat/chakra_word_state.gd`, `enhancement_rules.gd` (state notification hooks only)
- `game/core/data/nature.gd`, `game/data/natures/` (appearance references/palettes and effect colours)
- `game/ui/combat_hud.gd`, `game/ui/chakra_*.gdshader`, `game/ui/chakra_*.gd`, `game/ui/chakra_*.tres` (liquid presentation only)
- `game/render/shaders/taijutsu_air_force.gdshader`, `game/render/shaders/chakra_gust.gdshaderinc` (shared noise/banding helpers from supplied references)
- `game/render/shinobi_nature_renderer.gd`
- `game/render/vfx/` (transformation controller/profile and reuse of existing purple smoke)
- `game/render/impact_feedback.gd`, `impact_burst.gdshader`, `impact_style.gdshader`
- `game/render/` (existing taijutsu air-force shader/material files only)
- `game/render/shader_lab*.gd`, `game/render/shader_lab.tscn` (transformation preview/capture controls)
- `game/tests/render/`, `game/tests/actors/`, `game/tests/core/test_enhancement_system.gd`
- Generated `.uid` companions for files above
- This ticket (including status-folder moves), `docs/tasks/README.md`

## Done when

- [ ] Normal appearance is shown before enhancement; Fire, Water and Lightning each reveal
      their corresponding authored appearance after a successful enhancement cast.
- [ ] Both activation and expiry use the existing purple smoke treatment with complete
      character coverage at the swap frame, verified with frame-by-frame captures at gameplay
      zoom and close-up. No visible model or palette pop occurs outside the smoke.
- [ ] Expiry restores baseline reliably, including while moving, attacking, weaving and
      dashing; refresh and rapid state changes leave the appearance consistent with gameplay.
- [ ] Animation progress, facing, cloth and equipped tools remain continuous through swaps;
      movement, damage, hit timing and enhancement mechanics are preserved.
- [ ] Existing player hit shaders and contact/air-force effects consistently use the attacking
      nature's colour across both martial styles and tool hits; jutsu/payoff feedback keeps
      the correct nature colour. No other actor's materials are unintentionally recoloured.
- [ ] Transformation size, density, lifetime and swap timing are tunable in a Resource, and
      transient nodes/materials are cleaned up after repeated casts and scene resets.
- [ ] Focused regression tests cover activation, expiry, refresh, reset/nature-change cleanup
      and source-nature tint propagation. Headless import and the GUT suite pass; run import
      after adding any `class_name` scripts and include generated `.uid` files.
- [ ] Verified in the existing Shader Lab and arena for all three natures, both martial
      styles and equipped tools, including a crowded fight at the internal pixel resolution.
      Record captures showing smoke coverage and hit colours; check readability and GPU cost.
- [ ] Another agent reviews the implementation before the human merges and signs off visually.

## Notes

- 2026-12-01 (codex): ticket created at the human's request; implementation has not started.
  This request specifies baseline outside enhancement and nature appearance only while active,
  refining the earlier always-nature-coloured shinobi behaviour. Locked design docs are unchanged.
- This is shared visual scaffolding for existing enhancements, not a new ability or a change
  to their combat rules. Earth/Wind remain outside the current enhancement scope.

- 2026-12-01: received both additional references: sphere SDF-noise dissolve/refraction and noise-scrolling banded flame body. Adapt these to the moving cone, using nature palettes and the existing pixel grid.

## Closeout (2026-12-02)

- Merged to `main` on 2026-12-01 (`034d437`). The human has signed off visually and closed the ticket.
- The done-criteria checkboxes above were never ticked on the branch. The human's sign-off is the record of acceptance. The earlier note "implementation has not started" is out of date.

# T-071: Hand-sign weaving animations (prayer clap + 4 directional seals) and upper-body weave layer

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-071-weave-sign-animations`
- **Depends on:** T-056, T-068, T-070

## Goal

Author Ronin-native hand-sign weaving animations: holding RT snaps the hands flat together in front of the chest in a prayer clap (`weave`), and each directional sign flick (`UP`, `RIGHT`, `DOWN`, `LEFT`) pulls the hands apart and snaps them back together into a distinct, game-zoom-readable hand-sign pose (`weave_up`, `weave_right`, `weave_down`, `weave_left`). Layer weaving onto the upper body so the player's legs keep idling or running while weaving, and remove `bullet.tres` from the player's default `carried_jutsu` loadout ahead of T-072.

## May touch

- `art/characters/ronin_shinobi/weave_signs.py` (new)
- `art/characters/ronin_shinobi/capture_weave.gd` (new, review capture helper)
- `art/characters/ronin_shinobi/export_game_glb.py`
- `art/characters/ronin_shinobi/review/weave/` (review renders)
- `game/actors/player/model/shinobi_mage.glb` (re-export)
- `game/core/data/animation_catalog.gd`
- `game/actors/player/player_animator.gd`
- `game/actors/player/player_controller.gd`
- `game/tests/actors/test_player_combat.gd`
- `game/tests/actors/test_infusion_cast.gd`
- `game/tests/render/test_shader_lab.gd`
- `game/tests/core/test_adaptive_music.gd`
- `docs/decisions.md`
- `docs/tasks/todo/T-071-weave-sign-animations.md`
- `docs/tasks/todo/T-072-chakra-words-and-static-jutsu.md`
- `docs/tasks/README.md`

## Done when

- [x] `art/characters/ronin_shinobi/weave_signs.py` authors Ronin-native clips with exact arm IK/geometry and 5-finger mudras:
      - `weave`: rapid entry clap bringing both palms flat together in front of the chest (gasshō prayer pose) followed by a subtle held breathing pulse;
      - `weave_up`, `weave_right`, `weave_down`, `weave_left`: pull hands apart and rapidly clap/snap back together into 4 distinct, silhouette-readable shinobi seals (each with distinct arm/elbow/wrist geometry and 5-finger articulation) that settle into a crisp hold;
      - `twin_weave`: refreshed on the Ronin rig to match the prayer/seal quality.
- [x] `export_game_glb.py` bakes all new weave clips onto `shinobi_mage.glb`, and `AnimationCatalog.BASE_CLIPS` includes `weave_up`, `weave_right`, `weave_down`, `weave_left` so they appear in Shader Lab and pass the catalog parity test.
- [x] `PlayerAnimator` layers weaving onto the upper body (spine, chest, neck, head, clavicles, arms, hands, fingers) while legs (`Root`, `Hips`, `Thigh`, `Shin`, `Foot`, `Toe`) continue idling or running when moving during `State.WEAVE`; `State.TWIN_WEAVE` remains rooted.
- [x] `PlayerController` triggers `weave` prayer clap on weave entry and triggers the corresponding `weave_up` / `weave_right` / `weave_down` / `weave_left` pull-apart-and-snap animation on each `sign_added`.
- [x] `bullet.tres` is removed from `PlayerController.carried_jutsu` (leaving `wall.tres` and `infusion.tres` until T-072 migrates active jutsu to static buttons and weaving to chakra words).
- [x] Visual renders (`capture_weave.gd` close-up + 640×360 game-zoom strips) verify clean hand alignment, no torso clipping, and readable silhouettes for the prayer clap and all 4 seals.
- [x] `godot --headless --path game --import` and the full GUT test suite pass, including new unit tests covering the 4 sign animations, upper-body layering while running, and Bullet removal from default loadout.

## Notes

- 2026-11-29 (gemini): Ticket created per human approval. Decision #39 (`PROPOSED`) logged in `docs/decisions.md` and follow-up ticket `T-072` opened for the static-button jutsu and chakra-word buff system.
- 2026-11-29 (gemini): Implemented and verified in `review`:
  - **Ronin-native weaving clips (`art/characters/ronin_shinobi/weave_signs.py`)**: solved directly on the 157-bone Ronin rig via 2-bone analytical arm IK, exact `(finger_dir, palm_dir)` hand frames, 65% `ForearmTwist` pronation/supination sharing, and per-joint 5-finger mudras:
    - `weave` (0.75 s): rapid inward clap from wide open arms into a flat-palm chest prayer pose (Gasshō) with crisp impact settle and poised hold.
    - `weave_up` (0.38 s): pull wide apart → snap high into Sky Spire (vertical index+middle sword fingers above the mask/brow line).
    - `weave_right` (0.38 s): pull wide apart → snap right into Right Kuji Blade (right elbow flared high-right, left knife-hand cutting across chest, torso turned right with eyes locked forward).
    - `weave_down` (0.38 s): pull wide/high → slam down into Earth Press (wide flared elbows, clenched interlocked fingers pointing down at waist).
    - `weave_left` (0.38 s): pull wide apart → snap left into Left Cross Seal (left elbow flared high-left, right knife-hand slicing beneath, torso turned left with eyes locked forward).
    - `twin_weave` (1.20 s loop): grounded wide stance with symmetrical pulsing kuji seals.
  - **Visual iteration (`art/characters/ronin_shinobi/review/weave/`)**: captured `weave_poses_closeup.png`, `weave_poses_gamezoom.png`, `weave_entry_strip.png`, and `weave_{up,right,down,left}_strip.png`. Widened pull-apart & chest clearance so silhouettes break outside the kimono sleeves at 640×360 game zoom, fixed thigh abduction roll for shoulder-width standing legs, and corrected left/right torso yaw sign so `weave_right` and `weave_left` turn cleanly with their seals.
  - **Upper-body layering & loadout (`player_animator.gd`, `player_controller.gd`, `animation_catalog.gd`)**: added `weave_up/right/down/left` to `AnimationCatalog.BASE_CLIPS`, layered single-weave clips onto `Spine` and descendants while lower-body `idle`/`run` continues at true ground speed, triggered directional sign animations on every `sign_added`, and removed `bullet.tres` from `PlayerController.carried_jutsu`.
  - **Verification**: `godot --headless --path game --import` clean; full GUT suite **204/204 passed** (9,504 asserts). Ready for human playtest in Shader Lab / Arena and independent review before merge.
- 2026-11-29 (gemini), human feedback pass: dialed back arm travel so directional inputs no longer throw the arms/torso out to the sides. Each sign now gives a tight pull-apart with a subtle directional nudge (~5.5 cm) and snaps cleanly back to **chest center** into 4 distinct hand/finger seals (Ram/Tiger upright sword fingers, Right half-ram horizontal brace, Boar/Serpent downward clenched clasp, Left cross-brace sword fingers) with a calm, centered torso. Re-baked `shinobi_mage.glb`, refreshed review strips in `art/characters/ronin_shinobi/review/weave/`, updated `test_player_combat.gd` to assert centered chest rejoining + distinct pairwise finger/hand seals, and re-verified **204/204** GUT tests (9,518 asserts).
- 2026-11-29: Human approved and requested merge into `main`. Moved to `completed/`.

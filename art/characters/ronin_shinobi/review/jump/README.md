# Player jump (T-130)

Controls are C or left-stick click (L3). A/Space remains dash. Jump starts from normal movement while physically grounded. Horizontal movement and steering continue at 85% speed during the jump. Jump reserves attacks, tools, casting, weaving and dash until its landing recovery finishes. A second airborne jump request is ignored. A fresh press after landing can jump again.

The PlayerJumpProfile resource in game/data/player/jump.tres controls 0.08s takeoff, 0.68s air time, 0.14s landing recovery and 1.05m requested apex. A collision margin slightly reduces the achieved apex. The logical height lifts Visual while the player collision capsule remains in the ground movement system. The contact shadow remains at the player's ground footprint. The follow camera tracks the ground body.

Slime low swipes query get_jump_height(). A height at or above their 0.65m clearance threshold avoids that swipe. This height applies during flight. Takeoff and landing remain vulnerable. Existing attacks without this low-height contract retain their normal hit behavior. Damage interrupts the jump pose and plays the hit animation while flight continues, then resumes the air/landing pose when hit stun finishes. Death clears jump state and elevation.

Ceiling clearance casts the player's capsule upward from the ground body, handling initial overlap before the shape cast. Low ceilings cap visual elevation and can prevent the slime-clearance threshold from being reached. This is a dodge jump with a stable horizontal collision footprint. It does not provide platform climbing or obstacle vaulting.

## Source and reproduction

jump.py hand-authors three clips using the Ronin's existing two-bone leg solver. Takeoff and landing keep both foot balls grounded while the hips compress. Air time tucks the legs, then extends them for touchdown. Runtime supplies the flight elevation. Upper-body poses and cloth overlap share the existing authoring helpers.

Build with Blender 5.3 using `blender --background --factory-startup --python art/characters/ronin_shinobi/export_game_glb.py -- --skip-mocap-references`, then run Godot import. The skip option preserves unrelated mocap reference data. Run `py art/characters/ronin_shinobi/verify_jump_model.py` from the repo root to compare against T-129 commit c1e0901. The comparison confirms identical mesh attributes, oriented triangle connectivity, rig nodes, material definitions, skin binds and all 38 existing clips, with exactly three added clips. Blender reordered a few triangle lists while preserving connectivity and winding.

Launch the normal arena from this branch for play. In the Shader Lab, jump_takeoff, jump_air and jump_land appear in the normal animation list. Run `godot --path game --windowed --resolution 1440x810 --script ../art/characters/ronin_shinobi/capture_jump.gd` for the scene verification and captures in this folder.

## Verification

jump_verified.log passes injected physical C and L3 button events, repeat prevention, steering, grounded collision/shadow, airborne damage, landing, actual on-time/early/late slime swipes, normal and within-margin ceilings, off-floor rejection and death. Swipe checks require the actual windup, active and recovery states before accepting the health outcome. Controller hardware was not exercised.

jump_tests_final.log records 596/598 existing GUT tests passing. The two failures are the preserved humanoid arena assumptions in test_enemy_telegraphs.gd and test_shared_movement.gd. The human previously requested leaving those tests unchanged. Import and model preservation checks passed. The existing ghost-trail stencil warning remains during Forward+ scene captures. The exporter reports its existing four-influence skin-weight limit, and the preservation comparison confirms the exported binds and weights match the previous model.

Independent review checked grounded entry, ceiling overlap, state transitions, animation sampling, bindings and verification assertions. Human animation review and merge are pending.

# T-116: TripoSG reference-image player model trial

- **Owner:** codex
- **Status:** review
- **Branch:** `codex/T-116-triposg-player-trial`
- **Depends on:** none

## Goal

Install TripoSG in an isolated local environment, generate a Ronin Shinobi mesh from the supplied pose sheet A-pose, and compare with the current player without replacing it. Follow-up: rig the generated mesh onto the existing skeleton and provide a reversible live gameplay comparison using the same animation and gameplay systems.

## May touch

- `docs/tasks/todo/T-116-triposg-player-trial.md`
- `docs/tasks/in-progress/T-116-triposg-player-trial.md`
- `docs/tasks/completed/T-116-triposg-player-trial.md`
- `docs/tasks/README.md`
- `art/characters/triposg_trial/**`
- `game/actors/player/model/triposg_trial/**`
- `game/render/shader_lab_controller.gd` (only comparison mode if needed)
- External isolated installation: `C:/Users/Spenc/Tools/TripoSG/**`

## Done when

- [x] Repository and model downloaded; reproducible isolated setup documented.
- [x] A-pose reference isolated; inference run attempted with settings and logs saved.
- [x] Source and simplified meshes saved, or exact blocking evidence documented.
- [x] Output inspected and compared with existing player; rigging/material limitations stated.
- [x] Successful candidate verified through existing Shader Lab and arena where feasible.
- [x] Another agent reviews before merge; human merges.

- [x] Transfer and validate skin weights on the existing skeleton; preserve bone names and clips.
- [x] Provide a live arena/lab model toggle with existing animations, tools and cloth modifiers.
- [x] Inspect representative locomotion, attack, dash and weave deformations in both scenes.
- [x] Review the rigging follow-up with another agent.

## Notes

Human approved ticket creation and installation/generation on 2026-12-02.
RTX 4060, 8 GB VRAM. Separate worktree protects existing uncommitted work.


## Outcome (2026-12-02)

- Cloned upstream commit fc5c40990181e2a756c4e0b1c2f4d6b5202faf8c and downloaded pinned model revision 2c1c516d22d58db486a058d98d31bb6177344e06 outside the repo; isolated Python 3.10/CUDA PyTorch environment.
- Actual 50-step image-conditioned inference succeeded on the RTX 4060. Original sheet and AI-extracted A-pose are preserved, with the exact prompt and conditioned input.
- Windows lacks a diso binary. A CPU marching-cubes shim replaces extraction only. Agent review caught an invalid-fill inner-shell bug; fixed with a full eroded validity mask and independently checked on a synthetic sparse sphere. Re-extracted the saved latent after the fix.
- Source mesh: 1,210,080 triangles. Simplified variants: 59,998 and 19,997 triangles. Normalized comparison matches current player height. All GLBs explicitly include normals.
- Generated and visually checked a four-angle clay comparison plus real Shader Lab and arena captures. Godot import passed with no script errors; no new scene or gameplay replacement was added.
- Arena capture has material-null diagnostics during teardown after writing the image, plus seven texture RID warnings. A baseline arena run also has seven texture RID shutdown warnings but not the material diagnostics. Kept logs and documented this limitation; captured frames render the normal-lit mesh correctly.
- Review by agent review_t116 verified corrected extraction, GLB normals, dimensions and topology limitations. Its stale-arena-image concern was resolved by re-capturing after normal export. Decode-only metadata is labeled correctly.
- The 60k candidate has 108 disconnected components and open boundaries. It is untextured and unrigged, with no animation, separate cloth or sockets. Requires cleanup, materials and rig/skin transfer before gameplay use.
- Setup and reproduction commands: art/characters/triposg_trial/README.md. Human merge remains pending; ticket stays in review.

## Rigging follow-up (2026-12-02)

Human requested a true gameplay comparison. Reopened the existing trial ticket and branch. Work remains inside its permitted art folder and runtime model folder; an art-side launcher will swap only the skinned mesh on the existing runtime skeleton, preserving gameplay, clips, cloth modifier and attachments. No default player replacement.

## Rigging outcome (2026-12-02)

- Added `rig_model.py`: constrained barycentric weight transfer onto the existing skeleton; source node, skin and animation definitions and original binary prefix retained verbatim. Actual source has 157 joints and 38 authored clips.
- Candidate has 31,069 vertices and 59,726 triangles. Four finite, nonnegative normalized influences per vertex; maximum normalization error below 1.2e-7. Original player GLB hash remains unchanged and matches the main worktree.
- Fitted arms to source rest pose, separated fused robe/body regions, smoothed weights, retained chain motion with a hip anchor, removed tiny pre-existing debris. Pose review exposed detached boot edges; expanded anatomical foot classification and verified correction visually.
- Added a reversible gameplay launcher in the permitted art folder, with F8 mesh+skin toggle on the existing MeshInstance3D. Same skeleton, live animation phase, controller, hitboxes, chakra, cloth modifiers, tool mounts and dash ghost cache are retained. Lab static preview and live player both swap. No gameplay scripts or scenes changed.
- Nature materials are rebound correctly. Refreshed Shader Lab material caches for BOTH preview and combat roots to fix surface-count mismatch on model/mode changes. Approximate palette includes the shoulder armor material response; no generated eye or marking surfaces.
- Godot import passed. Actual arena and Shader Lab QA drove idle/run/kick/dash/sword/weave and captured paused model pairs; assertions confirm every live bone pose and clip remain unchanged on toggles. Both final logs completed without runtime/script errors. Arena only retains baseline seven texture RID shutdown warnings.
- Agent review_t116 independently verified raw GLB preservation, weights, boot fix, armor region, material cache fix and final logs; no remaining blocker for reversible gameplay evaluation.
- Saved runtime GLB/import settings, editable Blender source, rig report, six-pose clay review, matched gameplay detail captures and reproduction commands. Remaining art polish: garment openings/clipping at deep bends, approximate fingers/grips, no distinct eye/marking geometry and no authored textures.
- Status: review; human merge pending on codex/T-116-triposg-player-trial.

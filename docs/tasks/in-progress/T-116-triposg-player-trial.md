# T-116: TripoSG reference-image player model trial

- **Owner:** codex
- **Status:** review
- **Branch:** `codex/T-116-triposg-player-trial`
- **Depends on:** none

## Goal

Install TripoSG in an isolated local environment, generate a Ronin Shinobi mesh from the supplied pose sheet A-pose, and compare with the current player without replacing it.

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

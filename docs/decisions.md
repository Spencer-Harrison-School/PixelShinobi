# Decision Log

Each entry is append-only. To change a locked design, add a new entry; don't edit old ones.

| # | Date | Decision | Why |
|---|---|---|---|
| 1 | 2026-11-27 | Survivors-like twin-stick roguelite | Small scope; weaving gives skill expression |
| 2 | 2026-11-27 | Basic attacks auto-cast | Reduces player pressure; weaving is the skill layer |
| 3 | 2026-11-27 | One nature per run | Scope; depth moves into rune grammar |
| 4 | 2026-11-27 | Runes are cardinal stick flicks | Reliable input, learnable |
| 5 | 2026-11-27 | Grammar = Form / Amplify / Graft | Systemic spell space from 4 forms and 3 rules |
| 6 | 2026-11-27 | Twin weave: rooted, slow-mo, interruptible | Risk/reward ultimate |
| 7 | 2026-11-27 | Spells aim along movement heading with assist | Right stick is busy weaving |
| 8 | 2026-11-27 | LT alone reserved | Possible dash later |
| 9 | 2026-11-27 | Fixed camera | Cuts camera work; stabilizes the pixel-art render |
| 10 | 2026-11-27 | Aesthetics deferred until grey-box is fun | Mechanics-first |
| 11 | 2026-11-27 | Godot 4.7, GDScript, Forward+ renderer | Text-based assets suit AI agents; Forward+ has the advanced lighting features |
| 12 | 2026-11-27 | Rendering follows `docs/art/rendering-spec.md` | Sophisticated lighting, simplified presentation |
| 13 | 2026-11-27 | Orthographic camera, 640×360 internal resolution, pixel snapping, no rotation in v1 | Stability and readability; matches decision 9 |
| 14 | 2026-11-27 | Dynamic GI over baked lightmaps | The arena's ground changes with spells |
| 15 | 2026-11-27 | **Supersedes 1.** A room-by-room, dash-heavy roguelite brawler (Wizard of Legend style) | The human's refocus: combat-forward shinobi mage |
| 16 | 2026-11-27 | **Supersedes 2.** Basic combat is a taijutsu combo (3-hit string, nature finisher); no auto-cast | Melee fighting is the identity; it feeds chakra |
| 17 | 2026-11-27 | Chakra (mana) comes only from fallen enemies (wisps); taijutsu kills give +1; no passive regen | The human's direction; rewards aggression and ties the two layers together |
| 18 | 2026-11-27 | **Supersedes 7.** The right stick aims; while weaving, aim locks to its last direction | Twin-stick aiming suits a brawler; weaving still owns the stick while the trigger is held |
| 19 | 2026-11-27 | **Supersedes 8.** Dash is on a face button (A / Space) with brief invulnerability; LT alone is unused | Dash is core to the genre, not an optional extra |
| 20 | 2026-11-27 | The player character is the Shinobi Mage (Codex's Dusk Courier, cleaned up). No oversized hat; the hat-as-HUD idea is dropped, and the chakra gauge shows on the poncho trim | The human picked this model |
| 21 | 2026-11-27 | Design docs say "signs" for runes; code keeps the `Rune*` names | Theme change only; avoids churn in planned code |
| 22 | 2026-11-27 | Color variants are material swaps on one model (`art/characters/shinobi/palettes.json`), not separate files | One mesh to rig and animate |

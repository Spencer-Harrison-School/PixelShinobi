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
| 23 | 2026-11-27 | **Supersedes 5 and 21.** Jutsu are fixed hand-sign recipes learned from scrolls; there is no Form/Amplify/Graft grammar. Code uses `Jutsu*` names; `Rune*` is retired | Readable, bespoke effects; scrolls become the roguelite reward; the Naruto fantasy |
| 24 | 2026-11-27 | **Supersedes 17.** Chakra is a bar that recharges on its own (slowly) plus **chakra flow** from taijutsu hits (finishers give more, diminishing on the same target); no recharge while weaving | The human's direction; strike to fuel, weave to spend |
| 25 | 2026-11-27 | **Refines 16.** Taijutsu has light and heavy buttons on a shared combo tree; there are 3 styles (Stone Fist, Wind Step, Flowing Palm), one per run, chosen at the start | Depth without input complexity; style identity |
| 26 | 2026-11-27 | Flowing Palm heals only on rhythm (a full string landed on rhythm), capped per room; getting hit breaks the rhythm | Skill-based sustain, not a safety net |
| 27 | 2026-11-27 | Jutsu are agnostic to nature: a jutsu defines a shape, and the nature applies the same verbs to every shape | Content multiplies systemically; true to the lore |
| 28 | 2026-11-27 | **Supersedes 22.** The chakra nature colors the whole mage (all material slots) and its jutsu; there are no separate cosmetic palettes in v1 | The human's direction; nature reads at a glance |
| 29 | 2026-11-27 | Chakra is the only limit on jutsu: no cooldowns, no repeat-cast penalty | Let players play how they want; refine after playtests |
| 30 | 2026-11-27 | Up to 4 carried jutsu; recipes are fixed and unique across the library (rank-ups never shorten them); a wrong sequence fizzles for a small cost; dash cancels a weave for free | No collisions; fair under pressure |
| 31 | 2026-11-27 | **Supersedes 6.** Twin weave casts forbidden jutsu (rare scrolls). It's still rooted, slow-mo and interruptible | A clear home for the ultimate-tier fantasy |
| 32 | 2026-11-27 | Scrolls are generic (any run): jutsu scrolls (active), seal scrolls (passive, must change how you play), rank-ups, techniques | A shared reward pool; builds come from combinations |
| 33 | 2026-11-27 | v1 content: 3 natures, 3 styles, 3 jutsu shapes (Bullet, Wall, Flash), 1 forbidden jutsu. Milestone 1 uses Wind Step, Ember + Tide, and Bullet + Wall | Start small |
| 34 | 2026-11-27 | **PROPOSED — T-028; revises 4, 18, 19 and 30.** Learn reusable hand signs through distinct gesture patterns; ordered sign recipes prepare one known ninjutsu for a later explicit aimed cast. Primary combat uses shoulders/triggers and both sticks. Weave release does not cast; completed signs/preparation survive ordinary combat and dash. Final light/heavy mapping, gesture/recipe content, failure rules and twin-weave compatibility are settled in T-028 before implementation. | Human requested tickets for this direction after controller playtesting; separate learning/execution from deployment while keeping both thumbs on the sticks. Locked design docs remain unchanged pending reconciliation. |

| 35 | 2026-11-28 | **PROPOSED; human approved in conversation, implementation T-032–T-035. Supersedes fixed branches/rewards in 16, 25, 26 and finisher-only nature application in 28.** Freely alternate immediate light/heavy attacks; deterministic stance/distance selection. Wing Chun-inspired and Wind Step kick styles have physical tradeoffs, comparable damage/chakra throughput, no finisher/rhythm/charge bonuses. Cosmetic deflections preserve outcomes. Explicit woven infusion costs 20 chakra for eight seconds, refreshes without stacking, applies scaled nature verbs on contact. | Human approved the complete fluid martial arts plan and requested implementation. Locked documents remain unchanged pending reconciliation. |

| 36 | 2026-11-28 | **PROPOSED — clarification of 35.** Decision 28’s whole-mage nature palette remains unchanged. Decision 35 replaces the finisher-only taijutsu effects rule in locked combat section 4. Fixed sign recipes now prepare an explicit cast in the pilot (RB/E; Back/Backspace clear), while T-028 retains ownership of learned gestures and final controller ergonomics. | Clarifies the implemented compatibility bridge and corrects the palette reference in 35; no locked document edits. |

| 37 | 2026-11-28 | **PROPOSED; human approved in conversation, implemented in T-038. Renames the "Flowing Palm" style in 25, 26 and locked combat/progression docs to Gentle Palm.** Gentle Palm is a Baguazhang-inspired style: circular stepping, waist-led palm changes and a seamless three-palm chain (Opening Palm, Piercing Palm, Double Pushing Palm). Under 35 it has no rhythm/heal bonus for now. Wind Step's light chain and heavy are the hand-authored sakuga kicks, not generated clips; generated motion is limited to locomotion or in-betweening. | The human named the style and chose authored animation fidelity over generated attack clips. Locked documents remain unchanged pending reconciliation. |
| 38 | 2026-11-28 | **PROPOSED; human approved in conversation (T-055). Revises scope cuts in `00-pitch-and-pillars.md` ("Skill trees", Pillar 2), `02-progression.md` (run setup, room rewards, meta-progression), and refines 23, 30, 31 and 32.** Each taijutsu style ("stance": Wind Step, Gentle Palm, Stone Fist) has two permanent progression trees: (1) a **5-tier stance passive tree** (1 passive per tier, leading to a tier-5 **Mastery** passive, each granting a stance benefit) and (2) a **stance jutsu tree** unlocking jutsu specific to that stance. Slain enemies drop a stance-specific resource (souls-like orbs colored to the active stance) used to unlock nodes in both trees; unbanked orbs carry souls-like risk during a run (can be lost/recovered before banking), while unlocked nodes persist permanently across runs. At run start, players choose up to **4 jutsu** (any mix of normal and hidden/forbidden twin-weave jutsu, 4 max) from all jutsu unlocked across stances, enabling cross-stance mixtures. With the loadout set at run start, in-run room rewards shift to seal scrolls, rank-ups, techniques and chakra. *Footnote (deferred):* future room exists for chakra nature to influence these trees, kept out of scope for now. | Gives players a concrete reason to fight enemies, level different stances to unlock jutsu, and experiment with cross-stance mixtures. Locked design docs remain unchanged pending v0.4 reconciliation. |

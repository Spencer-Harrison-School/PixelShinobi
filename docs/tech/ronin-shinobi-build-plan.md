# Ronin Shinobi: build plan

Status: **done** (phases 0–6, T-048 to T-054, plus T-056 wiring, T-059 run, T-069 cloth chains
and T-071 weave signs). The Ronin is the game model. Kept as the reference for how the model was
built and for future parts.

The Ronin Shinobi ("Exiled Blade / Drifter") replaces the Shinobi Mage as the player
character. This plan builds the design in parts. It starts with the real cloth layers, then the
armour, then the other cloth pieces, then threading and small details, then surfaces and the
chakra-nature variants. Every part gets its detail in passes, so nothing in the concept art is
lost between the sheet and the game.

**References** (kept in `art/characters/ronin_shinobi/reference/`):

- `sheet_master.webp` is the **master**. It has the full-body render, front, side and back
  views, the layer breakdown, the modeling notes, the detail close-ups, the hands, the feet and
  the palette.
- `sheet_natures.webp` has the five chakra-nature variants and a second layer breakdown (outer
  to inner).

Where the two sheets disagree, the master wins unless the human decides otherwise (see "Design
decisions").

**Builds on:**

- T-045 ([model-body-gap.md](model-body-gap.md)): what the body must be able to do.
- T-046 (`art/characters/base_body/`): the skeleton.
- T-031: spring bones for cloth.
- T-030 and T-037: real cloth simulation for close-ups.
- T-040: review mode.
- T-041: mocap.

## 1. How detail is added: six passes per part

Each part moves through the same passes. A pass is finished only when its checks in section 2
pass.

| Pass | What it adds | Example (outer robe) |
|---|---|---|
| **D0 Blockout** | Silhouette and volume only. Low poly, flat colour. | A long open coat shape with the right length, flare and front split |
| **D1 Form** | Real shape and thickness, clean topology with rings at every joint, layer clearance, skinned to the skeleton | A draped robe from sewing panels, with thickness at the hem and rings at the hips and knees |
| **D2 Construction** | How it's made: seams, hems, overlaps, layer edges, panel splits, big tears that change the silhouette | Panel seams, the turned hem, staggered skirt panels, the large tatter cuts |
| **D3 Detail geometry** | Small things that need real geometry at close range | Torn strips at the hem, folded edges, the edges of the gold band |
| **D4 Surface** | Materials and textures: weave, leather grain, metal wear, stitching, patterns, dirt and fray masks | Matte woven cloth, the gold wave motif, edge wear |
| **D5 Motion** | How it moves: spring-bone chains, colliders, cloth-sim setup, wind response | Skirt panels on short chains that swing in kicks and turns |

**Order:** first, run D0 for the **whole outfit at once** (Phase 0.6). Silhouette and layering
mistakes are cheap to fix there and expensive later. After that, take each part through D1 to D3
in the phase order below. D4 runs as its own phase across all parts, so the materials are
consistent. Moving parts get D5 as soon as they reach D1, so motion problems surface early.
Phase 6 then tunes everything together.

## 2. Quality checks for every pass

1. **Scripted and reproducible.** Everything is built by Blender Python in
   `art/characters/ronin_shinobi/`, as the Shinobi is today. Nothing is hand-edited in a GLB or
   blend file. Every number lives in the script, so "make the hood deeper" is one change.
2. **Reference match.** `compare.py` renders the part from the same angle and framing as its
   reference crop and writes a side-by-side image to `review/<part>_<pass>.png`. From D0 on, the
   front, side and back silhouettes are also scored against masks traced from the master sheet's
   turnaround (overlap of at least 0.85 at D0 and 0.92 from D1).
3. **Fit.** No layer passes through the layer beneath it at rest. The `body_gap.py` approach is
   extended to garments: every layer is checked against the layers under it across all 59 mocap
   takes. Target for the typical take: under 1 cm.
4. **Motion.** The part is viewed in the lab's review mode on the hand-keyed clips and the mocap
   clips, using onion skins and the mocap overlay.
5. **Human sign-off.** The human reviews the comparison image and the review mode, and pins notes
   (`docs/animation_notes/`) or replies in chat. The next pass starts after sign-off.

## 3. Where detail can show in the game

This is the honest constraint on "maximum detail". The game renders pixel art at 640×360. The
character is roughly 60 pixels tall at the lab's default zoom. Threads, stitching and the lamellar
lacing cannot show at that size. They can show in close-ups: the lab's 960×540 mode zoomed in,
character previews, portraits and cutscenes. So detail lives in two places:

- **Gameplay reads (silhouette and colour blocks), which must survive 60 pixels:**
  - the oversized hood;
  - the scarf tails;
  - the stacked shoulder plates;
  - the red obi knot and its two long tassels;
  - the open, tattered outer robe;
  - wide trousers narrowing into wrapped shins;
  - the gold pattern band;
  - the red cord accents.
  
  These get extra care in the D0/D1 passes and in the pixel-readability pass (Phase 5.5).
- **Close-up detail.** Everything from D3 and D4 is built at full quality for close-ups, with
  levels of detail so gameplay doesn't pay for it:

  | Level | Triangles | For |
  |---|---|---|
  | LOD0 | about 60k | Close-ups |
  | LOD1 | about 15k | Gameplay |
  | LOD2 | about 5k | Distant or crowded scenes |

  Small geometry such as threads and fray strips is merged or dropped in LOD1 and LOD2 and
  carried by textures instead.

## 4. Layer stack

Each layer sits a set distance off the body, so layers never fight each other.

| # | Layer (master sheet numbering) | Offset from skin | How it moves |
|---|---|---|---|
| 0 | Body (skin: hands, eye band, a little forearm) | 0 | Skinned |
| 1 | Inner wrap top and trousers | 4 mm (trousers billow to 6 cm at the thigh) | Skinned; trouser volume on short chains |
| 2 | Mid robe: cross-front kimono tunic and inner sleeves | 10 mm | Skinned, blended over the hips |
| 3 | Wraps: chest and waist wraps, arm and leg bindings | 14 mm; they compress layer 2 at the waist and limbs | Skinned |
| 4 | Belt and ropes: main obi, red cord rope, ties | 20 mm at the waist | Rigid on Hips; tassels and rope ends on chains |
| 5 | Outer robes: open travel coat, layered skirts, hanging panels | 18–30 mm; it hangs free below the obi | Skinned above the waist, chains below |
| 6 | Armour: lamellar shoulder plates and under-pad, forearm and shin guards | Rests on layers 2, 3 and 5 | Rigid plates on a short tier chain from Clavicle and UpperArm |
| 7 | Scarf and collar: layered wraps and long tails | Over layers 5 and 6 at the neck | Collar skinned to Neck and Chest; tails on chains |
| 8 | Hood with red lacing and ties | Over the scarf | Skinned to Head and Neck; brim and ties on chains |

## 5. Phases

Each phase becomes its own task ticket. Every part follows the passes in section 1, with the
checks in section 2.

### Phase 0: Foundations (T-048)

1. **Reference prep.**
   - Crop the master sheet into named crops (`reference/crops/<part>.png`) with an index file
     (`reference/index.json`) that maps each part to its crops.
   - The crops: the full-body front, side and back; the main three-quarter render; every detail
     close-up; the hands; the feet; and the layer breakdowns.
   - Trace silhouette masks for front, side and back. This is automatic: the parchment
     background is light and the figure is dark.
2. **Higher-resolution references (recommended).** The close-ups on the sheet are only about 110
   pixels across, and the turnaround figures about 300 pixels tall. That is too small to read
   lacing patterns or plate counts. If the human can generate them, these would raise the
   ceiling most:
   - a large orthographic turnaround (front, side, back, at least 1500 pixels tall);
   - each detail close-up on its own at about 1024 pixels.
   
   The plan works without them, but D3 then interprets the close-ups rather than matching them.
3. **Body.** Rebuild the T-046 body to the design's proportions:
   - about 178 cm, 7.5–8 heads tall;
   - a lean, athletic build with long limbs.
   
   The body is mostly hidden, so the effort goes into what shows (hands, eye band, a hint of
   forearm and white hair at the hood opening) and into clean deformation under the clothes.
   It stays a collision and driver mesh for the layers.
4. **Skeleton.** Take the 30 bones from T-046 and give each hand **five fingers with three bones
   each**. The hand sheet's ninjutsu hand seal needs the index and middle fingers to move on
   their own, and T-028's hand signs need the same. Cloth chain bones are added by each part as
   it reaches D5. Expect about 110 bones in total.
5. **Tooling.**
   - `build.py` runs part modules in layer order from `parts/`.
   - A layer-shell helper makes offset surfaces with clearance.
   - A pattern-drape helper builds garments from flat sewing panels, stitches them and drapes
     them on the body with Blender's cloth solver, then keeps the result as clean quads. This
     gives real folds and drape.
   - Weight transfer from the body, with smoothing.
   - `compare.py` for the reference comparisons.
   - `fit_check.py`, which is `body_gap.py` extended to garments.
6. **Whole-outfit blockout (D0 for every part).** Build every part from Phases 1 to 4 as simple
   shapes. Check the front, side and back silhouettes against the masks and get sign-off on
   proportions and layering. Settle the one open decision (obi over or under the outer robe) here.

### Phase 1: Cloth layers, inner to outer (T-049)

These parts go through D1 to D3. Inner layers come first, because every outer layer is fitted
to the one beneath it.

| Part | Reference | Construction notes |
|---|---|---|
| 1.1 Inner wrap top | Layer breakdown ① | Fitted and mostly hidden. D1 only, plus edges that show at the collar and cuffs |
| 1.2 Trousers (hakama-style) | Front and side views, sheet 2 ⑦ | The general feel of both sheets (decision 3): big volume through the thigh, gathered into the shin wraps. Draped from panels. The pleats are a silhouette read |
| 1.3 Mid robe (cross-front kimono tunic) | Chest wrap close-up, ② | Crossed front, **left over right** (decision 2), with wide overlapping panels. Skirts split for kicks |
| 1.4 Sleeves, three layers | Modeling note ⑦ | A fitted inner sleeve, a middle wrap and a looser outer sleeve with frayed edges. The outer sleeve gets chains at D5 |
| 1.5 Outer robe and hanging panels | Main render, fabric pattern and cloth edge close-ups, notes ⑥ | Open at the front, layered skirts in staggered lengths, front split for kicks, big tatter cuts at D2. The gold band's position is set here; its art comes in Phase 5 |

### Phase 2: Armour (T-050)

| Part | Reference | Construction notes |
|---|---|---|
| 2.1 Shoulder lamellar with under-pad, **both shoulders** (decision 1) | Shoulder plate close-up, note ③ | Mirrored left and right. 3–4 tiers of small lacquered plates following the shoulder's curve, on a padded base. Each tier is rigid on a short chain from Clavicle and UpperArm, so the tiers fan apart when the arm rises instead of passing through each other. T-045's clavicle exists for this |
| 2.2 Forearm guards | Forearm guard close-up, note ⑧ | Layered wrap guards with leather straps. Rigid core with a skinned wrap edge |
| 2.3 Shin guards | Shin wrap close-up, note ⑨ | Wrapped guards over the trouser cuffs |

### Phase 3: Other cloth and leather pieces (T-051)

| Part | Reference | Construction notes |
|---|---|---|
| 3.1 Hood | Portrait, note ① | Oversized, with a deep shadow over the face. This is the single strongest read. Skinned to Head and Neck, with the brim edge on a short chain |
| 3.2 Scarf and collar | Notes ②, ⑦ | A heavy multi-layer collar and long, wind-reactive tails. The tails are the main motion read (D5) |
| 3.3 Face mask | Portrait | Fitted under the hood, leaving the eye band and white hair showing |
| 3.4 Chest wraps and crossed straps | Chest wrap close-up, note ④ | The light crossed bands over the mid robe |
| 3.5 Obi (main sash) | Rope belt close-up, note ⑤ | The wide dark sash that the rope sits on |
| 3.6 Arm and leg bindings | Forearm and shin close-ups | Spiral wraps conformed to the limb surface |
| 3.7 Tabi boots | Tabi side and sole, foot reference, note ⑩ | Split toe (this uses the T-046 toe bone), wrap-around ties, a thin flexible sole with the traction pattern (sole at D4) |
| 3.8 Fingerless gloves | Hand reference | Leather over the palm and back, fingers bare. They must hold up in all five hand poses: open, relaxed, curl, fist and seal |
| 3.9 Hair | Portrait | White strands at the hood opening, as hair cards on short chains |

### Phase 4: Threading and small details (T-052)

These are D3 parts, so the geometry is for close-ups. Each comes with a texture stand-in for
the lower levels of detail.

| Part | Reference | Construction notes |
|---|---|---|
| 4.1 Red braided rope and central knot | Rope belt close-up | Three-strand twisted rope generated along a path, and a decorative knot from a parametric knot curve |
| 4.2 Tassels | Main render | The two long red front tassels, on chains (D5) |
| 4.3 Hood lacing | Hood lacing close-up, note ① | Red cord laced along the hood seam on the left side, with anchor loops and hanging tied ends |
| 4.4 Lamellar lacing | Shoulder plate close-up | Cords through the plate rows, binding the tiers |
| 4.5 Ties and knots | Forearm and shin close-ups | Crisscross red ties on the shins and leather tie knots on the forearms |
| 4.6 Fray and torn strips | Cloth edge close-up | Thin strips and loose threads at the tattered hems and sleeve ends |
| 4.7 Stitching and seams | Close-ups | Seam lines on the main garments; geometry on hems, textures elsewhere |

### Phase 5: Surface, patterns and chakra natures (T-053)

1. **Material slots**, designed for recolouring by nature, as today with `palettes.json`:
   - Cloth dark
   - Robe
   - Outer robe
   - Pattern band
   - Wraps (linen)
   - Leather
   - Lamellar
   - Metal trim
   - Cord accent
   - Rope accent
   - Skin
   - Hair
   - Eyes
   - Mask
2. **Textures**, generated by script and baked in Blender: cloth weave, leather grain, lacquered
   plate with worn edges, the tabi sole pattern, stitches, and dirt and fray masks.
3. **Pattern motif per nature**, in the pattern band and accents:

   | Nature | Motif |
   |---|---|
   | Ember (fire) | Flame |
   | Tide (water) | Wave and water flow |
   | Spark (lightning) | Lightning lines |
   | Gale (wind), post-v1 | Spirals |
   | Stone (earth), post-v1 | Rugged lines |
   
   The palettes come from sheet 2. The game's v1 natures are Ember, Tide and Spark; Gale and
   Stone are listed as post-v1 in `palettes.json`, so they are built later from the same slots.
4. **Material feel per nature**, from sheet 2, as parameters rather than new meshes:

   | Nature | Feel |
   |---|---|
   | Ember | Heat-treated leather, warmer metal |
   | Tide | Layered, water-resistant cloth |
   | Spark | Sleek, resilient fabric |
   | Gale | Light, breathable layers |
   | Stone | Thick weave, reinforced |
5. **Pixel readability pass.** View every nature at gameplay zoom in the lab and tune the
   values until the gameplay reads in section 3 survive.

### Phase 6: Motion, integration and replacing the Shinobi (T-054)

1. **Secondary motion together.** Tune all the chains in one pass:
   - scarf tails;
   - hood brim and ties;
   - tassels;
   - rope ends;
   - skirt panels;
   - outer sleeves;
   - trouser volume;
   - hair.
   
   Use T-031's spring bones and colliders (arms included, now that the robe clears them), and
   check them against the action studies on the sheets.
2. **Close-up cloth.** Real cloth simulation for the outer robe and scarf in close-ups (T-037),
   with the spring bones as the gameplay fallback.
3. **Levels of detail** (LOD0 to LOD2), and the performance check in the arena.
4. **Swap into the game.**
   - The skeleton keeps today's bone names, so the hand-keyed clips and mocap clips carry over.
   - Proportions changed (the knee and the hips), so re-check foot planting and contact frames
     with the existing tests and review mode.
   - Update the nature renderer bindings and replace `shinobi_mage.glb`.
   - Run `fit_check.py` and `body_gap.py` across all clips.
5. **Retire the Shinobi Mage source.** The old Shinobi assets move to an archive tag.

## 6. Design decisions

Settled by the human on 2026-11-28. These override the sheets where they differ:

1. **Armour on both shoulders.** The lamellar plates and under-pads are symmetric, as the renders
   show. Ignore the master's "asymmetrical armor (left shoulder)" note.
2. **Robes cross left over right**, the traditional way for the living. The wearer's left panel
   lies over the right, which reads as a "y" from the front. This applies to the mid robe, the
   inner wrap top and the chest wraps. Ignore the master's "right over left" note.
3. **Trousers take the general feel of both sheets.** That means full, billowing hakama volume
   through the thigh and gathered into the shin wraps. The exact width is set by eye at the
   blockout, somewhere between the master and sheet 2.
4. **No weapons by default.** He carries no sword or other weapon. Nothing in the build reserves
   space for one.

Still open, and settled at the blockout (Phase 0.6) with a comparison render:

5. **Obi over or under the outer robe.** The master lists belt then outer robe (inner to outer);
   sheet 2 lists the belt under the coat. The render reads as an open coat with the obi showing
   in the opening.

## 7. Budgets

| | Target |
|---|---|
| Triangles | About 60k at LOD0, 15k at LOD1, 5k at LOD2 (today's model has 7,180 faces) |
| Bones | About 110: 30 body, 30 fingers, about 50 cloth and armour chains |
| Material slots | 14 or fewer (section 5) |
| Textures | One 2048 atlas for cloth and leather, one 1024 for metal and cord, one pattern mask set per nature |
| Influences | At most 4 per vertex |

# Combat animation principles and review checklist

Every agent who makes, retargets, tunes or reviews a combat or locomotion clip checks it against
this page. That covers hand-keyed, generated and mocap clips alike. Written for T-067. The
ideas are adapted from Ian Caffino's Dreamscaper combat talk, as summarised by the human on
2026-11-29, and from the traditional animation principles. The numbers and the mapping to our
code are ours.

## 1. The one idea

**Combat animation quality is not animation fidelity.** A simple clip with strong poses, clear
anticipation, an explosive strike, follow-through and an instant enemy reaction feels great. A
detailed clip with long blends, weak poses or bad spacing feels bad. Judge the whole strike, from
button press to enemy reaction, not the clip on its own.

## 2. What the player can actually see

The gameplay camera is orthographic at size 18 over a 640×360 internal image
(`default_visual_style_profile.tres`, `docs/art/rendering-spec.md`). So:

| Thing | Size on screen |
|---|---|
| One pixel | about **5 cm** |
| The whole character (about 1.8 m, 30–45° pitch) | about **30–36 px** tall |
| Forearm, shin | 5–8 px |
| Hand | 2–3 px; fingers are not visible |
| A 5° change in wrist or finger rotation | usually 0 px |

Rules that follow:

- A motion smaller than about **10 cm (2 px)** at the hands, feet or head doesn't exist for the
  player. Don't spend time on it at game zoom. It can matter in close-ups.
- Poses must read as a **silhouette** of about 30 px. Limbs that overlap the torso vanish.
- Exaggerate more than feels right in Blender. What looks wild at close range looks correct
  at 30 px.
- Fidelity work (fingers, cloth threads, fine twist) is for close-ups, portraits and cutscenes.
  It isn't for the run or the kicks at game zoom.

## 3. The parts of a strike, and where they live in our data

| Phase | What it does | Our data (`TaijutsuMove`) |
|---|---|---|
| Anticipation | Loads the body and tells the eye what's coming | `startup` (seconds), animation `0 → animation_contact` |
| Strike / active | The fast part; the hitbox is live | `active`, animation `animation_contact → animation_recovery` |
| Follow-through | Momentum carries on after contact | start of `recovery` |
| Recovery | Back to a state that can act; chains can cut in | rest of `recovery`; `transition_time` opens the chain window |
| Travel | The body moves toward the target | `lunge`, `travel_curve`, `pivot_degrees` |

- **Start on the anticipation pose with no blend** (T-060). Instant startup means the
  anticipation starts at once. It does not mean damage lands at once. The anticipation frames
  still play.
- **Follow-through is not recovery.** Follow-through shows momentum. Recovery is how long until
  the next action. A light kick has a short follow-through and gets cut by the chain. A heavy
  hit has big, visible over-rotation.
- **Bake the forward step into the clip.** If the code moves the character (`lunge`) but the
  feet don't step, the character slides. Every bit of travel needs a weight shift or a step
  that explains it.

## 4. The six principles that matter most here

### 4.1 Anticipation
The wind-up must explain the strike that follows. Our moves:

| Move | Anticipation that reads at 30 px |
|---|---|
| Roundhouse (`light_1`, `light_2`) | Hips load against the kick, the knee chambers high, the support foot turns |
| Spinning back kick (`light_3`) | Shoulders turn ahead of the hips, the body coils over the support leg |
| Front kick, charged (`charged_heavy`) | Deep knee chamber, the body sinks, weight goes back |
| Palm strikes (`gp_*`) | The hand pulls back to the hip or chest, weight shifts back, the rear shoulder opens |
| Jutsu cast | Hands set the sign, the body braces against the release |

Too short feels weightless. Too long feels sluggish. Wind Step's light startup (0.161 s) is the
reference for "short but visible".

### 4.2 Follow-through and overlapping action
The eye catches parts that move together. **No two body parts should start, peak and stop on
the same frame.** The default chain for a strike is support foot → hips → torso → shoulder →
elbow → wrist → cloth. For a run it's hips → torso → shoulders and head → arms → cloth. Offset
each link by a frame or two. Peaks should lag down the chain, and the far end overshoots and
settles.

### 4.3 Secondary action
Something supports the main motion without fighting it. Examples: the non-striking hand guards
during a palm, the arms counter-swing during a kick, the head stays level during the run.

### 4.4 Slow in and slow out, on purpose
Never use linear motion between keys. Strikes are lopsided: a controlled load, a very fast
strike (one or two frames of travel for the striking limb), then a slower, eased settle. A
roundhouse might be: steady chamber → snap out → short hold or overshoot at contact → slower
return.

### 4.5 Exaggeration
Push the pose past what's real until it reads at game zoom. Stretch the strike: full extension,
the body opened up, the support leg straight. Compress the load: crouched, coiled, limbs
tucked in.

### 4.6 Strong poses
Check the **anticipation, contact and follow-through poses one at a time** as single frames.
Each must read as a silhouette on its own: the direction of the strike, which limb strikes,
how much the body commits, and how strong it is.

**Style identity has to survive at 30 px.** Wind Step is wide kicking arcs, big hip turns and
high chambers. Gentle Palm is compact palms, circular arm paths, low stance and small controlled
weight shifts. If you can't tell two styles apart in silhouette, push the poses further apart.

## 5. The other principles, briefly

| Principle | For combat here |
|---|---|
| Squash and stretch | Compress on the load, stretch on the strike (pose, not mesh scaling) |
| Staging | The strike reads in the camera's direction; don't hide the limb behind the body |
| Straight ahead vs pose to pose | Key the poses first (anticipation, contact, follow-through), then the in-betweens |
| Arcs | Feet, hands and cloth move in curves; check with onion skins |
| Timing | Lights are quick, heavies slow to load and fast to strike, recovery tells you the cost |
| Solid drawing | Balance over the support foot, stable volumes, no knees bending backwards |
| Appeal | Each style has a few signature poses people remember |

## 6. Locomotion (for T-059)

- Control comes first. Movement never waits on the animation: no turn-in-place and no long
  start or stop. Weight comes from the pose and the overlap, not from delay.
- The feet don't slide. Stride length × cycles per second = run speed (`move_speed`, 6 m/s),
  and the planted foot is fixed during contact.
- Key the cycle as contact → down → passing → up for each foot. The ninja run's character is in
  the lean from the hips, the arms swept back and kept quiet, a low, smooth head path, and
  quick light contacts on the ball of the foot.
- The cloth (scarf, coat panels, rags) drags behind through the spring bones. It's a big part
  of why the run looks good, so check it at game zoom.

## 7. Where to spend effort

| Part | Priority |
|---|---|
| Anticipation pose, contact pose, how the body carries the momentum | Very high |
| Enemy hit reactions (T-062) | Very high |
| Follow-through, combo hand-offs (each end pose fits the next move's start) | High |
| The run cycle (seen most of the game) | High |
| Return to idle after an attack | Low: players almost always press something before it ends; a short blend is fine |
| Fine idle shifts, finger poses at game zoom | Low |

## 8. Reference attacks and timing

Don't fix frame counts up front. Tune new moves **against reference moves** and trade one thing
for another.

- Reference light: **Wind Step `light_1`**. Startup 0.161 s, active 0.043 s, recovery 0.269 s,
  6 damage, lunge 0.35.
- Reference heavy: **Wind Step `charged_heavy`**. Startup 0.416 s, active 0.115 s, recovery
  0.354 s, 14 damage, knockback 1.8, lunge 0.7.

| If a move gets more of... | ...it pays with |
|---|---|
| Damage | Longer startup |
| Reach | Longer recovery |
| Speed | Less damage |
| Push or displacement | Fewer follow-ups (it ends the chain) |
| Bigger enemy reaction | More commitment |

**Player attacks start faster than enemy attacks.** Grunt telegraph 0.6 s against our slowest
startup 0.416 s. Keep that gap so the player can cut off an enemy wind-up (T-063).

Enemy clips have the opposite goal to player clips. Player clips aim to be satisfying; enemy
clips aim to be easy to read: a clear wind-up pose, a sound cue, and a visible recovery (T-063).

## 9. Review checklist

Mark each item pass or fail in the ticket notes, with the review-mode frame where it applies.
A clip isn't ready for the human until everything passes or the failure is explained.

**Poses**
- [ ] The strike direction reads from the contact frame's silhouette alone, at game zoom.
- [ ] The striking limb is clear of the torso at contact.
- [ ] The anticipation pose shows what kind of strike follows.
- [ ] The amount of commitment matches the strength: light stays compact, heavy commits the body.
- [ ] The style is recognisable from silhouette (Wind Step against Gentle Palm).
- [ ] It still reads with the impact burst, shake and hit stop on.

**Motion**
- [ ] No two body parts start, peak and stop on the same frame (§4.2 chain).
- [ ] The hands, feet and cloth travel in arcs (onion skins).
- [ ] Eased, lopsided timing: controlled load, fast strike, slower settle. No linear spans.
- [ ] Follow-through shows momentum after contact (over-rotation, overshoot and settle).
- [ ] Every bit of `lunge` and travel is explained by a step or weight shift. No sliding.
- [ ] The support foot is planted where it should be (slide under 1 px, about 5 cm).
- [ ] Balance: the centre of mass is over the support, and no joint bends backwards.

**Fit in the game**
- [ ] It starts on its anticipation pose with no blend (from T-060 on).
- [ ] The end pose fits the next move's first pose in every chain the move is in.
- [ ] Contact frames (`animation_contact`) are measured, not guessed, and hit the dummy.
- [ ] It can be cancelled where the input priority says (T-060).
- [ ] There's a matching enemy reaction for its strength (T-062, once it exists).
- [ ] Time went into the parts the player sees (§7), not fingers or the return to idle.

## 10. How to review in the lab (T-040 review mode)

Launch: `tools/launch_shader_lab.ps1`. **F2** opens review mode.

1. Pick the clip. **Space** plays or pauses; **←/→** steps one frame; choose a speed (0.1×,
   0.25×, 0.5×, 1×).
2. **Silhouette check:** step to the anticipation, contact and follow-through frames. Check
   each at game zoom (**F1** cycles the internal resolution; 640×360 is the game's) and then
   zoomed in (mouse wheel).
3. **Arcs and overlap:** turn on onion skins (**O**). Look for straight-line paths and limbs
   that move together.
4. **Mocap clips:** **M** draws the captured skeleton over the model.
5. Pin notes to frames with the note box. They're saved to `docs/animation_notes/<clip>.md` and
   act as exact instructions for the next pass.
6. Then play it at 1× in the fight preview with effects on, and against the dummy.

## 11. Judging motion capture (T-041)

Mocap is a starting point, not the target. Judge `mocap_light_1` and any later capture **by
§9 at game zoom**: pose strength, overlap and readability. Don't judge it by how closely it
matches the performer. A capture that's "accurate" but has a weak silhouette loses to a keyed
clip with strong poses. If mocap wins, it's because it gives better weight shifts and overlap
to exaggerate from.

## 12. Procedural layers on top of clips (T-131, T-132)

**A procedural layer improves a good clip. It doesn't fix a bad one.** Judge every clip by §9
with the layers off first (Shader Lab → COMBAT TUNING → RUN POSTURE → untick "Lean into
steering"), then with them on.

### 12.1 What runs today

All of it is visual only and runs after the clip is sampled, as `SkeletonModifier3D` nodes on
the rig, in this order:

| Layer | What it does | Tuning |
|---|---|---|
| Run posture (`RunPosture`) | Banks into a cut, plunges into a start or reversal, rears up on a stop, on a damped spring | `data/movement/run_posture.tres` |
| Turn follow-through (same node) | The body trails a new heading for about a tenth of a second: head first, chest next, hips last | same |
| Speed posture (same node) | Stands the run's torso up as it slows, leans a little more when faster than authored | same |
| Stride warp (same node, runs first) | Shares a change of run speed between step rate and step length; re-solves the legs so planted feet stay planted | same |
| Grip poses (`GripPoseModifier`) | Closes the hands on a drawn tool | per tool |
| Cloth (`ClothChainModifier`) | Coat and scarf drag, swing and settle | `data/cloth/` |

Rules for any new layer:

- **Control comes first (§6).** A layer reads velocity, facing and state. It never writes them
  and never delays an input.
- **Authored poses win in combat.** Layers feed only from the Move state. A strike starts on its
  anticipation pose facing its target, with no trailing turn.
- **Drive it from change, through a spring.** Acceleration here is 225 m/s² and facing snaps, so
  real acceleration is a two-frame spike. Treat each change as a kick and let a spring spread it
  over a tenth of a second or so.
- **Keep the feet.** Bend the spine before tipping the hips; check the planted toe moves less
  than 5 cm.
- **Every number is a profile field with a Shader Lab slider** (decision 41: no separate lab
  scene).

### 12.2 What a clip must provide for the layers to work

- The shared skeleton and bone names (`Hips`, `Spine`, `Chest`, `Head`), with forward along +Z.
- Locomotion clips keep their feet planted for a stated ground speed, written in the generator
  (`RUN_SPEED` in `locomotion.py`) and matched by `PlayerAnimator.run_cycle_speed`.
- A loop's first and last frames match in pose and in speed.
- Clips that hand over to the run end on a named run phase (`dash_run_entry_phase`,
  `launch_run_entry_phase`), so the foot that lands is the run's next touchdown.
- Contact, recovery and release points are data on the move (`animation_contact`,
  `animation_recovery`), measured in review mode, not guessed.
- Don't bake cloth swing or a steering lean into a clip. The layers add both, and a baked one
  doubles up.

### 12.3 Considered and not adopted (2026-12-08)

From a proposal for a full procedural locomotion system:

| Idea | Decision | Why |
|---|---|---|
| Move to `AnimationTree` blend spaces | No | Manual sampling maps strike frames exactly onto startup, active and recovery, and holds under uncapped attack speed |
| Foot IK, pelvis IK, terrain adaptation | No | Flat arenas and a fixed high camera; feet are planted by construction |
| Motion matching, learned motion | No | Far more data and machinery than a stylised, fixed-camera game needs |
| Inertialization | Not yet | Short blends and phase-matched handovers cover the cases we have |
| Jog clip phase-matched to the run | Later, if still wanted | T-133's stride warp and the speed posture give slow runs shorter, upright steps without a clip; a real jog needs the Blender pipeline and a GLB re-export |
| Stride handling above the 1.45× rate clamp | Done in T-133 | Stride warp on the rig, no new clip; planted up to about 1.67× the authored speed |
| Fixed per-attack frame tables | No | §8: tune against the reference moves |
| Crouch | No | Not in the v0.5 controls |

### 12.4 A note on §2

§2's sizes were measured at orthographic size 18 on a 640×360 image. T-114 moved the defaults to
size 11 on 960×540, about 49 px per metre against 20. The character is roughly two and a half
times larger on screen than §2 says, so smaller motions read than its "10 cm" rule allows. §2's
table has not been re-measured.

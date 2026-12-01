class_name CombustionEnhancementDef
extends EnhancementDef
## Tunable data for Fire's Combustion enhancement (T-088, docs/tech/combat-model.md §4).
## Every Burning stack gain triggers an explosion centred on that enemy (small at 1 & 2,
## large at 3 then reset). Enhancement hits open an end-of-frame spread to other Burning
## enemies, gated to once per `spread_gate` seconds.

@export_group("Small Explosion (Stacks 1 & 2)")
@export_range(0.0, 100.0, 0.5) var small_damage: float = 7.0
@export_range(0.2, 10.0, 0.1) var small_radius: float = 1.9
@export_range(0.0, 20.0, 0.1) var small_knockback: float = 1.2

@export_group("Large Explosion (Stack 3 Payoff)")
@export_range(0.0, 200.0, 1.0) var large_damage: float = 24.0
@export_range(0.5, 12.0, 0.1) var large_radius: float = 3.4
@export_range(0.0, 25.0, 0.1) var large_knockback: float = 4.2
@export var large_reaction: Hit.Reaction = Hit.Reaction.STAGGER

@export_group("Spread")
## Minimum seconds between end-of-frame spreads.
@export_range(0.05, 5.0, 0.05) var spread_gate: float = 0.5

@export_group("Feedback & Audio")
## Hit-stop impact class requested through CombatFeedbackProfile on a large explosion.
@export var large_hit_stop: CombatFeedbackProfile.Impact = CombatFeedbackProfile.Impact.HEAVY
## Shake / rumble reaction class requested through CombatFeedbackProfile on a large explosion.
@export var large_shake_reaction: Hit.Reaction = Hit.Reaction.KNOCKDOWN
@export var small_sounds: Array[AudioStream] = []
@export var large_sounds: Array[AudioStream] = []
@export_range(1, 12, 1) var max_audio_voices: int = 4
@export_range(-24.0, 6.0, 0.5) var small_volume_db: float = -6.0
@export_range(-24.0, 6.0, 0.5) var large_volume_db: float = -1.5
@export_range(0.0, 0.3, 0.01) var pitch_jitter: float = 0.08

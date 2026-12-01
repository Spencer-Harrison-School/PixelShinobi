class_name ChakraFlowEnhancementDef
extends EnhancementDef
## Tunable data for Water's Chakra Flow enhancement (T-089, docs/tech/combat-model.md §4).
## Hits apply Saturated (`saturation`). Every enhancement hit grants bonus chakra scaled by
## currently Saturated enemies; reaching 3 stacks deals light water damage (after-effect)
## and grants a large chakra burst, then resets.

@export_group("Chakra Flow Scaling")
## Bonus chakra granted per currently Saturated enemy on each enhancement hit.
@export_range(0.0, 25.0, 0.25) var bonus_per_enemy: float = 2.5
## Whether the per-hit bonus follows ChakraBar's x0.65 per-target diminishing curve.
@export var apply_diminishing: bool = false

@export_group("Stack 3 Payoff")
@export_range(0.0, 80.0, 0.5) var payoff_damage: float = 10.0
@export_range(0.0, 100.0, 1.0) var payoff_chakra_burst: float = 18.0
@export_range(0.0, 15.0, 0.1) var payoff_knockback: float = 1.6

@export_group("Audio")
@export var gain_sounds: Array[AudioStream] = []
@export var payoff_sounds: Array[AudioStream] = []
@export_range(1, 12, 1) var max_audio_voices: int = 4
@export_range(-24.0, 6.0, 0.5) var gain_volume_db: float = -10.5
@export_range(-24.0, 6.0, 0.5) var payoff_volume_db: float = -3.0
@export_range(0.0, 0.3, 0.01) var pitch_jitter: float = 0.06

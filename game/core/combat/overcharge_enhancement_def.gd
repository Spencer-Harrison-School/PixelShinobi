class_name OverchargeEnhancementDef
extends EnhancementDef
## Tunable data for Lightning's Overcharge enhancement (T-090, docs/tech/combat-model.md §4).
## Hits apply Charged (`charge`). Each Charged enemy grants capped movement speed and uncapped
## attack speed. At 3 stacks: lightning damage (after-effect) and a stun through EnemyControl.

@export_group("Speed Scaling")
@export_range(0.0, 0.5, 0.01) var move_speed_per_enemy: float = 0.08
@export_range(1.0, 2.5, 0.05) var move_speed_cap: float = 1.40
## Attack speed bonus per Charged enemy (stat is uncapped; animator has its own playback-rate limit).
@export_range(0.0, 0.5, 0.01) var attack_speed_per_enemy: float = 0.12

@export_group("Stack 3 Payoff")
@export_range(0.0, 120.0, 1.0) var payoff_damage: float = 16.0
@export_range(0.1, 6.0, 0.1) var payoff_stun_duration: float = 1.6

@export_group("Audio")
@export var charge_sounds: Array[AudioStream] = []
@export var payoff_sounds: Array[AudioStream] = []
@export_range(1, 12, 1) var max_audio_voices: int = 4
@export_range(-24.0, 6.0, 0.5) var charge_volume_db: float = -9.0
@export_range(-24.0, 6.0, 0.5) var payoff_volume_db: float = -2.0
@export_range(0.0, 0.3, 0.01) var pitch_jitter: float = 0.08

class_name CombatVoiceProfile
extends Resource
## Recorded vocal banks and playback tuning. Shared definitions carry no playback state.
@export var enabled: bool = true
@export var attack_samples: Array[AudioStream] = []
@export var hurt_samples: Array[AudioStream] = []
@export var attack_volume_db: float = -2.0
@export var hurt_volume_db: float = 0.0
@export var hurt_cooldown: float = 0.22
@export var max_voices: int = 2
@export var max_distance: float = 24.0
@export var unit_size: float = 8.0

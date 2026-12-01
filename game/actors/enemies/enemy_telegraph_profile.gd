class_name EnemyTelegraphProfile
extends Resource
## Shared hierarchy in Threat order. Per-attack poses/cues remain separate authored data.
@export var poses: Array[EnemyAttackPose] = []
@export var chakra_cue: AudioStream
@export var cue_volume_db: PackedFloat32Array = PackedFloat32Array([-16.0, -10.0, -5.0, -1.0])
@export var cue_pitch: PackedFloat32Array = PackedFloat32Array([1.1, 1.0, 0.85, 0.7])
@export var pose_strength: PackedFloat32Array = PackedFloat32Array([1.0, 1.15, 1.3, 1.45])
@export var cue_max_distance: float = 40.0
@export var cue_unit_size: float = 12.0
@export var color_enabled: bool = true
@export var glow_strength: float = 0.35
@export var fallback_arm_length: float = 0.32
@export var fallback_arm_width: float = 0.13
@export var fallback_shoulder_height: float = 1.05
@export var fallback_shoulder_width: float = 0.4


func pose_for(definition: EnemyDef) -> EnemyAttackPose:
	var index: int = int(definition.attack_intent)
	return poses[index] if index >= 0 and index < poses.size() else null


func cue_for(definition: EnemyDef) -> AudioStream:
	if definition.gathers_chakra:
		return definition.chakra_gather_cue if definition.chakra_gather_cue != null else chakra_cue
	if definition.attack_cue != null:
		return definition.attack_cue
	var pose: EnemyAttackPose = pose_for(definition)
	return pose.cue if pose != null else null

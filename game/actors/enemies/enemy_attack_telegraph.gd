class_name EnemyAttackTelegraph
extends Node
## Presentation follows the enemy's authoritative phase. No processing clock or gameplay
## callbacks: Grunt starts/cancels cues and supplies the phase, progress and local clock.
signal cue_started(stream: AudioStream, volume_db: float, pitch: float)

var definition: EnemyDef
var profile: EnemyTelegraphProfile
var audio: AudioStreamPlayer3D
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []


func setup(enemy: Grunt) -> void:
	definition = enemy.definition
	profile = enemy.telegraph_profile
	audio = AudioStreamPlayer3D.new()
	audio.name = "PreAttackCue"
	audio.max_distance = profile.cue_max_distance
	audio.unit_size = profile.cue_unit_size
	enemy.add_child(audio)
	# The capsule remains useful for tests/dummies; give it arms that express the same keys.
	if not enemy is SparringPartner:
		for side: float in [-1.0, 1.0]:
			var shoulder := Node3D.new()
			enemy.visual.add_child(shoulder)
			shoulder.position = Vector3(side * profile.fallback_shoulder_width, profile.fallback_shoulder_height, 0.0)
			var elbow := Node3D.new()
			shoulder.add_child(elbow)
			elbow.position.y = -profile.fallback_arm_length
			for joint: Node3D in [shoulder, elbow]:
				var mesh := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(profile.fallback_arm_width, profile.fallback_arm_length, profile.fallback_arm_width)
				mesh.mesh = box
				mesh.material_override = enemy._material
				mesh.position.y = -profile.fallback_arm_length * 0.5
				joint.add_child(mesh)
			_arms.append(shoulder)
			_elbows.append(elbow)


func start_cue() -> void:
	audio.stream = profile.cue_for(definition)
	audio.volume_db = profile.cue_volume_db[definition.attack_threat]
	audio.pitch_scale = profile.cue_pitch[definition.attack_threat]
	audio.stream_paused = false
	if audio.stream != null:
		audio.play()
		cue_started.emit(audio.stream, audio.volume_db, audio.pitch_scale)


func cancel_cue() -> void:
	if audio != null:
		audio.stop()
	# An interrupt must also remove the primitive body's attack silhouette.
	_apply_arms(pose(EnemyAttackPose.Phase.NONE, 0.0))


func pose(phase: EnemyAttackPose.Phase, progress: float) -> Dictionary:
	var keys: EnemyAttackPose = profile.pose_for(definition)
	return keys.sample(phase, progress, profile.pose_strength[definition.attack_threat]) if keys != null else {}


func apply_root(visual: Node3D, phase: EnemyAttackPose.Phase, progress: float) -> void:
	var sample: Dictionary = pose(phase, progress)
	if sample.is_empty():
		return
	visual.position = sample["position"]
	visual.rotation = sample["rotation"]
	_apply_arms(sample)


func _apply_arms(sample: Dictionary) -> void:
	if sample.is_empty():
		return
	for index: int in _arms.size():
		_arms[index].rotation = sample["left_arm" if index == 0 else "right_arm"]
		_elbows[index].rotation.x = sample["elbows"][index]


func apply_rig(skeleton: Skeleton3D, phase: EnemyAttackPose.Phase, progress: float) -> void:
	if phase == EnemyAttackPose.Phase.NONE or skeleton == null:
		return
	var sample: Dictionary = pose(phase, progress)
	if sample.is_empty():
		return
	# Animation is sampled afresh before this additive layer; rotations never accumulate.
	for index: int in 2:
		var side: String = "L" if index == 0 else "R"
		var arm: int = skeleton.find_bone("UpperArm_" + side)
		var elbow: int = skeleton.find_bone("Forearm_" + side)
		if arm >= 0:
			skeleton.set_bone_pose_rotation(arm, skeleton.get_bone_pose_rotation(arm) * Quaternion.from_euler(sample["left_arm" if index == 0 else "right_arm"]))
		if elbow >= 0:
			skeleton.set_bone_pose_rotation(elbow, skeleton.get_bone_pose_rotation(elbow) * Quaternion(Vector3.RIGHT, sample["elbows"][index]))

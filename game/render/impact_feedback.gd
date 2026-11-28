class_name ImpactFeedback
extends Node3D
## Per-owner bounded confirmed-contact effects; never changes global time or shared materials.
@export var profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
var _bursts: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _audio: AudioStreamPlayer3D
var _sample: AudioStreamWAV
var _last_sound_frame: int = -1
var _camera: Camera3D
var _camera_baseline: float = 0.0
var _camera_remaining: float = 0.0

func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.top_level = true
	_audio.max_polyphony = 2
	add_child(_audio)
	# Deterministically synthesized physical click, no external audio dependency.
	_sample = AudioStreamWAV.new()
	_sample.format = AudioStreamWAV.FORMAT_16_BITS
	_sample.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(2205 * 2)
	for i: int in 2205:
		var t: float = float(i) / 22050.0
		var amplitude: float = sin(TAU * (180.0 * t + 400.0 * t * t)) * exp(-t * 70.0)
		bytes.encode_s16(i * 2, int(amplitude * 16000.0))
	_sample.data = bytes
	_audio.stream = _sample

func contact(position: Vector3, direction: Vector3, heavy: bool, color: Color) -> void:
	if profile == null or not profile.enabled or not position.is_finite():
		return
	if _bursts.size() >= maxi(0, profile.max_bursts):
		return
	var burst := MeshInstance3D.new()
	burst.top_level = true
	var quad := QuadMesh.new()
	var size: float = profile.heavy_size if heavy else profile.light_size
	quad.size = Vector2.ONE * size * 2.0
	burst.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = preload("res://render/impact_burst.gdshader")
	material.set_shader_parameter("impact_color", color)
	burst.material_override = material
	add_child(burst)
	burst.global_position = position
	var normal: Vector3 = direction.normalized() if not direction.is_zero_approx() else Vector3.FORWARD
	burst.quaternion = Quaternion(Vector3.BACK, normal)
	_bursts.append(burst)
	_ages.append(0.0)
	if profile.sound_enabled and _audio != null and _last_sound_frame != Engine.get_process_frames():
		_last_sound_frame = Engine.get_process_frames()
		_audio.global_position = position
		_audio.volume_db = linear_to_db(maxf(profile.sound_volume, 0.00001))
		_audio.pitch_scale = 0.8 if heavy else 1.2
		_audio.play()
	if profile.camera_impulse_enabled:
		if not is_instance_valid(_camera):
			_camera = get_viewport().get_camera_3d()
			if _camera != null:
				_camera_baseline = _camera.h_offset
		_camera_remaining = maxf(_camera_remaining, profile.camera_impulse_duration)
	if profile.rumble_enabled:
		for device: int in Input.get_connected_joypads():
			Input.start_joy_vibration(device, profile.rumble_strength, profile.rumble_strength if heavy else 0.0, 0.06)

func _process(delta: float) -> void:
	_camera_remaining = maxf(0.0, _camera_remaining - delta)
	if is_instance_valid(_camera):
		var progress: float = _camera_remaining / maxf(profile.camera_impulse_duration, 0.001)
		_camera.h_offset = _camera_baseline + sin(progress * TAU) * profile.camera_impulse_distance * progress
	for i: int in range(_bursts.size() - 1, -1, -1):
		_ages[i] += delta
		var progress: float = _ages[i] / maxf(profile.burst_duration, 0.001)
		if progress >= 1.0:
			_bursts[i].queue_free()
			_bursts.remove_at(i)
			_ages.remove_at(i)
		else:
			(_bursts[i].material_override as ShaderMaterial).set_shader_parameter("progress", progress)

func reset() -> void:
	_camera_remaining = 0.0
	if is_instance_valid(_camera):
		_camera.h_offset = _camera_baseline
	_camera = null
	for burst: MeshInstance3D in _bursts:
		burst.queue_free()
	_bursts.clear()
	_ages.clear()
	if _audio != null:
		_audio.stop()

func _exit_tree() -> void:
	if is_instance_valid(_camera):
		_camera.h_offset = _camera_baseline

class_name ImpactFeedback
extends Node3D
## Per-owner bounded confirmed-contact effects: ink hit-splat, click, small screen shake.
## Never changes global time or shared materials. Hit stop lives on the actors themselves.
@export var profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
const BURST_SHADER: Shader = preload("res://render/impact_burst.gdshader")
var _bursts: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _durations: Array[float] = []
var _audio: AudioStreamPlayer3D
var _sample: AudioStreamWAV
var _last_sound_frame: int = -1
var _camera: Camera3D
var _camera_baseline: Vector2 = Vector2.ZERO
var _camera_remaining: float = 0.0
var _camera_elapsed: float = 0.0
var _camera_amplitude: float = 0.0
var _camera_direction: Vector2 = Vector2.RIGHT
var _rng := RandomNumberGenerator.new()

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
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	var size: float = profile.heavy_size if heavy else profile.light_size
	quad.size = Vector2.ONE * size * 2.0
	burst.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = BURST_SHADER
	material.render_priority = 10
	material.set_shader_parameter("impact_color", color)
	material.set_shader_parameter("seed", _rng.randf() * 100.0)
	var normal: Vector3 = direction.normalized() if not direction.is_zero_approx() else Vector3.FORWARD
	material.set_shader_parameter("hit_direction", normal)
	material.set_shader_parameter("progress", 0.0)
	if heavy:
		material.set_shader_parameter("fat_spikes", 12)
		material.set_shader_parameter("thin_spikes", 10)
	burst.material_override = material
	add_child(burst)
	burst.global_position = position
	_bursts.append(burst)
	_ages.append(0.0)
	_durations.append(profile.burst_duration * (1.25 if heavy else 1.0))
	if profile.sound_enabled and _audio != null and _last_sound_frame != Engine.get_process_frames():
		_last_sound_frame = Engine.get_process_frames()
		_audio.global_position = position
		_audio.volume_db = linear_to_db(maxf(profile.sound_volume, 0.00001))
		_audio.pitch_scale = 0.8 if heavy else 1.2
		_audio.play()
	if profile.camera_impulse_enabled:
		_start_camera_impulse(normal, heavy)
	if profile.rumble_enabled:
		for device: int in Input.get_connected_joypads():
			Input.start_joy_vibration(device, profile.rumble_strength, profile.rumble_strength if heavy else 0.0, 0.06)

func _start_camera_impulse(direction: Vector3, heavy: bool) -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
		if _camera == null:
			return
		_camera_baseline = Vector2(_camera.h_offset, _camera.v_offset)
	var pixel: float = _pixel_size()
	var amplitude: float
	if pixel > 0.0:
		amplitude = pixel * (profile.camera_impulse_heavy_pixels if heavy else profile.camera_impulse_light_pixels)
	else:
		amplitude = profile.camera_impulse_distance * (1.6 if heavy else 1.0)
	_camera_amplitude = maxf(_camera_amplitude if _camera_remaining > 0.0 else 0.0, amplitude)
	# Kick the frame along the strike as seen on screen, plus a little vertical so it never reads flat.
	var screen := Vector2(direction.dot(_camera.global_basis.x), direction.dot(_camera.global_basis.y))
	_camera_direction = (screen.normalized() if screen.length() > 0.2 else Vector2.RIGHT)
	_camera_direction = (_camera_direction + Vector2(0.0, 0.5)).normalized()
	_camera_remaining = profile.camera_impulse_duration
	_camera_elapsed = 0.0

func _pixel_size() -> float:
	if is_instance_valid(_camera) and _camera.has_method("get_pixel_size") and _camera.has_method("is_snap_enabled"):
		if bool(_camera.call("is_snap_enabled")):
			return float(_camera.call("get_pixel_size"))
	return 0.0

func camera_shake_offset() -> Vector2:
	if _camera_remaining <= 0.0:
		return Vector2.ZERO
	var decay: float = _camera_remaining / maxf(profile.camera_impulse_duration, 0.001)
	# Alternate every 1/30 s: snappy two-step jolt rather than a smooth wobble.
	var flip: float = 1.0 if int(_camera_elapsed * 30.0) % 2 == 0 else -1.0
	var offset: Vector2 = _camera_direction * _camera_amplitude * decay * flip
	var pixel: float = _pixel_size()
	if pixel > 0.0:
		offset = (offset / pixel).round() * pixel
	return offset

func _process(delta: float) -> void:
	if _camera_remaining > 0.0:
		_camera_elapsed += delta
		_camera_remaining = maxf(0.0, _camera_remaining - delta)
	if is_instance_valid(_camera):
		var offset: Vector2 = _camera_baseline + camera_shake_offset()
		_camera.h_offset = offset.x
		_camera.v_offset = offset.y
	for i: int in range(_bursts.size() - 1, -1, -1):
		_ages[i] += delta
		var progress: float = _ages[i] / maxf(_durations[i], 0.001)
		if progress >= 1.0:
			_bursts[i].queue_free()
			_bursts.remove_at(i)
			_ages.remove_at(i)
			_durations.remove_at(i)
		else:
			(_bursts[i].material_override as ShaderMaterial).set_shader_parameter("progress", progress)

func reset() -> void:
	_camera_remaining = 0.0
	_restore_camera()
	_camera = null
	for burst: MeshInstance3D in _bursts:
		burst.queue_free()
	_bursts.clear()
	_ages.clear()
	_durations.clear()
	if _audio != null:
		_audio.stop()

func _restore_camera() -> void:
	if is_instance_valid(_camera):
		_camera.h_offset = _camera_baseline.x
		_camera.v_offset = _camera_baseline.y

func _exit_tree() -> void:
	_restore_camera()

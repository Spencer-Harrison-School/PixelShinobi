class_name ImpactFeedback
extends Node3D
## Per-owner confirmed-contact layers (T-042, T-064): recorded hit sound, hit flash on the struck
## enemy, impact VFX matched to the style and nature, optional damage numbers, screen shake and
## rumble. Shake, rumble and flash strength come from the hit's reaction class
## (CombatFeedbackProfile), scaled by the player's settings. Never changes global time or shared
## materials. Hit stop lives on the actors themselves.

## Keys of the optional `detail` passed to contact(). All are optional.
const REACTION := "reaction"          # int Hit.Reaction, or -1 for legacy moves
const FAMILY := "contact_family"      # StringName TaijutsuMove.contact_family
const TARGET := "target"              # Node3D that was struck; flashed if it has set_hit_flash()
const INFUSION := "infusion"          # Nature of an active infusion, or null
const ELEMENTAL := "elemental"        # bool: colour the contact core for an enhancement or jutsu
const DAMAGE := "damage"              # float, for damage numbers
const NATURE := "nature"              # Nature of the attacker; picks the T-126 hit style when ELEMENTAL

@export var profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
const BURST_SHADER: Shader = preload("res://render/impact_burst.gdshader")
const STYLE_SHADER: Shader = preload("res://render/impact_style.gdshader")
var _bursts: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _durations: Array[float] = []
var _particles: Array[GPUParticles3D] = []
var _flash_targets: Array[Node] = []
var _flash_remaining: Array[float] = []
var _audio: AudioStreamPlayer3D
var _numbers: DamageNumbers
var _camera: Camera3D
var _camera_baseline: Vector2 = Vector2.ZERO
var _camera_remaining: float = 0.0
var _camera_duration: float = 0.1
var _camera_elapsed: float = 0.0
var _camera_amplitude: float = 0.0
var _camera_direction: Vector2 = Vector2.RIGHT
var _rng := RandomNumberGenerator.new()

## Last shake (internal pixels) and rumble requested, for tests and the lab readout.
var last_shake_pixels: float = 0.0
var last_rumble: float = 0.0

func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.top_level = true
	_audio.max_polyphony = 2
	add_child(_audio)

## A strike the owner landed. `heavy` marks heavy inputs and finishers for legacy moves.
func contact(position: Vector3, direction: Vector3, heavy: bool, color: Color, hit_sound: AudioStream = null, detail: Dictionary = {}) -> void:
	if profile == null or not profile.enabled or not position.is_finite():
		return
	var reaction: int = int(detail.get(REACTION, -1))
	# Audio is independent of the visual burst budget. No pitch lift or synthetic layer.
	if profile.sound_enabled and _audio != null and hit_sound != null:
		_audio.global_position = position
		_audio.stream = hit_sound
		_audio.volume_db = linear_to_db(maxf(profile.sound_volume, 0.00001))
		_audio.pitch_scale = 1.0
		_audio.play()
	var normal: Vector3 = direction.normalized() if not direction.is_zero_approx() else Vector3.FORWARD
	_flash(detail.get(TARGET) as Node, reaction, heavy)
	if profile.damage_numbers_enabled:
		_damage_number(position, float(detail.get(DAMAGE, 0.0)), heavy or reaction >= Hit.Reaction.FLYBACK)
	if profile.camera_impulse_enabled:
		var pixels: float = profile.shake_pixels_for(reaction, heavy) * profile.shake_scale
		_start_camera_impulse(normal, pixels, profile.camera_impulse_duration)
		# Rumble rides on shake: whenever the frame kicks, the hands feel it.
		if profile.rumble_enabled and pixels > 0.0:
			var strength: float = profile.rumble_for(reaction, heavy)
			_rumble(strength, strength if heavy or reaction >= Hit.Reaction.STAGGER else 0.0)
	_spawn_vfx(position, normal, heavy, color, detail)

## The owner was struck. Shake and rumble are deliberately much weaker than landing a hit.
func received(hit: Dictionary) -> void:
	if profile == null or not profile.enabled or not profile.camera_impulse_enabled:
		return
	var direction: Vector3 = hit.get(Hit.DIRECTION, Hit.knockback_of(hit))
	if not direction.is_finite() or direction.is_zero_approx():
		direction = Vector3.FORWARD
	var pixels: float = profile.received_shake_pixels * profile.shake_scale
	_start_camera_impulse(direction.normalized(), pixels, profile.camera_impulse_duration * profile.received_shake_duration_scale)
	if profile.rumble_enabled and pixels > 0.0:
		_rumble(clampf(profile.received_rumble * profile.rumble_scale, 0.0, 1.0), 0.0)

func _rumble(weak: float, strong: float) -> void:
	last_rumble = weak
	if weak <= 0.0:
		return
	for device: int in Input.get_connected_joypads():
		Input.start_joy_vibration(device, weak, strong, profile.rumble_duration * (1.0 + weak))

func _flash(target: Node, reaction: int, heavy: bool) -> void:
	if not is_instance_valid(target) or not target.has_method(&"set_hit_flash"):
		return
	var amount: float = profile.flash_amount_for(reaction, heavy)
	if amount <= 0.0:
		return
	var index: int = _flash_targets.find(target)
	if index < 0:
		_flash_targets.append(target)
		_flash_remaining.append(0.0)
		index = _flash_targets.size() - 1
	_flash_remaining[index] = maxf(_flash_remaining[index], profile.flash_time_for(reaction, heavy))
	target.call(&"set_hit_flash", amount)

func _damage_number(position: Vector3, amount: float, heavy: bool) -> void:
	if amount <= 0.0 or not is_inside_tree():
		return
	if _numbers == null:
		_numbers = DamageNumbers.new()
		add_child(_numbers)
	_numbers.spawn(position + Vector3.UP * 0.25, amount, heavy)

func _spawn_vfx(position: Vector3, normal: Vector3, heavy: bool, color: Color, detail: Dictionary) -> void:
	if profile.ink_vfx_enabled and not _contact_visible(position):
		return
	var family: StringName = detail.get(FAMILY, &"")
	var infusion: Nature = detail.get(INFUSION) as Nature
	var style_mode: int = int(profile.family_vfx.get(family, -1)) if profile.style_vfx_enabled else -1
	var nature_mode: int = int(infusion.element) if profile.style_vfx_enabled and infusion != null else 0
	var elemental: bool = infusion != null or bool(detail.get(ELEMENTAL, false))
	var nature: Nature = detail.get(NATURE) as Nature
	if elemental and nature != null and profile.nature_hit_vfx_enabled and profile.nature_vfx != null:
		var nature_style: NatureVfxStyle = profile.nature_vfx.style_for(nature)
		if nature_style != null:
			_spawn_nature(position, normal, heavy, nature_style)
			return
	var contact_color: Color = color if elemental or not profile.ink_vfx_enabled else profile.vfx_paper_color
	if style_mode < 0:
		_spawn_ink(position, normal, heavy, contact_color)
	if style_mode >= 0 or nature_mode > 0:
		_spawn_style(position, normal, heavy, contact_color, style_mode, nature_mode, infusion)

func _spawn_ink(position: Vector3, normal: Vector3, heavy: bool, color: Color) -> void:
	var material := _quad_material(BURST_SHADER, normal)
	material.set_shader_parameter("impact_color", color)
	if heavy:
		material.set_shader_parameter("fat_spikes", 12)
		material.set_shader_parameter("thin_spikes", 10)
	_add_burst(position, profile.heavy_size if heavy else profile.light_size, material, profile.burst_duration * (1.25 if heavy else 1.0))

func _spawn_style(position: Vector3, normal: Vector3, heavy: bool, color: Color, style_mode: int, nature_mode: int, infusion: Nature) -> void:
	var material := _quad_material(STYLE_SHADER, normal)
	material.set_shader_parameter("style_mode", style_mode)
	material.set_shader_parameter("nature_mode", nature_mode)
	material.set_shader_parameter("style_color", color)
	material.set_shader_parameter("nature_color", infusion.effect_color if infusion != null else color)
	_add_burst(position, profile.style_vfx_heavy_size if heavy else profile.style_vfx_size, material, profile.style_vfx_duration * (1.25 if heavy else 1.0))

## T-126: the nature's own hit: its burst shape on a quad, plus a spray of its particles.
func _spawn_nature(position: Vector3, normal: Vector3, heavy: bool, style: NatureVfxStyle) -> void:
	var effect_seed: float = _rng.randf() * 100.0
	var material: ShaderMaterial = NatureVfx.burst_material(style, heavy, profile, effect_seed)
	material.render_priority = 10
	material.set_shader_parameter("hit_direction", normal)
	if not _add_burst(position, style.burst_size_for(heavy), material, style.burst_duration_for(heavy)):
		return
	var burst: MeshInstance3D = _bursts.back()
	if profile.nature_hit_shockwave_enabled:
		NatureVfx.attach_shockwave(burst, style, heavy)
	if profile.nature_hit_light_enabled:
		NatureVfx.attach_flash_light(burst, style, heavy, style.burst_duration_for(heavy))
	if not profile.nature_hit_particles_enabled:
		return
	_particles = _particles.filter(func(node: GPUParticles3D) -> bool: return is_instance_valid(node))
	_particles.append_array(NatureVfx.spawn_hit_particles(self, burst.global_position, normal, style, heavy, profile, effect_seed))


func _quad_material(shader: Shader, normal: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 10
	profile.apply_ink_style(material)
	material.set_shader_parameter("seed", _rng.randf() * 100.0)
	material.set_shader_parameter("hit_direction", normal)
	material.set_shader_parameter("progress", 0.0)
	return material

## False when the burst budget is spent.
func _add_burst(position: Vector3, size: float, material: ShaderMaterial, duration: float) -> bool:
	if _bursts.size() >= maxi(0, profile.max_bursts):
		return false
	var burst := MeshInstance3D.new()
	burst.top_level = true
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size * 2.0
	burst.mesh = quad
	burst.material_override = material
	add_child(burst)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var offset: Vector3 = (camera.global_position - position).normalized() * profile.vfx_surface_offset if camera != null else Vector3.ZERO
	burst.global_position = position + offset
	_bursts.append(burst)
	_ages.append(0.0)
	_durations.append(duration)
	return true

func _start_camera_impulse(direction: Vector3, pixels: float, duration: float) -> void:
	last_shake_pixels = maxf(0.0, pixels)
	if pixels <= 0.0 or not is_inside_tree():
		return
	if not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
		if _camera == null:
			return
		_camera_baseline = Vector2(_camera.h_offset, _camera.v_offset)
	var pixel: float = _pixel_size()
	var amplitude: float
	if pixel > 0.0:
		amplitude = pixel * pixels
	else:
		amplitude = profile.camera_impulse_distance * pixels / maxf(profile.camera_impulse_light_pixels, 0.001)
	# A weaker shake never cuts a stronger one short.
	if _camera_remaining > 0.0 and _current_amplitude() > amplitude:
		return
	_camera_amplitude = amplitude
	# Kick the frame along the strike as seen on screen, plus a little vertical so it never reads flat.
	var screen := Vector2(direction.dot(_camera.global_basis.x), direction.dot(_camera.global_basis.y))
	_camera_direction = (screen.normalized() if screen.length() > 0.2 else Vector2.RIGHT)
	_camera_direction = (_camera_direction + Vector2(0.0, 0.5)).normalized()
	_camera_duration = maxf(duration, 0.001)
	_camera_remaining = _camera_duration
	_camera_elapsed = 0.0

func _current_amplitude() -> float:
	return _camera_amplitude * _camera_remaining / maxf(_camera_duration, 0.001)

func _pixel_size() -> float:
	if is_instance_valid(_camera) and _camera.has_method("get_pixel_size") and _camera.has_method("is_snap_enabled"):
		if bool(_camera.call("is_snap_enabled")):
			return float(_camera.call("get_pixel_size"))
	return 0.0

func camera_shake_offset() -> Vector2:
	if _camera_remaining <= 0.0:
		return Vector2.ZERO
	# Alternate every 1/30 s: snappy two-step jolt rather than a smooth wobble.
	var flip: float = 1.0 if int(_camera_elapsed * 30.0) % 2 == 0 else -1.0
	var offset: Vector2 = _camera_direction * _current_amplitude() * flip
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
	for i: int in range(_flash_targets.size() - 1, -1, -1):
		_flash_remaining[i] -= delta
		if _flash_remaining[i] <= 0.0 or not is_instance_valid(_flash_targets[i]):
			_end_flash(i)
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
			NatureVfx.set_extra_progress(_bursts[i], progress)

func _end_flash(i: int) -> void:
	if is_instance_valid(_flash_targets[i]):
		_flash_targets[i].call(&"set_hit_flash", 0.0)
	_flash_targets.remove_at(i)
	_flash_remaining.remove_at(i)

func is_flashing(target: Node) -> bool:
	return _flash_targets.has(target)

func reset() -> void:
	_camera_remaining = 0.0
	_restore_camera()
	_camera = null
	for i: int in range(_flash_targets.size() - 1, -1, -1):
		_end_flash(i)
	for burst: MeshInstance3D in _bursts:
		burst.queue_free()
	_bursts.clear()
	_ages.clear()
	_durations.clear()
	for spray: GPUParticles3D in _particles:
		if is_instance_valid(spray):
			spray.queue_free()
	_particles.clear()
	if _numbers != null:
		_numbers.clear()
	if _audio != null:
		_audio.stop()

func _restore_camera() -> void:
	if is_instance_valid(_camera):
		_camera.h_offset = _camera_baseline.x
		_camera.v_offset = _camera_baseline.y

func _exit_tree() -> void:
	_restore_camera()


func _contact_visible(position: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.is_equal_approx(position):
		return true
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, position, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

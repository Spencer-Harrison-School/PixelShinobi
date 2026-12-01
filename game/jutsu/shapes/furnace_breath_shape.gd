class_name FurnaceBreathShape
extends JutsuShape
## Fire jutsu: Furnace Breath (T-091, docs/design/01-combat-and-magic.md §7, combat-model.md §5).
## - 3 s continuous flame stream from the front of the character using the CHANNEL state.
## - Player keeps walking while facing turns at a slowed rate; the flame spine bends smoothly
##   with the turn and lights the ground with an OmniLight3D.
## - Ticks at ~10/s (rehit_interval = 0.1 s) as JUTSU-class hits with STUN reactions (stunlocking
##   weak enemies). Combustion's 0.25 s enhancement-hit interval & 0.5 s spread gate pace cascades.
## - Might scales damage; Reach scales length and width. Dash or hit-stun cancels immediately.

signal expired

const STREAM_SHADER: Shader = preload("res://render/vfx/furnace_breath_stream.gdshader")
const START_SFX: AudioStream = preload("res://audio/jutsu/furnace_breath_start.wav")
const LOOP_SFX: AudioStreamWAV = preload("res://audio/jutsu/furnace_breath_loop.wav")
const END_SFX: AudioStream = preload("res://audio/jutsu/furnace_breath_end.wav")

const SPINE_SEGMENTS := 9

@export var rehit_interval: float = 0.1
@export var stream_width: float = 1.5
@export var spine_bend_rate: float = 10.0

var effective_length: float = 5.2
var effective_width: float = 1.5
var effective_damage: float = 3.5
var duration: float = 3.0
var age: float = 0.0
var cancelled: bool = false
var ticks_fired: int = 0

var _done: bool = false
var _rehit := RehitTracker.new()
var _spine_dirs: Array[Vector3] = []
var _plumes: Array[MeshInstance3D] = []
var _plume_mats: Array[ShaderMaterial] = []
var _ground_light: OmniLight3D
var _audio_oneshot: AudioStreamPlayer3D
var _audio_loop: AudioStreamPlayer3D


func _ready() -> void:
	if cast == null:
		return
	var r_scale: float = cast.range_scale()
	effective_length = maxf(0.8, stats.size * r_scale)
	effective_width = maxf(0.5, stream_width * r_scale)
	effective_damage = cast.scaled_damage(stats.damage)
	duration = cast.jutsu.channel_duration if cast.jutsu != null else maxf(0.1, stats.lifetime)
	_rehit = RehitTracker.new(rehit_interval)

	var init_dir: Vector3 = _caster_facing()
	_spine_dirs.clear()
	for _i: int in range(SPINE_SEGMENTS):
		_spine_dirs.append(init_dir)

	_sync_origin()
	_build_visuals()
	_setup_audio()


func _build_visuals() -> void:
	var fire_col: Color = verbs.effect_color if verbs != null else Color(1.0, 0.48, 0.24, 1.0)
	for i: int in range(SPINE_SEGMENTS):
		var flow_t: float = float(i) / float(maxi(1, SPINE_SEGMENTS - 1))
		var plume := MeshInstance3D.new()
		plume.top_level = true
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var quad := QuadMesh.new()
		var size: float = lerpf(effective_width * 0.55, effective_width * 1.15, flow_t)
		quad.size = Vector2(size, size)
		plume.mesh = quad

		var mat := ShaderMaterial.new()
		mat.shader = STREAM_SHADER
		mat.render_priority = 9
		mat.set_shader_parameter("fire_color", fire_col)
		mat.set_shader_parameter("core_color", Color(1.0, 0.94, 0.68, 1.0))
		mat.set_shader_parameter("rim_color", Color(0.24, 0.06, 0.04, 1.0))
		mat.set_shader_parameter("flow_t", flow_t)
		mat.set_shader_parameter("time_sec", 0.0)
		mat.set_shader_parameter("fade_alpha", 1.0)
		plume.material_override = mat
		add_child(plume)
		_plumes.append(plume)
		_plume_mats.append(mat)

	# Dynamic ground fire light that sweeps with the stream.
	_ground_light = OmniLight3D.new()
	_ground_light.top_level = true
	_ground_light.light_color = fire_col
	_ground_light.light_energy = 2.6
	_ground_light.omni_range = maxf(3.5, effective_length * 1.15)
	_ground_light.shadow_enabled = false
	add_child(_ground_light)
	_update_visual_positions()


func _setup_audio() -> void:
	_audio_oneshot = AudioStreamPlayer3D.new()
	_audio_oneshot.top_level = true
	_audio_oneshot.unit_size = 14.0
	add_child(_audio_oneshot)
	_audio_oneshot.global_position = global_position
	_audio_oneshot.stream = START_SFX
	_audio_oneshot.volume_db = -3.0
	_audio_oneshot.play()

	_audio_loop = AudioStreamPlayer3D.new()
	_audio_loop.top_level = true
	_audio_loop.unit_size = 14.0
	add_child(_audio_loop)
	_audio_loop.global_position = global_position
	if LOOP_SFX != null:
		var wav: AudioStreamWAV = LOOP_SFX.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
		_audio_loop.stream = wav
	_audio_loop.volume_db = -5.5
	_audio_loop.play()


func _physics_process(delta: float) -> void:
	if _done or cancelled:
		return
	age += delta
	_rehit.advance(delta)
	_sync_origin()
	_step_spine(delta)
	_update_visual_positions()
	_deliver_stream_hits()
	if age >= duration:
		_finish(false)


func cancel_cast() -> void:
	if _done:
		return
	cancelled = true
	_finish(true)


func _finish(was_cancelled: bool) -> void:
	if _done:
		return
	_done = true
	if _audio_loop != null and is_instance_valid(_audio_loop):
		_audio_loop.stop()
	if _audio_oneshot != null and is_instance_valid(_audio_oneshot) and is_inside_tree():
		_audio_oneshot.global_position = global_position
		_audio_oneshot.stream = END_SFX
		_audio_oneshot.volume_db = -4.0
		_audio_oneshot.play()
	if not was_cancelled and cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"end_channel"):
		cast.caster.call(&"end_channel", self)
	expired.emit()
	queue_free()


func _caster_facing() -> Vector3:
	if cast != null and is_instance_valid(cast.caster):
		var caster_facing: Variant = cast.caster.get(&"facing")
		if caster_facing is Vector3 and not (caster_facing as Vector3).is_zero_approx():
			var flat := Vector3((caster_facing as Vector3).x, 0.0, (caster_facing as Vector3).z)
			if not flat.is_zero_approx():
				return flat.normalized()
	return flat_aim()


func _sync_origin() -> void:
	if cast == null or not is_instance_valid(cast.caster):
		return
	var dir: Vector3 = _caster_facing()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), cast.caster.global_position)
	if _audio_loop != null and is_instance_valid(_audio_loop):
		_audio_loop.global_position = global_position + dir * (effective_length * 0.4)


func _step_spine(delta: float) -> void:
	if _spine_dirs.is_empty():
		return
	_spine_dirs[0] = _caster_facing()
	var blend: float = clampf(spine_bend_rate * delta, 0.0, 1.0)
	for i: int in range(1, _spine_dirs.size()):
		var prev: Vector3 = _spine_dirs[i - 1]
		var cur: Vector3 = _spine_dirs[i]
		var next_dir: Vector3 = cur.lerp(prev, blend)
		next_dir.y = 0.0
		_spine_dirs[i] = next_dir.normalized() if not next_dir.is_zero_approx() else prev


func _segment_position(index: int) -> Vector3:
	var t: float = float(index) / float(maxi(1, SPINE_SEGMENTS - 1))
	var dist: float = 0.55 + t * maxf(0.1, effective_length - 0.55)
	var dir: Vector3 = _spine_dirs[index] if index < _spine_dirs.size() else _caster_facing()
	return global_position + dir * dist + Vector3.UP * (1.05 - 0.12 * t)


func _update_visual_positions() -> void:
	var fade: float = 1.0
	if age < 0.12:
		fade = clampf(age / 0.12, 0.2, 1.0)
	elif age > duration - 0.18:
		fade = clampf((duration - age) / 0.18, 0.0, 1.0)
	for i: int in range(_plumes.size()):
		var plume: MeshInstance3D = _plumes[i]
		if is_instance_valid(plume):
			plume.global_position = _segment_position(i)
		var mat: ShaderMaterial = _plume_mats[i]
		if mat != null:
			mat.set_shader_parameter("time_sec", age)
			mat.set_shader_parameter("fade_alpha", fade)
	if _ground_light != null and is_instance_valid(_ground_light):
		var mid_pos: Vector3 = _segment_position(SPINE_SEGMENTS / 2)
		_ground_light.global_position = Vector3(mid_pos.x, global_position.y + 0.9, mid_pos.z)
		_ground_light.light_energy = (2.4 + 0.45 * sin(age * 28.0)) * fade


func _deliver_stream_hits() -> void:
	var enh_rules: EnhancementRules = _caster_enhancement_rules()
	var half_w: float = effective_width * 0.5
	var hit_any: bool = false
	for enemy: Node3D in enemies():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if not _is_in_stream(enemy.global_position, half_w):
			continue
		if not _rehit.try_hit(enemy.get_instance_id()):
			continue
		hit_any = true
		var dir: Vector3 = _caster_facing()
		var hit: Dictionary = cast.make_hit(
			stats.damage,
			dir * 0.6,
			[],
			enemy.global_position + Vector3.UP * 0.9
		)
		# Stun-class hit reaction so weak enemies caught in the stream are stunlocked.
		hit[Hit.REACTION] = Hit.Reaction.STUN
		if enh_rules != null:
			enh_rules.stamp_hit(hit)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", hit)
	if hit_any:
		ticks_fired += 1


func _is_in_stream(world_pos: Vector3, half_width: float) -> bool:
	var radius_sq: float = half_width * half_width
	for i: int in range(_spine_dirs.size()):
		var seg_pos: Vector3 = _segment_position(i)
		var dx: float = world_pos.x - seg_pos.x
		var dz: float = world_pos.z - seg_pos.z
		if dx * dx + dz * dz <= radius_sq:
			return true
	return false


func _caster_enhancement_rules() -> EnhancementRules:
	if cast == null or cast.caster == null or not is_instance_valid(cast.caster):
		return null
	var rules_var: Variant = cast.caster.get(&"enhancement_rules")
	if rules_var is EnhancementRules:
		return rules_var as EnhancementRules
	return null

class_name ChakraFlowVfx
extends Node3D
## Visuals and soft voice-limited audio for Water's Chakra Flow enhancement (T-089).
## Renders Saturated pip droplet markers, visible chakra streams/pulses flying to the player
## on bonus and burst, and a crisp pixel-art water splash on stack-3 payoff.

@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")

const SPLASH_SHADER: Shader = preload("res://render/vfx/chakra_flow_splash.gdshader")

const SPLASH_DURATION := 0.32
const STREAM_DURATION := 0.26
const PULSE_DURATION := 0.24
const MAX_ACTIVE_STREAMS := 18

var _splashes: Array[Dictionary] = []
var _streams: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _pip_drops: Dictionary = {} # int -> { "node": MeshInstance3D, "material": StandardMaterial3D, "enemy": Node3D, "phase": float, "count": int }
var _voice_pool: Array[Dictionary] = []
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if get_parent() is EnhancementRules:
		var rules := get_parent() as EnhancementRules
		if rules.owner_actor is PlayerController:
			feedback_profile = (rules.owner_actor as PlayerController).feedback_profile
	_rng.randomize()


func _process(delta: float) -> void:
	_clock += delta
	_step_splashes(delta)
	_step_streams(delta)
	_step_pulses(delta)
	_step_pip_drops(delta)


func spawn_payoff_splash(pos: Vector3, color: Color) -> void:
	if not is_inside_tree() or not pos.is_finite():
		return
	var mat := ShaderMaterial.new()
	mat.shader = SPLASH_SHADER
	feedback_profile.apply_ink_style(mat)
	mat.render_priority = 11
	mat.set_shader_parameter("water_color", color)
	mat.set_shader_parameter("foam_color", Color(0.88, 0.97, 1.0, 1.0))
	mat.set_shader_parameter("deep_color", Color(0.08, 0.24, 0.48, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	mat.set_shader_parameter("emission_boost", 1.55)

	var quad_node := MeshInstance3D.new()
	quad_node.top_level = true
	quad_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	quad_node.mesh = quad
	quad_node.material_override = mat
	add_child(quad_node)
	quad_node.global_position = pos + Vector3.UP * 0.85

	_splashes.append({
		"node": quad_node,
		"material": mat,
		"age": 0.0,
		"duration": SPLASH_DURATION,
	})


## Spawns glowing blue chakra orbs streaming from `from_pos` to `target_player`, plus a
## crisp chakra pulse ring around the player on arrival.
func spawn_chakra_stream(from_pos: Vector3, target_player: Node3D, is_burst: bool, color: Color) -> void:
	if not is_inside_tree() or target_player == null or not is_instance_valid(target_player):
		return
	var orb_count: int = 4 if is_burst else 2
	for i: int in range(orb_count):
		if _streams.size() >= MAX_ACTIVE_STREAMS:
			_free_stream(0)
		var orb := MeshInstance3D.new()
		orb.top_level = true
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sphere := SphereMesh.new()
		sphere.radius = 0.14 if is_burst else 0.095
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		orb.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.82, 0.96, 1.0, 1.0) if is_burst else color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.4 if is_burst else 1.7
		orb.material_override = mat
		add_child(orb)
		var start: Vector3 = from_pos + Vector3.UP * (0.85 + float(i) * 0.12)
		var side_offset := Vector3(_rng.randf_range(-0.65, 0.65), _rng.randf_range(0.35, 0.95), _rng.randf_range(-0.65, 0.65))
		orb.global_position = start
		_streams.append({
			"node": orb,
			"start": start,
			"arc_offset": side_offset,
			"target": target_player,
			"is_burst": is_burst,
			"color": color,
			"age": -float(i) * 0.03,
			"duration": STREAM_DURATION * (1.15 if is_burst else 0.9),
		})


func spawn_player_pulse(target_player: Node3D, is_burst: bool, color: Color) -> void:
	if not is_inside_tree() or target_player == null or not is_instance_valid(target_player):
		return
	var ring := MeshInstance3D.new()
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 14
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.94, 1.0, 0.9) if is_burst else color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.2 if is_burst else 1.5
	ring.material_override = mat
	add_child(ring)
	ring.global_position = target_player.global_position + Vector3.UP * 0.85
	ring.scale = Vector3(0.3, 0.2, 0.3)
	_pulses.append({
		"node": ring,
		"material": mat,
		"target": target_player,
		"max_radius": 1.45 if is_burst else 0.95,
		"age": 0.0,
		"duration": PULSE_DURATION * (1.25 if is_burst else 0.85),
	})


func update_saturated_pip(enemy: Node, stack_count: int, color: Color) -> void:
	if not is_inside_tree() or enemy == null or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	var id: int = enemy.get_instance_id()
	if stack_count <= 0:
		_remove_pip_drop(id)
		return
	if not (enemy is TrainingDummy):
		var fallback_pips: Node = enemy.get_node_or_null(^"StackPips")
		if fallback_pips is Node3D:
			(fallback_pips as Node3D).visible = false
	if not _pip_drops.has(id):
		var drop := MeshInstance3D.new()
		drop.top_level = true
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sphere := SphereMesh.new()
		sphere.radius = 0.13
		sphere.height = 0.32
		sphere.radial_segments = 8
		sphere.rings = 4
		drop.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.84, 0.96, 1.0, 1.0)
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.65
		drop.material_override = mat
		add_child(drop)
		_pip_drops[id] = {
			"node": drop,
			"material": mat,
			"enemy": enemy as Node3D,
			"phase": _rng.randf() * TAU,
			"count": stack_count,
		}
	else:
		var entry: Dictionary = _pip_drops[id]
		entry["count"] = stack_count
		var mat: StandardMaterial3D = entry["material"] as StandardMaterial3D
		if mat != null:
			mat.emission = color
			mat.emission_energy_multiplier = 1.5 + 0.55 * float(stack_count)


func sync_saturated_pips(tagged: Array[Node], color: Color) -> void:
	var active_ids: Dictionary = {}
	for enemy: Node in tagged:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var stacks_var: Variant = enemy.get(&"stacks")
		var count: int = (stacks_var as EnhancementStacks).count if stacks_var is EnhancementStacks else 0
		if count > 0:
			active_ids[enemy.get_instance_id()] = true
			update_saturated_pip(enemy, count, color)
	var stale: Array[int] = []
	for id: int in _pip_drops.keys():
		if not active_ids.has(id):
			stale.append(id)
	for id: int in stale:
		_remove_pip_drop(id)


func play_sound(pos: Vector3, is_payoff: bool, def: ChakraFlowEnhancementDef) -> bool:
	if not is_inside_tree() or def == null:
		return false
	var bank: Array[AudioStream] = def.payoff_sounds if is_payoff else def.gain_sounds
	if bank.is_empty():
		return false
	var stream: AudioStream = bank[_rng.randi_range(0, bank.size() - 1)]
	if stream == null:
		return false
	var max_voices: int = maxi(1, def.max_audio_voices)
	_ensure_voice_pool(max_voices)

	var chosen: Dictionary = {}
	for entry: Dictionary in _voice_pool:
		var p: AudioStreamPlayer3D = entry["player"] as AudioStreamPlayer3D
		if not p.playing:
			chosen = entry
			break
	if chosen.is_empty():
		if not is_payoff:
			return false
		var oldest_time: float = INF
		for entry: Dictionary in _voice_pool:
			if float(entry["started_at"]) < oldest_time:
				oldest_time = float(entry["started_at"])
				chosen = entry
	if chosen.is_empty():
		return false

	var player: AudioStreamPlayer3D = chosen["player"] as AudioStreamPlayer3D
	player.global_position = pos
	player.stream = stream
	player.volume_db = def.payoff_volume_db if is_payoff else def.gain_volume_db
	var jitter: float = clampf(def.pitch_jitter, 0.0, 0.3)
	player.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	player.play()
	chosen["started_at"] = _clock
	return true


func clear_all() -> void:
	for entry: Dictionary in _splashes:
		var node: Node = entry["node"] as Node
		if is_instance_valid(node):
			node.queue_free()
	_splashes.clear()
	for i: int in range(_streams.size() - 1, -1, -1):
		_free_stream(i)
	for entry: Dictionary in _pulses:
		var node: Node = entry["node"] as Node
		if is_instance_valid(node):
			node.queue_free()
	_pulses.clear()
	for id: int in _pip_drops.keys().duplicate():
		_remove_pip_drop(id)


func _ensure_voice_pool(max_voices: int) -> void:
	while _voice_pool.size() < max_voices:
		var p := AudioStreamPlayer3D.new()
		p.top_level = true
		p.unit_size = 12.0
		p.max_distance = 36.0
		add_child(p)
		_voice_pool.append({
			"player": p,
			"started_at": -1.0,
		})


func _step_splashes(delta: float) -> void:
	for i: int in range(_splashes.size() - 1, -1, -1):
		var entry: Dictionary = _splashes[i]
		entry["age"] = float(entry["age"]) + delta
		var progress: float = float(entry["age"]) / maxf(float(entry["duration"]), 0.001)
		var node: Node = entry["node"] as Node
		if progress >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_splashes.remove_at(i)
			continue
		var mat: ShaderMaterial = entry["material"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("progress", progress)


func _step_streams(delta: float) -> void:
	for i: int in range(_streams.size() - 1, -1, -1):
		var entry: Dictionary = _streams[i]
		entry["age"] = float(entry["age"]) + delta
		var age: float = float(entry["age"])
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		var target: Node3D = entry["target"] as Node3D
		if not is_instance_valid(node) or target == null or not is_instance_valid(target):
			_free_stream(i)
			continue
		if age < 0.0:
			node.visible = false
			continue
		node.visible = true
		var t: float = age / maxf(float(entry["duration"]), 0.001)
		if t >= 1.0:
			spawn_player_pulse(target, bool(entry["is_burst"]), entry["color"] as Color)
			_free_stream(i)
			continue
		var start: Vector3 = entry["start"] as Vector3
		var end: Vector3 = target.global_position + Vector3.UP * 0.95
		var mid: Vector3 = start.lerp(end, 0.5) + (entry["arc_offset"] as Vector3)
		var u: float = 1.0 - t
		var pos: Vector3 = (u * u) * start + (2.0 * u * t) * mid + (t * t) * end
		node.global_position = pos
		var s: float = 1.0 - 0.35 * t
		node.scale = Vector3.ONE * s


func _free_stream(index: int) -> void:
	var entry: Dictionary = _streams[index]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	_streams.remove_at(index)


func _step_pulses(delta: float) -> void:
	for i: int in range(_pulses.size() - 1, -1, -1):
		var entry: Dictionary = _pulses[i]
		entry["age"] = float(entry["age"]) + delta
		var t: float = float(entry["age"]) / maxf(float(entry["duration"]), 0.001)
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		var target: Node3D = entry["target"] as Node3D
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_pulses.remove_at(i)
			continue
		if target != null and is_instance_valid(target):
			node.global_position = target.global_position + Vector3.UP * (0.75 + 0.35 * t)
		var ease_out: float = 1.0 - pow(1.0 - t, 2.0)
		var r: float = lerpf(0.28, float(entry["max_radius"]), ease_out)
		node.scale = Vector3(r, 0.16, r)
		var mat: StandardMaterial3D = entry["material"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(1.0 - t, 0.0, 1.0)


func _step_pip_drops(delta: float) -> void:
	var stale: Array[int] = []
	for id: int in _pip_drops.keys():
		var entry: Dictionary = _pip_drops[id]
		var enemy: Node3D = entry["enemy"] as Node3D
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			stale.append(id)
			continue
		var stacks_var: Variant = enemy.get(&"stacks")
		var count: int = (stacks_var as EnhancementStacks).count if stacks_var is EnhancementStacks else 0
		if count <= 0:
			stale.append(id)
			continue
		var phase: float = float(entry["phase"]) + delta * 5.0
		entry["phase"] = phase
		var pip_y: float = 2.15
		var pips_node: Node = enemy.get_node_or_null("StackPips")
		if pips_node is Node3D:
			pip_y = (pips_node as Node3D).position.y + 0.3
		var bob: float = 0.07 * sin(phase)
		var scale_f: float = 0.8 + 0.2 * float(count)
		node.global_position = enemy.global_position + Vector3(0.0, pip_y + bob, 0.0)
		node.scale = Vector3(scale_f, scale_f * 1.15, scale_f)
	for id: int in stale:
		_remove_pip_drop(id)


func _remove_pip_drop(id: int) -> void:
	if not _pip_drops.has(id):
		return
	var entry: Dictionary = _pip_drops[id]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	_pip_drops.erase(id)

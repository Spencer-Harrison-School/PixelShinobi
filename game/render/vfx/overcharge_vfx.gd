class_name OverchargeVfx
extends Node3D
## Visuals and voice-limited audio for Lightning's Overcharge enhancement (T-090).
## Lightning is violet everywhere (T-058):
## - Charged pip spark crowns above tagged enemies;
## - Growing violet speed tell orbiting the player as Charged enemy count rises;
## - Violet lightning strike bolt and spinning stunned ring tell on stack-3 payoff.

@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")

const STRIKE_SHADER: Shader = preload("res://render/vfx/overcharge_strike.gdshader")

const STRIKE_DURATION := 0.26
const MAX_ORBIT_SPARKS := 6

var _strikes: Array[Dictionary] = []
var _stun_tells: Dictionary = {} # int -> { "node": MeshInstance3D, "enemy": Node3D, "remaining": float, "phase": float }
var _pip_sparks: Dictionary = {} # int -> { "node": MeshInstance3D, "material": StandardMaterial3D, "enemy": Node3D, "phase": float, "count": int }
var _player_sparks: Array[MeshInstance3D] = []
var _player_ring: MeshInstance3D
var _player_ring_mat: StandardMaterial3D
var _speed_target: Node3D
var _speed_count: int = 0
var _speed_color: Color = Color(0.70980392, 0.54901961, 1.0, 1.0)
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
	_step_strikes(delta)
	_step_stun_tells(delta)
	_step_pip_sparks(delta)
	_step_player_speed_tell(delta)


func set_player_speed_tell(player: Node3D, charged_count: int, color: Color) -> void:
	_speed_target = player
	_speed_count = maxi(0, charged_count)
	_speed_color = color
	if not is_inside_tree():
		return
	if _speed_count <= 0:
		if _player_ring != null and is_instance_valid(_player_ring):
			_player_ring.visible = false
		for s: MeshInstance3D in _player_sparks:
			if is_instance_valid(s):
				s.visible = false
		return
	_ensure_player_speed_nodes()


func spawn_lightning_strike(pos: Vector3, color: Color) -> void:
	if not is_inside_tree() or not pos.is_finite():
		return
	var mat := ShaderMaterial.new()
	mat.shader = STRIKE_SHADER
	feedback_profile.apply_ink_style(mat)
	mat.render_priority = 12
	mat.set_shader_parameter("spark_color", color)
	mat.set_shader_parameter("core_color", Color(0.96, 0.92, 1.0, 1.0))
	mat.set_shader_parameter("dark_color", Color(0.16, 0.07, 0.28, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	mat.set_shader_parameter("emission_boost", 2.1)

	var bolt := MeshInstance3D.new()
	bolt.top_level = true
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 3.8)
	bolt.mesh = quad
	bolt.material_override = mat
	add_child(bolt)
	bolt.global_position = pos + Vector3.UP * 1.9

	_strikes.append({
		"node": bolt,
		"material": mat,
		"age": 0.0,
		"duration": STRIKE_DURATION,
	})


func spawn_stun_tell(enemy: Node, duration: float, color: Color) -> void:
	if not is_inside_tree() or enemy == null or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	if duration <= 0.0:
		return
	var id: int = enemy.get_instance_id()
	if _stun_tells.has(id):
		var existing: Dictionary = _stun_tells[id]
		existing["remaining"] = maxf(float(existing["remaining"]), duration)
		return
	var ring := MeshInstance3D.new()
	ring.top_level = true
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.48
	torus.rings = 10
	torus.ring_segments = 5
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.9, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.2
	ring.material_override = mat
	add_child(ring)
	_stun_tells[id] = {
		"node": ring,
		"enemy": enemy as Node3D,
		"remaining": duration,
		"phase": 0.0,
	}


func update_charged_pip(enemy: Node, stack_count: int, color: Color) -> void:
	if not is_inside_tree() or enemy == null or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	var id: int = enemy.get_instance_id()
	if stack_count <= 0:
		_remove_pip_spark(id)
		return
	if not (enemy is TrainingDummy):
		var fallback_pips: Node = enemy.get_node_or_null(^"StackPips")
		if fallback_pips is Node3D:
			(fallback_pips as Node3D).visible = false
	if not _pip_sparks.has(id):
		var spark := MeshInstance3D.new()
		spark.top_level = true
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.34, 0.14)
		spark.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.94, 0.88, 1.0, 1.0)
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.0
		spark.material_override = mat
		add_child(spark)
		_pip_sparks[id] = {
			"node": spark,
			"material": mat,
			"enemy": enemy as Node3D,
			"phase": _rng.randf() * TAU,
			"count": stack_count,
		}
	else:
		var entry: Dictionary = _pip_sparks[id]
		entry["count"] = stack_count
		var mat: StandardMaterial3D = entry["material"] as StandardMaterial3D
		if mat != null:
			mat.emission = color
			mat.emission_energy_multiplier = 1.8 + 0.6 * float(stack_count)


func sync_charged_pips(tagged: Array[Node], color: Color) -> void:
	var active_ids: Dictionary = {}
	for enemy: Node in tagged:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var stacks_var: Variant = enemy.get(&"stacks")
		var count: int = (stacks_var as EnhancementStacks).count if stacks_var is EnhancementStacks else 0
		if count > 0:
			active_ids[enemy.get_instance_id()] = true
			update_charged_pip(enemy, count, color)
	var stale: Array[int] = []
	for id: int in _pip_sparks.keys():
		if not active_ids.has(id):
			stale.append(id)
	for id: int in stale:
		_remove_pip_spark(id)


func play_sound(pos: Vector3, is_payoff: bool, def: OverchargeEnhancementDef) -> bool:
	if not is_inside_tree() or def == null:
		return false
	var bank: Array[AudioStream] = def.payoff_sounds if is_payoff else def.charge_sounds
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
	player.volume_db = def.payoff_volume_db if is_payoff else def.charge_volume_db
	var jitter: float = clampf(def.pitch_jitter, 0.0, 0.3)
	player.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	player.play()
	chosen["started_at"] = _clock
	return true


func clear_all() -> void:
	_speed_count = 0
	if _player_ring != null and is_instance_valid(_player_ring):
		_player_ring.visible = false
	for s: MeshInstance3D in _player_sparks:
		if is_instance_valid(s):
			s.visible = false
	for entry: Dictionary in _strikes:
		var node: Node = entry["node"] as Node
		if is_instance_valid(node):
			node.queue_free()
	_strikes.clear()
	for id: int in _stun_tells.keys().duplicate():
		_remove_stun_tell(id)
	for id: int in _pip_sparks.keys().duplicate():
		_remove_pip_spark(id)


func _ensure_player_speed_nodes() -> void:
	if _player_ring == null or not is_instance_valid(_player_ring):
		_player_ring = MeshInstance3D.new()
		_player_ring.top_level = true
		_player_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var torus := TorusMesh.new()
		torus.inner_radius = 0.62
		torus.outer_radius = 0.72
		torus.rings = 14
		torus.ring_segments = 5
		_player_ring.mesh = torus
		_player_ring_mat = StandardMaterial3D.new()
		_player_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_player_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_player_ring_mat.albedo_color = Color(_speed_color.r, _speed_color.g, _speed_color.b, 0.65)
		_player_ring_mat.emission_enabled = true
		_player_ring_mat.emission = _speed_color
		_player_ring_mat.emission_energy_multiplier = 1.8
		_player_ring.material_override = _player_ring_mat
		add_child(_player_ring)
	while _player_sparks.size() < MAX_ORBIT_SPARKS:
		var s := MeshInstance3D.new()
		s.top_level = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(0.11, 0.24, 0.11)
		s.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.95, 0.9, 1.0, 1.0)
		mat.emission_enabled = true
		mat.emission = _speed_color
		mat.emission_energy_multiplier = 2.2
		s.material_override = mat
		add_child(s)
		_player_sparks.append(s)


func _step_player_speed_tell(_delta: float) -> void:
	if _speed_count <= 0 or _speed_target == null or not is_instance_valid(_speed_target):
		return
	if _player_ring == null or not is_instance_valid(_player_ring):
		return
	var base_pos: Vector3 = _speed_target.global_position
	var intensity: float = clampf(float(_speed_count) / 5.0, 0.2, 1.5)
	_player_ring.visible = true
	_player_ring.global_position = base_pos + Vector3.UP * 0.14
	var ring_scale: float = 0.85 + 0.14 * minf(float(_speed_count), 5.0)
	_player_ring.scale = Vector3(ring_scale, 0.2, ring_scale)
	_player_ring.rotation.y = _clock * (3.0 + float(_speed_count) * 1.4)
	if _player_ring_mat != null:
		_player_ring_mat.albedo_color.a = clampf(0.35 + 0.14 * float(_speed_count), 0.35, 0.92)
		_player_ring_mat.emission_energy_multiplier = 1.5 + 0.55 * intensity

	var visible_sparks: int = mini(_speed_count, MAX_ORBIT_SPARKS)
	var spin_speed: float = 4.5 + float(_speed_count) * 1.8
	var orbit_r: float = 0.58 + 0.06 * minf(float(_speed_count), 5.0)
	for i: int in range(_player_sparks.size()):
		var spark: MeshInstance3D = _player_sparks[i]
		if not is_instance_valid(spark):
			continue
		if i >= visible_sparks:
			spark.visible = false
			continue
		spark.visible = true
		var angle: float = _clock * spin_speed + (float(i) / float(maxi(visible_sparks, 1))) * TAU
		var y_off: float = 0.65 + 0.32 * sin(_clock * 6.0 + float(i) * 1.7)
		spark.global_position = base_pos + Vector3(cos(angle) * orbit_r, y_off, sin(angle) * orbit_r)
		spark.rotation = Vector3(0.35, -angle, 0.25)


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


func _step_strikes(delta: float) -> void:
	for i: int in range(_strikes.size() - 1, -1, -1):
		var entry: Dictionary = _strikes[i]
		entry["age"] = float(entry["age"]) + delta
		var progress: float = float(entry["age"]) / maxf(float(entry["duration"]), 0.001)
		var node: Node = entry["node"] as Node
		if progress >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_strikes.remove_at(i)
			continue
		var mat: ShaderMaterial = entry["material"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("progress", progress)


func _step_stun_tells(delta: float) -> void:
	var stale: Array[int] = []
	for id: int in _stun_tells.keys():
		var entry: Dictionary = _stun_tells[id]
		var enemy: Node3D = entry["enemy"] as Node3D
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		entry["remaining"] = float(entry["remaining"]) - delta
		if float(entry["remaining"]) <= 0.0 or enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			stale.append(id)
			continue
		var control_var: Variant = enemy.get(&"control")
		if control_var is EnemyControl and not (control_var as EnemyControl).is_stunned():
			stale.append(id)
			continue
		entry["phase"] = float(entry["phase"]) + delta * 8.0
		var p: float = float(entry["phase"])
		node.global_position = enemy.global_position + Vector3(0.0, 1.95 + 0.05 * sin(p), 0.0)
		node.rotation = Vector3(0.22 * sin(p * 0.7), p, 0.22 * cos(p * 0.7))
	for id: int in stale:
		_remove_stun_tell(id)


func _remove_stun_tell(id: int) -> void:
	if not _stun_tells.has(id):
		return
	var entry: Dictionary = _stun_tells[id]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	_stun_tells.erase(id)


func _step_pip_sparks(delta: float) -> void:
	var stale: Array[int] = []
	for id: int in _pip_sparks.keys():
		var entry: Dictionary = _pip_sparks[id]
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
		var phase: float = float(entry["phase"]) + delta * (10.0 + 4.0 * float(count))
		entry["phase"] = phase
		var pip_y: float = 2.15
		var pips_node: Node = enemy.get_node_or_null("StackPips")
		if pips_node is Node3D:
			pip_y = (pips_node as Node3D).position.y + 0.32
		var jitter_x: float = 0.05 * sin(phase * 2.3)
		node.global_position = enemy.global_position + Vector3(jitter_x, pip_y, 0.0)
		node.rotation = Vector3(0.0, phase * 1.4, 0.35 * sin(phase))
		var s: float = 0.75 + 0.22 * float(count)
		node.scale = Vector3(s, s * 1.15, s)
	for id: int in stale:
		_remove_pip_spark(id)


func _remove_pip_spark(id: int) -> void:
	if not _pip_sparks.has(id):
		return
	var entry: Dictionary = _pip_sparks[id]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	_pip_sparks.erase(id)

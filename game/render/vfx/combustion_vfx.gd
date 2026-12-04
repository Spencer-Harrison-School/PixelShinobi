class_name CombustionVfx
extends Node3D
## Visuals and voice-limited explosion audio for Fire's Combustion enhancement (T-088).
## Owned as a child of EnhancementRules when in the scene tree. Renders stepped pixel-art
## small/large explosions, spread ember arcs, and Burning pip flame flares.

@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")

const EXPLOSION_SHADER: Shader = preload("res://render/vfx/combustion_explosion.gdshader")

const SMALL_DURATION := 0.22
const LARGE_DURATION := 0.38
const SPREAD_DURATION := 0.16
const MAX_ACTIVE_BURSTS := 20

var _bursts: Array[Dictionary] = []
var _spread_arcs: Array[Dictionary] = []
var _pip_flares: Dictionary = {} # int (enemy instance_id) -> { "node": MeshInstance3D, "enemy": Node3D, "phase": float, "count": int }
var _voice_pool: Array[Dictionary] = [] # { "player": AudioStreamPlayer3D, "is_large": bool, "started_at": float }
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
	_step_bursts(delta)
	_step_spread_arcs(delta)
	_step_pip_flares(delta)


func spawn_explosion(pos: Vector3, radius: float, is_large: bool, color: Color) -> void:
	if not is_inside_tree() or not pos.is_finite():
		return
	if _bursts.size() >= MAX_ACTIVE_BURSTS:
		_free_burst(0)
	var duration: float = LARGE_DURATION if is_large else SMALL_DURATION
	var mat := ShaderMaterial.new()
	mat.shader = EXPLOSION_SHADER
	feedback_profile.apply_ink_style(mat)
	mat.render_priority = 12 if is_large else 11
	mat.set_shader_parameter("nature_color", color)
	mat.set_shader_parameter("core_color", Color(1.0, 0.95, 0.74, 1.0))
	mat.set_shader_parameter("scorch_color", Color(0.16, 0.05, 0.05, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	mat.set_shader_parameter("is_large", 1.0 if is_large else 0.0)
	mat.set_shader_parameter("emission_boost", 1.9 if is_large else 1.55)

	var burst := MeshInstance3D.new()
	burst.top_level = true
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	var visual_size: float = maxf(0.8, radius * (1.25 if is_large else 0.95))
	quad.size = Vector2.ONE * visual_size
	burst.mesh = quad
	burst.material_override = mat
	add_child(burst)
	burst.global_position = pos + Vector3.UP * 0.75

	var ring_mesh: MeshInstance3D = null
	var ring_mat: StandardMaterial3D = null
	if is_large:
		ring_mesh = MeshInstance3D.new()
		ring_mesh.top_level = true
		ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var torus := TorusMesh.new()
		torus.inner_radius = 0.78
		torus.outer_radius = 1.0
		torus.rings = 16
		torus.ring_segments = 6
		ring_mesh.mesh = torus
		ring_mat = StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.albedo_color = color
		ring_mat.emission_enabled = true
		ring_mat.emission = color
		ring_mat.emission_energy_multiplier = 2.0
		ring_mesh.material_override = ring_mat
		add_child(ring_mesh)
		ring_mesh.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
		ring_mesh.scale = Vector3(0.2, 0.15, 0.2)

	_bursts.append({
		"node": burst,
		"material": mat,
		"ring": ring_mesh,
		"ring_mat": ring_mat,
		"radius": radius,
		"age": 0.0,
		"duration": duration,
	})


## Readable ember-arc tell connecting the struck enemy to each Burning enemy receiving a spread.
func spawn_spread_tell(from_pos: Vector3, to_pos: Vector3, color: Color) -> void:
	if not is_inside_tree() or not from_pos.is_finite() or not to_pos.is_finite():
		return
	var start: Vector3 = from_pos + Vector3.UP * 0.9
	var end: Vector3 = to_pos + Vector3.UP * 0.9
	var delta_vec: Vector3 = end - start
	var length: float = delta_vec.length()
	if length < 0.05:
		return

	var beam := MeshInstance3D.new()
	beam.top_level = true
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.14, length)
	beam.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.45, 0.95)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	beam.material_override = mat
	add_child(beam)
	beam.global_position = start.lerp(end, 0.5)
	beam.look_at(end, Vector3.UP)

	_spread_arcs.append({
		"node": beam,
		"material": mat,
		"age": 0.0,
		"duration": SPREAD_DURATION,
	})


## Attaches or updates a crisp fiery pip flare above an enemy carrying Burning stacks.
func update_burning_pip(enemy: Node, stack_count: int, color: Color) -> void:
	if not is_inside_tree() or enemy == null or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	var id: int = enemy.get_instance_id()
	if stack_count <= 0:
		_remove_pip_flare(id)
		return
	if not (enemy is TrainingDummy):
		var fallback_pips: Node = enemy.get_node_or_null(^"StackPips")
		if fallback_pips is Node3D:
			(fallback_pips as Node3D).visible = false
	if not _pip_flares.has(id):
		var flare := MeshInstance3D.new()
		flare.top_level = true
		flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var diamond := PrismMesh.new()
		diamond.size = Vector3(0.24, 0.34, 0.24)
		flare.mesh = diamond
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.82, 0.38, 1.0)
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8
		flare.material_override = mat
		add_child(flare)
		_pip_flares[id] = {
			"node": flare,
			"material": mat,
			"enemy": enemy as Node3D,
			"phase": _rng.randf() * TAU,
			"count": stack_count,
		}
	else:
		var entry: Dictionary = _pip_flares[id]
		entry["count"] = stack_count
		var mat: StandardMaterial3D = entry["material"] as StandardMaterial3D
		if mat != null:
			mat.emission = color
			mat.emission_energy_multiplier = 1.6 + 0.65 * float(stack_count)


func sync_burning_pips(tagged: Array[Node], color: Color) -> void:
	var active_ids: Dictionary = {}
	for enemy: Node in tagged:
		if enemy == null or not is_instance_valid(enemy):
			continue
		var stacks_var: Variant = enemy.get(&"stacks")
		var count: int = (stacks_var as EnhancementStacks).count if stacks_var is EnhancementStacks else 0
		if count > 0:
			active_ids[enemy.get_instance_id()] = true
			update_burning_pip(enemy, count, color)
	var stale: Array[int] = []
	for id: int in _pip_flares.keys():
		if not active_ids.has(id):
			stale.append(id)
	for id: int in stale:
		_remove_pip_flare(id)


## Voice-limited explosion audio: caps simultaneous voices, adds pitch variation, and lets
## large payoff explosions preempt small ones so cascades stay punchy and readable.
func play_explosion_sound(pos: Vector3, is_large: bool, def: CombustionEnhancementDef) -> bool:
	if not is_inside_tree() or def == null:
		return false
	var bank: Array[AudioStream] = def.large_sounds if is_large else def.small_sounds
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
		# All voices busy: large explosions preempt the oldest small voice; small explosions drop gracefully.
		if not is_large:
			return false
		var oldest_time: float = INF
		for entry: Dictionary in _voice_pool:
			if not bool(entry["is_large"]) and float(entry["started_at"]) < oldest_time:
				oldest_time = float(entry["started_at"])
				chosen = entry
		if chosen.is_empty():
			# All voices are large: preempt the oldest voice.
			for entry: Dictionary in _voice_pool:
				if float(entry["started_at"]) < oldest_time:
					oldest_time = float(entry["started_at"])
					chosen = entry
	if chosen.is_empty():
		return false

	var player: AudioStreamPlayer3D = chosen["player"] as AudioStreamPlayer3D
	player.global_position = pos
	player.stream = stream
	player.volume_db = def.large_volume_db if is_large else def.small_volume_db
	var jitter: float = clampf(def.pitch_jitter, 0.0, 0.3)
	player.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter)
	player.play()
	chosen["is_large"] = is_large
	chosen["started_at"] = _clock
	return true


func clear_all() -> void:
	for i: int in range(_bursts.size() - 1, -1, -1):
		_free_burst(i)
	for entry: Dictionary in _spread_arcs:
		var node: Node = entry["node"] as Node
		if is_instance_valid(node):
			node.queue_free()
	_spread_arcs.clear()
	for id: int in _pip_flares.keys().duplicate():
		_remove_pip_flare(id)


func _ensure_voice_pool(max_voices: int) -> void:
	while _voice_pool.size() < max_voices:
		var p := AudioStreamPlayer3D.new()
		p.top_level = true
		p.unit_size = 12.0
		p.max_distance = 36.0
		add_child(p)
		_voice_pool.append({
			"player": p,
			"is_large": false,
			"started_at": -1.0,
		})


func _step_bursts(delta: float) -> void:
	for i: int in range(_bursts.size() - 1, -1, -1):
		var entry: Dictionary = _bursts[i]
		entry["age"] = float(entry["age"]) + delta
		var progress: float = float(entry["age"]) / maxf(float(entry["duration"]), 0.001)
		if progress >= 1.0:
			_free_burst(i)
			continue
		var mat: ShaderMaterial = entry["material"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("progress", progress)
		var ring: MeshInstance3D = entry["ring"] as MeshInstance3D
		if ring != null and is_instance_valid(ring):
			var ease_out: float = 1.0 - pow(1.0 - progress, 3.0)
			var r: float = maxf(0.2, float(entry["radius"]) * ease_out)
			ring.scale = Vector3(r, 0.15 * (1.0 - progress * 0.7), r)
			var ring_mat: StandardMaterial3D = entry["ring_mat"] as StandardMaterial3D
			if ring_mat != null:
				ring_mat.albedo_color.a = clampf(1.0 - progress * 1.15, 0.0, 1.0)


func _free_burst(index: int) -> void:
	var entry: Dictionary = _bursts[index]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	var ring: Node = entry["ring"] as Node
	if is_instance_valid(ring):
		ring.queue_free()
	_bursts.remove_at(index)


func _step_spread_arcs(delta: float) -> void:
	for i: int in range(_spread_arcs.size() - 1, -1, -1):
		var entry: Dictionary = _spread_arcs[i]
		entry["age"] = float(entry["age"]) + delta
		var progress: float = float(entry["age"]) / maxf(float(entry["duration"]), 0.001)
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		if progress >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_spread_arcs.remove_at(i)
			continue
		var mat: StandardMaterial3D = entry["material"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(1.0 - progress, 0.0, 1.0)
		var thickness: float = maxf(0.15, 1.0 - progress * 0.85)
		node.scale = Vector3(thickness, thickness, 1.0)


func _step_pip_flares(delta: float) -> void:
	var stale: Array[int] = []
	for id: int in _pip_flares.keys():
		var entry: Dictionary = _pip_flares[id]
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
		var phase: float = float(entry["phase"]) + delta * (7.0 + 3.0 * float(count))
		entry["phase"] = phase
		var pip_y: float = 2.15
		var pips_node: Node = enemy.get_node_or_null("StackPips")
		if pips_node is Node3D:
			pip_y = (pips_node as Node3D).position.y + 0.32
		var pulse: float = 0.85 + 0.25 * sin(phase)
		var size: float = (0.75 + 0.25 * float(count)) * pulse
		node.global_position = enemy.global_position + Vector3(0.0, pip_y + 0.06 * sin(phase * 0.7), 0.0)
		node.scale = Vector3(size, size * 1.25, size)
		node.rotation.y = phase * 0.8
	for id: int in stale:
		_remove_pip_flare(id)


func _remove_pip_flare(id: int) -> void:
	if not _pip_flares.has(id):
		return
	var entry: Dictionary = _pip_flares[id]
	var node: Node = entry["node"] as Node
	if is_instance_valid(node):
		node.queue_free()
	_pip_flares.erase(id)

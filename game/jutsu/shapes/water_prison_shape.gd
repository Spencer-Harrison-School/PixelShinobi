class_name WaterPrisonShape
extends JutsuShape
## Water jutsu: Water Prison (T-092, docs/design/01-combat-and-magic.md §7, combat-model.md §3).
## - Traps enemies in a tunable radius at the aim point for `prison_duration` (3.0 s) using
##   EnemyControl's TRAPPED state (weak full, elite x0.5 + immunity, boss immune).
## - Deals an initial JUTSU-class trapping hit (carrying attack_id so it triggers Chakra Flow
##   and applies Saturated) followed by continuous AFTER_EFFECT damage ticks (bosses take ticks
##   even though they resist the trap).
## - Might scales initial and tick damage; Reach scales the capture radius.
## - Visual spheres wobble when trapped enemies are struck, play muffled hit sounds, and burst
##   when the trap ends.

signal expired

const SPHERE_SHADER: Shader = preload("res://render/vfx/water_prison_sphere.gdshader")
const CAST_SFX: AudioStream = preload("res://audio/jutsu/water_prison_cast.wav")
const FORM_SFX: AudioStream = preload("res://audio/jutsu/water_prison_form.wav")
const MUFFLED_HIT_SFX: AudioStream = preload("res://audio/jutsu/water_prison_muffled_hit.wav")
const BURST_SFX: AudioStream = preload("res://audio/jutsu/water_prison_burst.wav")

@export var cast_distance: float = 3.2
@export var tick_interval: float = 0.5
@export var tick_damage: float = 4.0
@export var sphere_radius: float = 0.92
@export var lift_height: float = 1.25

var effective_radius: float = 2.6
var effective_damage: float = 8.0
var effective_tick_damage: float = 4.0
var prison_duration: float = 3.0
var hit_targets: Array[Node3D] = []
var age: float = 0.0
var ticks_delivered: int = 0

var _done: bool = false
var _tick_timer: float = 0.0
## enemy instance_id -> { "enemy": Node3D, "sphere": MeshInstance3D, "mat": ShaderMaterial,
##                        "wobble": float, "form": float, "trapped": bool, "last_hp": float }
var _spheres: Dictionary = {}
var _bursts: Array[Dictionary] = []
var _area_ring: MeshInstance3D
var _area_ring_mat: StandardMaterial3D
var _audio_cast: AudioStreamPlayer3D
var _audio_hit: AudioStreamPlayer3D


func _ready() -> void:
	if cast == null:
		return
	var r_scale: float = cast.range_scale()
	effective_radius = maxf(0.5, stats.size * r_scale)
	effective_damage = cast.scaled_damage(stats.damage)
	effective_tick_damage = cast.scaled_damage(tick_damage)
	prison_duration = maxf(0.25, stats.lifetime)

	var center: Vector3 = cast.origin + flat_aim() * (cast_distance * r_scale)
	center.y = cast.origin.y
	global_position = center

	_setup_audio()
	_build_area_ring()
	_play_sfx(_audio_cast, CAST_SFX, center, -3.0, 1.0)
	_capture_enemies()


func _setup_audio() -> void:
	_audio_cast = AudioStreamPlayer3D.new()
	_audio_cast.top_level = true
	_audio_cast.unit_size = 14.0
	_audio_cast.max_polyphony = 4
	add_child(_audio_cast)

	_audio_hit = AudioStreamPlayer3D.new()
	_audio_hit.top_level = true
	_audio_hit.unit_size = 14.0
	_audio_hit.max_polyphony = 4
	add_child(_audio_hit)


func _play_sfx(player: AudioStreamPlayer3D, stream: AudioStream, pos: Vector3, vol_db: float, pitch: float) -> void:
	if player == null or stream == null or not is_inside_tree():
		return
	player.global_position = pos
	player.stream = stream
	player.volume_db = vol_db
	player.pitch_scale = pitch
	player.play()


func _build_area_ring() -> void:
	_area_ring = MeshInstance3D.new()
	_area_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 20
	torus.ring_segments = 6
	_area_ring.mesh = torus
	_area_ring_mat = StandardMaterial3D.new()
	_area_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_area_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_area_ring_mat.albedo_color = Color(verbs.effect_color.r, verbs.effect_color.g, verbs.effect_color.b, 0.78)
	_area_ring_mat.emission_enabled = true
	_area_ring_mat.emission = verbs.effect_color
	_area_ring_mat.emission_energy_multiplier = 1.6
	_area_ring.material_override = _area_ring_mat
	add_child(_area_ring)
	_area_ring.position = Vector3(0.0, 0.08, 0.0)
	_area_ring.scale = Vector3(effective_radius, 0.14, effective_radius)


func _capture_enemies() -> void:
	var trapped_any: bool = false
	var enh_rules: EnhancementRules = _caster_enhancement_rules()
	for enemy: Node3D in enemies():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() > effective_radius:
			continue
		hit_targets.append(enemy)
		var statuses: Array[Dictionary] = [{
			StatusSet.ID: StatusSet.TRAPPED,
			StatusSet.DURATION: prison_duration,
		}]
		var hit: Dictionary = cast.make_hit(stats.damage, Vector3.ZERO, statuses, enemy.global_position + Vector3.UP * 0.9)
		if enh_rules != null:
			enh_rules.stamp_hit(hit)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", hit)
		if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"deliver_jutsu_feedback"):
			cast.caster.call(&"deliver_jutsu_feedback", enemy, enemy.global_position + Vector3.UP * 0.9, Vector3.UP, stats.damage, Hit.Reaction.STUN, true)
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var is_trapped: bool = _is_enemy_trapped(enemy)
		if is_trapped:
			trapped_any = true
		_attach_sphere(enemy, is_trapped)
	if trapped_any:
		_play_sfx(_audio_hit, FORM_SFX, global_position, -4.0, 1.0)


func _attach_sphere(enemy: Node3D, is_trapped: bool) -> void:
	var id: int = enemy.get_instance_id()
	var sphere := MeshInstance3D.new()
	sphere.top_level = true
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := SphereMesh.new()
	mesh.radius = sphere_radius if is_trapped else sphere_radius * 0.72
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	sphere.mesh = mesh

	var mat := ShaderMaterial.new()
	mat.shader = SPHERE_SHADER
	mat.render_priority = 8
	mat.set_shader_parameter("water_color", verbs.effect_color)
	mat.set_shader_parameter("deep_color", Color(0.06, 0.22, 0.48, 1.0))
	mat.set_shader_parameter("foam_color", Color(0.86, 0.97, 1.0, 1.0))
	mat.set_shader_parameter("wobble", 0.35)
	mat.set_shader_parameter("time_sec", 0.0)
	mat.set_shader_parameter("alpha_scale", 1.0 if is_trapped else 0.55)
	sphere.material_override = mat
	add_child(sphere)
	sphere.global_position = enemy.global_position + Vector3.UP * (lift_height if is_trapped else 0.8)
	sphere.scale = Vector3.ONE * 0.2

	var hp_val: float = float(enemy.get(&"health")) if enemy.get(&"health") != null else 0.0
	_spheres[id] = {
		"enemy": enemy,
		"sphere": sphere,
		"mat": mat,
		"wobble": 0.4,
		"form": 0.0,
		"trapped": is_trapped,
		"last_hp": hp_val,
	}

	if enemy.has_signal(&"health_changed"):
		enemy.connect(&"health_changed", func(cur: float, _max: float) -> void: _on_tracked_enemy_hit(id, cur))
	elif enemy.has_signal(&"hit_taken"):
		enemy.connect(&"hit_taken", func(_h: Dictionary) -> void: _on_tracked_enemy_hit(id, -1.0))


func _on_tracked_enemy_hit(id: int, new_hp: float) -> void:
	if not _spheres.has(id):
		return
	var entry: Dictionary = _spheres[id]
	if new_hp >= 0.0 and new_hp >= float(entry["last_hp"]):
		entry["last_hp"] = new_hp
		return
	if new_hp >= 0.0:
		entry["last_hp"] = new_hp
	entry["wobble"] = 1.0
	var enemy: Node3D = entry["enemy"] as Node3D
	if bool(entry["trapped"]) and is_instance_valid(enemy):
		_play_sfx(_audio_hit, MUFFLED_HIT_SFX, enemy.global_position, -5.0, randf_range(0.92, 1.08))


func _physics_process(delta: float) -> void:
	if _done:
		_step_bursts(delta)
		if _bursts.is_empty():
			queue_free()
		return

	age += delta
	_update_area_ring()
	_step_spheres(delta)
	_step_bursts(delta)

	_tick_timer += delta
	while _tick_timer >= maxf(0.05, tick_interval) and age <= prison_duration + 0.001:
		_tick_timer -= maxf(0.05, tick_interval)
		_deliver_damage_tick()

	if age >= prison_duration:
		_finish_prison()


func _deliver_damage_tick() -> void:
	var elem: Element.Kind = cast.nature.element if cast.nature != null else Element.Kind.WATER
	for id: int in _spheres.keys().duplicate():
		if not _spheres.has(id):
			continue
		var entry: Dictionary = _spheres[id]
		var enemy: Node3D = entry["enemy"] as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			_burst_sphere(id)
			continue
		# Continuous damage ticks are AFTER_EFFECTs: they deal damage without adding stacks
		# or triggering enhancement loops, and bosses still take them.
		var tick_hit: Dictionary = Hit.make(
			effective_tick_damage,
			Vector3.ZERO,
			[],
			cast.caster,
			elem,
			enemy.global_position + Vector3.UP * 0.9,
			Hit.HitClass.AFTER_EFFECT,
			0
		)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", tick_hit)
		if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"deliver_jutsu_feedback"):
			cast.caster.call(&"deliver_jutsu_feedback", enemy, enemy.global_position + Vector3.UP * 0.9, Vector3.UP, effective_tick_damage, Hit.Reaction.STUN, false)
		ticks_delivered += 1
		if _spheres.has(id):
			entry["wobble"] = maxf(float(entry["wobble"]), 0.35)


func _step_spheres(delta: float) -> void:
	var to_burst: Array[int] = []
	for id: int in _spheres.keys():
		var entry: Dictionary = _spheres[id]
		var enemy: Node3D = entry["enemy"] as Node3D
		var sphere: MeshInstance3D = entry["sphere"] as MeshInstance3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			to_burst.append(id)
			continue
		if bool(entry["trapped"]) and not _is_enemy_trapped(enemy):
			# Enemy broke free early (e.g. Elite x0.5 duration ended) -> burst its sphere now.
			to_burst.append(id)
			continue
		entry["form"] = minf(1.0, float(entry["form"]) + delta / 0.18)
		entry["wobble"] = maxf(0.0, float(entry["wobble"]) - delta * 2.6)
		var form_ease: float = 1.0 - pow(1.0 - float(entry["form"]), 3.0)
		var bob: float = 0.08 * sin(age * 4.5 + float(id % 7))
		var target_y: float = (lift_height + bob) if bool(entry["trapped"]) else 0.75
		sphere.global_position = enemy.global_position + Vector3(0.0, target_y, 0.0)
		var wobble_s: float = 1.0 + 0.08 * float(entry["wobble"]) * sin(age * 32.0)
		sphere.scale = Vector3(form_ease * wobble_s, form_ease / maxf(wobble_s, 0.8), form_ease * wobble_s)
		var mat: ShaderMaterial = entry["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("wobble", float(entry["wobble"]))
			mat.set_shader_parameter("time_sec", age)
	for id: int in to_burst:
		_burst_sphere(id)


func _burst_sphere(id: int) -> void:
	if not _spheres.has(id):
		return
	var entry: Dictionary = _spheres[id]
	var sphere: MeshInstance3D = entry["sphere"] as MeshInstance3D
	var burst_pos: Vector3 = sphere.global_position if is_instance_valid(sphere) else global_position
	if is_instance_valid(sphere):
		sphere.queue_free()
	_spheres.erase(id)
	_spawn_burst_ring(burst_pos)
	_play_sfx(_audio_cast, BURST_SFX, burst_pos, -3.5, randf_range(0.92, 1.08))


func _spawn_burst_ring(pos: Vector3) -> void:
	if not is_inside_tree():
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
	mat.albedo_color = Color(0.84, 0.96, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = verbs.effect_color
	mat.emission_energy_multiplier = 2.0
	ring.material_override = mat
	add_child(ring)
	ring.global_position = pos
	ring.scale = Vector3(0.4, 0.2, 0.4)
	_bursts.append({
		"node": ring,
		"mat": mat,
		"age": 0.0,
		"duration": 0.24,
	})


func _step_bursts(delta: float) -> void:
	for i: int in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b["age"] = float(b["age"]) + delta
		var t: float = float(b["age"]) / maxf(float(b["duration"]), 0.001)
		var node: MeshInstance3D = b["node"] as MeshInstance3D
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_bursts.remove_at(i)
			continue
		var r: float = lerpf(0.45, 1.75, 1.0 - pow(1.0 - t, 2.0))
		node.scale = Vector3(r, 0.18 * (1.0 - t * 0.7), r)
		var mat: StandardMaterial3D = b["mat"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(1.0 - t, 0.0, 1.0)


func _update_area_ring() -> void:
	if _area_ring == null or not is_instance_valid(_area_ring):
		return
	var fade: float = clampf(1.0 - (age / 0.55), 0.0, 1.0)
	if fade <= 0.0:
		_area_ring.visible = false
	else:
		_area_ring.visible = true
		if _area_ring_mat != null:
			_area_ring_mat.albedo_color.a = 0.78 * fade


func _finish_prison() -> void:
	if _done:
		return
	_done = true
	for id: int in _spheres.keys().duplicate():
		_burst_sphere(id)
	if _area_ring != null and is_instance_valid(_area_ring):
		_area_ring.visible = false
	expired.emit()
	if _bursts.is_empty():
		queue_free()


func _is_enemy_trapped(enemy: Node) -> bool:
	var ctrl_var: Variant = enemy.get(&"control")
	if ctrl_var is EnemyControl:
		return (ctrl_var as EnemyControl).is_trapped()
	return false


func _caster_enhancement_rules() -> EnhancementRules:
	if cast == null or cast.caster == null or not is_instance_valid(cast.caster):
		return null
	var rules_var: Variant = cast.caster.get(&"enhancement_rules")
	if rules_var is EnhancementRules:
		return rules_var as EnhancementRules
	return null

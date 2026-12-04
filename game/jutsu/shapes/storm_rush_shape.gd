class_name StormRushShape
extends JutsuShape
## Lightning jutsu: Storm Rush (T-093, docs/design/01-combat-and-magic.md §7, combat-model.md §5).
## - Uses the RUSH state: invulnerable, uncancellable, requires at least one enemy in range.
## - Zips through up to `max_targets` (6) enemies using nearest-unvisited-neighbor chaining.
## - Holds a crisp alternating strike pose for `contact_hold` (~2-3 frames) on each contact,
##   delivering a low-damage JUTSU hit (stamped with Overcharge if active).
## - Schedules a violet lightning aftershock (AFTER_EFFECT) on each struck enemy that stuns
##   for `aftershock_stun_duration` (3.0 s) through EnemyControl.
## - Ends where the last enemy was. Might scales damage; Reach scales jump range.

signal expired

const BOLT_SHADER: Shader = preload("res://render/vfx/overcharge_strike.gdshader")
const ZIP_SFX: AudioStream = preload("res://audio/jutsu/storm_rush_zip.wav")
const CONTACT_SFX: AudioStream = preload("res://audio/jutsu/storm_rush_contact.wav")
const AFTERSHOCK_SFX: AudioStream = preload("res://audio/jutsu/storm_rush_aftershock.wav")

@export var hop_duration: float = 0.08
@export var contact_hold: float = 0.045
@export var max_targets: int = 6
@export var aftershock_delay: float = 0.14
@export var aftershock_damage: float = 4.0
@export var aftershock_stun_duration: float = 3.0
@export var pitch_step_per_hit: float = 0.09

var effective_range: float = 8.0
var effective_damage: float = 6.0
var effective_aftershock_damage: float = 4.0
var targets: Array[Node3D] = []
var hit_targets: Array[Node3D] = []
var aftershocks_fired: int = 0
var _current_index: int = 0
var _hop_elapsed: float = 0.0
var _hold_remaining: float = 0.0
var _hop_start: Vector3 = Vector3.ZERO
var _done: bool = false
var _rush_ended: bool = false

var _pending_aftershocks: Array[Dictionary] = []
var _trails: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _stun_rings: Array[Dictionary] = []
var _audio_zip: AudioStreamPlayer3D
var _audio_hit: AudioStreamPlayer3D
var _audio_shock: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


## Nearest-unvisited-neighbor chain: starts from the nearest living enemy within `max_range`
## of `origin`, then repeatedly picks the nearest unvisited living enemy within `max_range`
## of the current target, up to `limit` enemies.
static func find_targets(origin: Vector3, max_range: float, tree: SceneTree, limit: int = 6) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if tree == null or not is_finite(max_range) or max_range <= 0.0 or limit <= 0:
		return found
	var pool: Array[Node3D] = []
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		if not node is Node3D or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node is Grunt and (node as Grunt).state == Grunt.State.DEAD:
			continue
		pool.append(node as Node3D)

	var anchor: Vector3 = origin
	var range_sq: float = max_range * max_range
	while found.size() < limit and not pool.is_empty():
		var best_idx: int = -1
		var best_dist_sq: float = INF
		for i: int in range(pool.size()):
			var candidate: Node3D = pool[i]
			var dx: float = candidate.global_position.x - anchor.x
			var dz: float = candidate.global_position.z - anchor.z
			var d_sq: float = dx * dx + dz * dz
			if d_sq <= range_sq and d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_idx = i
		if best_idx < 0:
			break
		var chosen: Node3D = pool[best_idx]
		pool.remove_at(best_idx)
		found.append(chosen)
		anchor = chosen.global_position
	return found


func _ready() -> void:
	_rng.randomize()
	if cast == null:
		return
	var base_range: float = cast.jutsu.rush_range if cast.jutsu != null else stats.size
	effective_range = maxf(0.5, base_range * cast.range_scale())
	effective_damage = cast.scaled_damage(stats.damage)
	effective_aftershock_damage = cast.scaled_damage(aftershock_damage)
	var origin: Vector3 = cast.caster.global_position if is_instance_valid(cast.caster) else cast.origin
	targets = find_targets(origin, effective_range, get_tree(), max_targets)
	_hop_start = origin
	global_position = origin
	_setup_audio()
	if targets.is_empty():
		_end_caster_rush()
		_finish_cleanup()
	else:
		_play_sfx(_audio_zip, ZIP_SFX, origin, -4.0, 1.0)


func _setup_audio() -> void:
	_audio_zip = AudioStreamPlayer3D.new()
	_audio_zip.top_level = true
	_audio_zip.unit_size = 14.0
	_audio_zip.max_polyphony = 4
	add_child(_audio_zip)

	_audio_hit = AudioStreamPlayer3D.new()
	_audio_hit.top_level = true
	_audio_hit.unit_size = 14.0
	_audio_hit.max_polyphony = 4
	add_child(_audio_hit)

	_audio_shock = AudioStreamPlayer3D.new()
	_audio_shock.top_level = true
	_audio_shock.unit_size = 14.0
	_audio_shock.max_polyphony = 4
	add_child(_audio_shock)


func _play_sfx(player: AudioStreamPlayer3D, stream: AudioStream, pos: Vector3, vol_db: float, pitch: float) -> void:
	if player == null or stream == null or not is_inside_tree():
		return
	player.global_position = pos
	player.stream = stream
	player.volume_db = vol_db
	player.pitch_scale = clampf(pitch, 0.5, 2.2)
	player.play()


func _physics_process(delta: float) -> void:
	_step_aftershocks(delta)
	_step_trails(delta)
	_step_bolts(delta)
	_step_stun_rings(delta)

	if _done:
		if _pending_aftershocks.is_empty() and _trails.is_empty() and _bolts.is_empty() and _stun_rings.is_empty():
			queue_free()
		return

	if cast == null or not is_instance_valid(cast.caster):
		_end_caster_rush()
		_finish_cleanup()
		return

	# Contact strike pose hold (~2-3 frames per hit so it reads as a sequence of strikes).
	if _hold_remaining > 0.0:
		_hold_remaining -= delta
		if _hold_remaining <= 0.0:
			_advance_to_next_target()
		return

	while _current_index < targets.size() and (not is_instance_valid(targets[_current_index]) or targets[_current_index].is_queued_for_deletion()):
		_current_index += 1
	if _current_index >= targets.size():
		_end_caster_rush()
		_finish_cleanup()
		return

	var target: Node3D = targets[_current_index]
	_hop_elapsed += delta
	var t: float = clampf(_hop_elapsed / maxf(0.01, hop_duration), 0.0, 1.0)
	var goal: Vector3 = Vector3(target.global_position.x, _hop_start.y, target.global_position.z)
	var pos: Vector3 = _hop_start.lerp(goal, t)
	var dir: Vector3 = goal - _hop_start
	dir.y = 0.0
	var facing_dir: Vector3 = dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if cast.caster.has_method(&"set_rush_position"):
		cast.caster.call(&"set_rush_position", pos, facing_dir)
	else:
		cast.caster.global_position = pos
	global_position = pos

	if t >= 1.0:
		_on_contact(target, pos)


func _on_contact(target: Node3D, pos: Vector3) -> void:
	var hit_idx: int = hit_targets.size()
	var pitch: float = 1.0 + pitch_step_per_hit * float(hit_idx)
	_spawn_trail(_hop_start, pos)
	_play_sfx(_audio_hit, CONTACT_SFX, pos, -3.5, pitch)

	# Snap into an alternating hand-authored strike pose for the contact hold frames.
	var anim_var: Variant = cast.caster.get(&"animator") if is_instance_valid(cast.caster) else null
	if anim_var != null and (anim_var as Object).has_method(&"play_rush_strike"):
		(anim_var as Object).call(&"play_rush_strike", hit_idx)

	if not hit_targets.has(target):
		hit_targets.append(target)
		var enh_rules: EnhancementRules = _caster_enhancement_rules()
		var hit: Dictionary = cast.make_hit(stats.damage, Vector3.ZERO, [], target.global_position + Vector3.UP * 0.9)
		if enh_rules != null:
			enh_rules.stamp_hit(hit)
		if target.has_method(&"take_hit"):
			target.call(&"take_hit", hit)
		if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"deliver_jutsu_feedback"):
			var dir: Vector3 = (pos - _hop_start).normalized() if pos.distance_squared_to(_hop_start) > 0.0001 else Vector3.FORWARD
			cast.caster.call(&"deliver_jutsu_feedback", target, target.global_position + Vector3.UP * 0.9, dir, stats.damage, Hit.Reaction.STUN, false)
		_pending_aftershocks.append({
			"enemy": target,
			"delay": aftershock_delay,
			"pitch": pitch,
		})

	_hop_start = pos
	_hop_elapsed = 0.0
	_hold_remaining = contact_hold


func _advance_to_next_target() -> void:
	_current_index += 1
	while _current_index < targets.size() and (not is_instance_valid(targets[_current_index]) or targets[_current_index].is_queued_for_deletion()):
		_current_index += 1
	if _current_index >= targets.size():
		_end_caster_rush()
		_finish_cleanup()
	else:
		var pitch: float = 1.0 + pitch_step_per_hit * float(_current_index)
		_play_sfx(_audio_zip, ZIP_SFX, _hop_start, -4.0, pitch)


func _end_caster_rush() -> void:
	if _rush_ended:
		return
	_rush_ended = true
	if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"end_rush"):
		cast.caster.call(&"end_rush", self)


func _finish_cleanup() -> void:
	if _done:
		return
	_done = true
	expired.emit()
	if _pending_aftershocks.is_empty() and _trails.is_empty() and _bolts.is_empty() and _stun_rings.is_empty():
		queue_free()


func _step_aftershocks(delta: float) -> void:
	var elem: Element.Kind = cast.nature.element if cast != null and cast.nature != null else Element.Kind.LIGHTNING
	for i: int in range(_pending_aftershocks.size() - 1, -1, -1):
		var entry: Dictionary = _pending_aftershocks[i]
		entry["delay"] = float(entry["delay"]) - delta
		if float(entry["delay"]) > 0.0:
			continue
		_pending_aftershocks.remove_at(i)
		var enemy: Node3D = entry["enemy"] as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var pos: Vector3 = enemy.global_position
		var statuses: Array[Dictionary] = [{
			StatusSet.ID: StatusSet.STUNNED,
			StatusSet.DURATION: aftershock_stun_duration,
		}]
		# Aftershock is an AFTER_EFFECT: stuns through EnemyControl without adding stacks.
		var shock_hit: Dictionary = Hit.make(
			effective_aftershock_damage,
			Vector3.ZERO,
			statuses,
			cast.caster if cast != null else null,
			elem,
			pos + Vector3.UP * 0.9,
			Hit.HitClass.AFTER_EFFECT,
			0
		)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", shock_hit)
		if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"deliver_jutsu_feedback"):
			cast.caster.call(&"deliver_jutsu_feedback", enemy, pos + Vector3.UP * 0.9, Vector3.DOWN, effective_aftershock_damage, Hit.Reaction.STAGGER, false)
		aftershocks_fired += 1
		_spawn_bolt(pos)
		_play_sfx(_audio_shock, AFTERSHOCK_SFX, pos, -2.5, float(entry["pitch"]))
		var ctrl_var: Variant = enemy.get(&"control")
		if ctrl_var is EnemyControl and (ctrl_var as EnemyControl).is_stunned():
			_spawn_stun_ring(enemy, (ctrl_var as EnemyControl).stun_remaining)


func _spark_color() -> Color:
	return verbs.effect_color if verbs != null else Color(0.70980392, 0.54901961, 1.0, 1.0)


func _spawn_trail(from_pos: Vector3, to_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var start: Vector3 = from_pos + Vector3.UP * 0.95
	var end: Vector3 = to_pos + Vector3.UP * 0.95
	var length: float = start.distance_to(end)
	if length < 0.05:
		return
	var beam := MeshInstance3D.new()
	beam.top_level = true
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.22, length)
	beam.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 0.9, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = _spark_color()
	mat.emission_energy_multiplier = 2.6
	beam.material_override = mat
	add_child(beam)
	beam.global_position = start.lerp(end, 0.5)
	beam.look_at(end, Vector3.UP)
	_trails.append({
		"node": beam,
		"mat": mat,
		"age": 0.0,
		"duration": 0.28,
	})


func _spawn_bolt(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var mat := ShaderMaterial.new()
	mat.shader = BOLT_SHADER
	var feedback: CombatFeedbackProfile = (cast.caster as PlayerController).feedback_profile if cast != null and cast.caster is PlayerController else preload("res://render/default_combat_feedback_profile.tres")
	feedback.apply_ink_style(mat)
	mat.render_priority = 12
	mat.set_shader_parameter("spark_color", _spark_color())
	mat.set_shader_parameter("core_color", Color(0.96, 0.92, 1.0, 1.0))
	mat.set_shader_parameter("dark_color", Color(0.16, 0.07, 0.28, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("seed", _rng.randf() * 100.0)
	mat.set_shader_parameter("emission_boost", 2.2)

	var bolt := MeshInstance3D.new()
	bolt.top_level = true
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 4.0)
	bolt.mesh = quad
	bolt.material_override = mat
	add_child(bolt)
	bolt.global_position = pos + Vector3.UP * 2.0
	_bolts.append({
		"node": bolt,
		"mat": mat,
		"age": 0.0,
		"duration": 0.28,
	})


func _spawn_stun_ring(enemy: Node3D, duration: float) -> void:
	if not is_inside_tree() or duration <= 0.0:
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
	mat.emission = _spark_color()
	mat.emission_energy_multiplier = 2.2
	ring.material_override = mat
	add_child(ring)
	_stun_rings.append({
		"node": ring,
		"enemy": enemy,
		"remaining": duration,
		"phase": 0.0,
	})


func _step_trails(delta: float) -> void:
	for i: int in range(_trails.size() - 1, -1, -1):
		var tr: Dictionary = _trails[i]
		tr["age"] = float(tr["age"]) + delta
		var t: float = float(tr["age"]) / maxf(float(tr["duration"]), 0.001)
		var node: MeshInstance3D = tr["node"] as MeshInstance3D
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_trails.remove_at(i)
			continue
		var mat: StandardMaterial3D = tr["mat"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(1.0 - t, 0.0, 1.0)
		var w: float = maxf(0.12, 1.0 - t * 0.85)
		node.scale = Vector3(w, w, 1.0)


func _step_bolts(delta: float) -> void:
	for i: int in range(_bolts.size() - 1, -1, -1):
		var b: Dictionary = _bolts[i]
		b["age"] = float(b["age"]) + delta
		var t: float = float(b["age"]) / maxf(float(b["duration"]), 0.001)
		var node: Node = b["node"] as Node
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_bolts.remove_at(i)
			continue
		var mat: ShaderMaterial = b["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("progress", t)


func _step_stun_rings(delta: float) -> void:
	for i: int in range(_stun_rings.size() - 1, -1, -1):
		var s: Dictionary = _stun_rings[i]
		s["remaining"] = float(s["remaining"]) - delta
		var enemy: Node3D = s["enemy"] as Node3D
		var node: MeshInstance3D = s["node"] as MeshInstance3D
		if float(s["remaining"]) <= 0.0 or enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			if is_instance_valid(node):
				node.queue_free()
			_stun_rings.remove_at(i)
			continue
		var ctrl_var: Variant = enemy.get(&"control")
		if ctrl_var is EnemyControl and not (ctrl_var as EnemyControl).is_stunned():
			if is_instance_valid(node):
				node.queue_free()
			_stun_rings.remove_at(i)
			continue
		s["phase"] = float(s["phase"]) + delta * 8.0
		var p: float = float(s["phase"])
		node.global_position = enemy.global_position + Vector3(0.0, 1.95 + 0.05 * sin(p), 0.0)
		node.rotation = Vector3(0.22 * sin(p * 0.7), p, 0.22 * cos(p * 0.7))


func _caster_enhancement_rules() -> EnhancementRules:
	if cast == null or cast.caster == null or not is_instance_valid(cast.caster):
		return null
	var rules_var: Variant = cast.caster.get(&"enhancement_rules")
	if rules_var is EnhancementRules:
		return rules_var as EnhancementRules
	return null

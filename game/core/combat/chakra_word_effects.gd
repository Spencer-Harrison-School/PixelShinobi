class_name ChakraWordEffects
extends RefCounted
## Executes the nature-bound Chakra Word buff effects when melee strikes or jutsu connect (T-072):
## - Fire (Ember): big AoE blast damage + burn around the impact point.
## - Water (Tide): morphing water blob->cylinder cleave (WaterCleaveVFX) + heals caster for damage dealt.
## - Lightning (Spark): speed boost (read from ChakraWordState) + chaining lightning arcs on hit.
## - Earth (Stone): durability/poise (read from ChakraWordState) + heavy bonus knockback + shockwave.
## - Wind (Gale): rapid-hitting wind gust vortex applying stacking BLEEDING status.


static func on_attack_hit(state: ChakraWordState, base_damage: float, primary_target: Node3D,
		hit_pos: Vector3, direction: Vector3, caster: Node3D, world_parent: Node) -> Dictionary:
	var summary: Dictionary = {
		"triggered": false,
		"extra_targets": 0,
		"healed": 0.0,
	}
	if state == null or not state.is_active():
		return summary
	var word: ChakraWordDef = state.active_word
	var nature: Nature = state.nature
	var scale: float = state.power_scale()
	var flat_dir: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.FORWARD
	else:
		flat_dir = flat_dir.normalized()

	var enemies: Array[Node3D] = _collect_enemies(caster, primary_target)
	match word.buff_kind:
		ChakraWordDef.BuffKind.FIRE_AOE_IMPACT:
			summary = _apply_fire_aoe(word, nature, scale, state.empowered, hit_pos, flat_dir, caster, world_parent, enemies)
		ChakraWordDef.BuffKind.WATER_CLEAVE_HEAL:
			summary = _apply_water_cleave(word, nature, scale, state.empowered, base_damage, hit_pos, flat_dir, caster, world_parent, enemies)
		ChakraWordDef.BuffKind.LIGHTNING_SPEED_ARC:
			summary = _apply_lightning_arc(word, nature, scale, state.empowered, base_damage, primary_target, hit_pos, caster, world_parent, enemies)
		ChakraWordDef.BuffKind.EARTH_DURABILITY_KNOCKBACK:
			summary = _apply_earth_knockback(word, nature, scale, primary_target, hit_pos, flat_dir, caster, world_parent)
		ChakraWordDef.BuffKind.WIND_GUST_BLEED:
			summary = _apply_wind_gust(word, nature, scale, state.empowered, primary_target, hit_pos, caster, world_parent)
	return summary


static func _apply_fire_aoe(word: ChakraWordDef, nature: Nature, scale: float, empowered: bool,
		hit_pos: Vector3, _dir: Vector3, caster: Node3D, world_parent: Node, enemies: Array[Node3D]) -> Dictionary:
	var radius: float = word.aoe_radius * (1.25 if empowered else 1.0)
	var dmg: float = word.aoe_damage * scale
	var burn_dps: float = word.aoe_burn_dps * scale
	var hits: int = 0
	for enemy: Node3D in enemies:
		var offset: Vector3 = enemy.global_position - hit_pos
		offset.y = 0.0
		if offset.length() > radius:
			continue
		var push_dir: Vector3 = offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
		var statuses: Array[Dictionary] = []
		if burn_dps > 0.0 and word.aoe_burn_duration > 0.0:
			statuses.append(StatusSet.burning(word.aoe_burn_duration, burn_dps))
		var h: Dictionary = Hit.make(dmg, push_dir * 3.5, statuses, caster, nature.element, enemy.global_position, Hit.HitClass.AFTER_EFFECT)
		enemy.call("take_hit", h)
		hits += 1
	if world_parent != null:
		_spawn_expanding_ring(world_parent, Vector3(hit_pos.x, hit_pos.y, hit_pos.z), radius, nature.effect_color, 0.34, true)
	return {"triggered": true, "extra_targets": hits, "healed": 0.0}


static func _apply_water_cleave(word: ChakraWordDef, nature: Nature, scale: float, empowered: bool,
		base_damage: float, hit_pos: Vector3, dir: Vector3, caster: Node3D, world_parent: Node, enemies: Array[Node3D]) -> Dictionary:
	var origin: Vector3 = caster.global_position + Vector3.UP * 0.9 if caster != null else hit_pos
	var length: float = word.cleave_length * (1.22 if empowered else 1.0)
	var radius: float = word.cleave_radius * (1.2 if empowered else 1.0)
	var cleave_damage: float = maxf(6.0, base_damage * word.cleave_damage_ratio) * scale
	var total_dealt: float = 0.0
	var hits: int = 0

	for enemy: Node3D in enemies:
		var rel: Vector3 = enemy.global_position - origin
		rel.y = 0.0
		var forward_proj: float = rel.dot(dir)
		if forward_proj < -0.35 or forward_proj > length + radius * 0.5:
			continue
		var lateral: Vector3 = rel - dir * clampf(forward_proj, 0.0, length)
		if lateral.length() > radius:
			continue
		var statuses: Array[Dictionary] = [StatusSet.soaked(3.5)]
		var h: Dictionary = Hit.make(cleave_damage, dir * 4.0, statuses, caster, nature.element, enemy.global_position, Hit.HitClass.AFTER_EFFECT)
		enemy.call("take_hit", h)
		total_dealt += cleave_damage
		hits += 1

	var healed: float = 0.0
	if total_dealt > 0.0 and caster != null and caster.has_method(&"heal"):
		var heal_amount: float = total_dealt * word.heal_per_damage * (1.25 if empowered else 1.0)
		healed = float(caster.call(&"heal", heal_amount))

	if world_parent != null:
		WaterCleaveVFX.spawn(world_parent, origin, dir, length, radius, nature.effect_color, empowered, caster)
	return {"triggered": true, "extra_targets": hits, "healed": healed}


static func _apply_lightning_arc(word: ChakraWordDef, nature: Nature, scale: float, empowered: bool,
		base_damage: float, primary_target: Node3D, hit_pos: Vector3, caster: Node3D, world_parent: Node, enemies: Array[Node3D]) -> Dictionary:
	var max_hops: int = word.arc_max_targets + (1 if empowered else 0)
	var radius: float = word.arc_radius * (1.2 if empowered else 1.0)
	var arc_damage: float = maxf(5.0, base_damage * word.arc_damage_ratio) * scale
	var visited: Dictionary[int, bool] = {}
	if primary_target != null:
		visited[primary_target.get_instance_id()] = true
	var from_pos: Vector3 = primary_target.global_position + Vector3.UP * 0.9 if primary_target != null else hit_pos
	var hits: int = 0

	for _hop: int in range(max_hops):
		var best: Node3D = null
		var best_d2: float = radius * radius
		for enemy: Node3D in enemies:
			var eid: int = enemy.get_instance_id()
			if visited.has(eid):
				continue
			var d2: float = from_pos.distance_squared_to(enemy.global_position + Vector3.UP * 0.9)
			if d2 <= best_d2:
				best_d2 = d2
				best = enemy
		if best == null:
			break
		visited[best.get_instance_id()] = true
		var to_pos: Vector3 = best.global_position + Vector3.UP * 0.9
		var statuses: Array[Dictionary] = [StatusSet.stunned(0.28 if empowered else 0.18)]
		var h: Dictionary = Hit.make(arc_damage, Vector3.ZERO, statuses, caster, nature.element, to_pos, Hit.HitClass.AFTER_EFFECT)
		best.call("take_hit", h)
		if world_parent != null:
			_spawn_lightning_arc_vfx(world_parent, from_pos, to_pos, nature.effect_color)
		from_pos = to_pos
		hits += 1

	return {"triggered": true, "extra_targets": hits, "healed": 0.0}


static func _apply_earth_knockback(word: ChakraWordDef, nature: Nature, scale: float,
		primary_target: Node3D, hit_pos: Vector3, dir: Vector3, caster: Node3D, world_parent: Node) -> Dictionary:
	var bonus_kb: float = word.knockback_bonus * scale
	var hits: int = 0
	if primary_target != null and primary_target.has_method("take_hit"):
		var h: Dictionary = Hit.make(0.0, dir * bonus_kb, [], caster, nature.element, hit_pos, Hit.HitClass.AFTER_EFFECT)
		primary_target.call("take_hit", h)
		hits = 1
	if world_parent != null:
		_spawn_expanding_ring(world_parent, Vector3(hit_pos.x, 0.12, hit_pos.z), 1.75, nature.effect_color, 0.28, false)
	return {"triggered": true, "extra_targets": hits, "healed": 0.0}


static func _apply_wind_gust(word: ChakraWordDef, nature: Nature, scale: float, empowered: bool,
		primary_target: Node3D, hit_pos: Vector3, caster: Node3D, world_parent: Node) -> Dictionary:
	var total_ticks: int = word.gust_hits + (2 if empowered else 0)
	var tick_dmg: float = word.gust_damage * scale
	var bleed_dps: float = word.bleed_dps_per_stack * scale
	var radius: float = word.gust_radius * (1.2 if empowered else 1.0)
	var center: Vector3 = primary_target.global_position if primary_target != null else hit_pos

	# Apply the first rapid bleed gust immediately so instant hits feel crisp and unit tests can verify without waiting.
	var first_hits: int = _deliver_gust_tick(center, radius, tick_dmg, bleed_dps, word.bleed_duration, word.bleed_max_stacks, nature.element, caster, primary_target)

	if world_parent != null and total_ticks > 1:
		var gust := WindGustVFX.new()
		gust.setup(center, radius, total_ticks - 1, word.gust_tick_interval, tick_dmg, bleed_dps,
			word.bleed_duration, word.bleed_max_stacks, nature.element, nature.effect_color, caster)
		world_parent.add_child(gust)
	return {"triggered": true, "extra_targets": first_hits, "healed": 0.0}


static func _deliver_gust_tick(center: Vector3, radius: float, damage: float, bleed_dps: float,
		bleed_duration: float, bleed_max_stacks: int, element: Element.Kind, caster: Node3D, fallback_target: Node3D = null) -> int:
	var enemies: Array[Node3D] = _collect_enemies(caster, fallback_target)
	var hits: int = 0
	for enemy: Node3D in enemies:
		var offset: Vector3 = enemy.global_position - center
		offset.y = 0.0
		if offset.length() > radius:
			continue
		var bleed: Dictionary = StatusSet.bleeding(bleed_duration, bleed_dps, bleed_max_stacks, 1)
		var h: Dictionary = Hit.make(damage, Vector3.ZERO, [bleed], caster, element, enemy.global_position, Hit.HitClass.AFTER_EFFECT)
		enemy.call("take_hit", h)
		hits += 1
	return hits


static func _collect_enemies(caster: Node3D, primary_target: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var tree: SceneTree = null
	if caster != null and caster.is_inside_tree():
		tree = caster.get_tree()
	elif primary_target != null and primary_target.is_inside_tree():
		tree = primary_target.get_tree()
	if tree != null:
		for n: Node in tree.get_nodes_in_group(&"enemies"):
			if n is Node3D and not n.is_queued_for_deletion() and n.has_method("take_hit"):
				out.append(n as Node3D)
	if primary_target != null and not primary_target.is_queued_for_deletion() and primary_target.has_method("take_hit"):
		if not out.has(primary_target):
			out.append(primary_target)
	return out


static func _spawn_expanding_ring(parent: Node, pos: Vector3, max_radius: float, color: Color,
		duration: float, dome: bool) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos

	var mesh_inst := MeshInstance3D.new()
	if dome:
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 0.7
		sphere.radial_segments = 16
		sphere.rings = 8
		mesh_inst.mesh = sphere
	else:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72
		torus.outer_radius = 0.98
		torus.rings = 16
		torus.ring_segments = 6
		mesh_inst.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.78)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.6
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)

	root.scale = Vector3.ONE * 0.25
	var tween: Tween = root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3(max_radius, max_radius * (0.55 if dome else 0.35), max_radius), duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(root.queue_free)


static func _spawn_lightning_arc_vfx(parent: Node, from_pos: Vector3, to_pos: Vector3, color: Color) -> void:
	var mesh_inst := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color.lightened(0.45)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_inst.material_override = mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var segments: int = 7
	var delta_v: Vector3 = to_pos - from_pos
	var perp: Vector3 = delta_v.cross(Vector3.UP)
	if perp.length_squared() < 0.0001:
		perp = Vector3.RIGHT
	else:
		perp = perp.normalized()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i: int in range(segments + 1):
		var frac: float = float(i) / float(segments)
		var pt: Vector3 = from_pos.lerp(to_pos, frac)
		if i > 0 and i < segments:
			var jitter: float = (0.28 if i % 2 == 0 else -0.28) * sin(frac * PI)
			pt += perp * jitter + Vector3.UP * (0.14 if i % 3 == 0 else -0.08)
		im.surface_add_vertex(pt)
	im.surface_end()
	mesh_inst.mesh = im
	parent.add_child(mesh_inst)

	var tween: Tween = mesh_inst.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tween.tween_callback(mesh_inst.queue_free)


class WindGustVFX:
	extends Node3D
	var _center: Vector3
	var _radius: float = 2.0
	var _remaining_ticks: int = 0
	var _interval: float = 0.14
	var _timer: float = 0.0
	var _damage: float = 3.5
	var _bleed_dps: float = 2.5
	var _bleed_duration: float = 4.5
	var _bleed_max_stacks: int = 6
	var _element: Element.Kind = Element.Kind.GALE
	var _color: Color = Color(0.47, 0.94, 0.72, 1.0)
	var _caster: Node3D
	var _ring: MeshInstance3D

	func setup(p_center: Vector3, p_radius: float, p_ticks: int, p_interval: float,
			p_damage: float, p_bleed_dps: float, p_bleed_duration: float, p_bleed_max_stacks: int,
			p_element: Element.Kind, p_color: Color, p_caster: Node3D) -> void:
		_center = p_center
		_radius = p_radius
		_remaining_ticks = p_ticks
		_interval = maxf(0.05, p_interval)
		_timer = _interval
		_damage = p_damage
		_bleed_dps = p_bleed_dps
		_bleed_duration = p_bleed_duration
		_bleed_max_stacks = p_bleed_max_stacks
		_element = p_element
		_color = p_color
		_caster = p_caster

	func _ready() -> void:
		global_position = Vector3(_center.x, _center.y + 0.5, _center.z)
		_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = _radius * 0.62
		torus.outer_radius = _radius * 0.88
		torus.rings = 16
		torus.ring_segments = 6
		_ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(_color.r, _color.g, _color.b, 0.65)
		mat.emission_enabled = true
		mat.emission = _color
		mat.emission_energy_multiplier = 2.0
		_ring.material_override = mat
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)

	func _physics_process(delta: float) -> void:
		if _ring != null:
			_ring.rotate_y(delta * 16.0)
		_timer -= delta
		if _timer > 0.0:
			return
		_timer += _interval
		if _remaining_ticks <= 0:
			queue_free()
			return
		_remaining_ticks -= 1
		ChakraWordEffects._deliver_gust_tick(_center, _radius, _damage, _bleed_dps,
			_bleed_duration, _bleed_max_stacks, _element, _caster)
		if _remaining_ticks <= 0:
			queue_free()

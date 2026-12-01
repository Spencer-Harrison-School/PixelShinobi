class_name EnhancementTransformation
extends Node3D
## Changes only materials on the existing rig. Smoke follows the player so movement cannot
## outrun the concealment. No timers/callbacks survive a reset or a newer state request.
@export var profile: TransformationProfile = preload("res://render/vfx/default_transformation_profile.tres")
var _player: PlayerController
var _target: Nature
var _requested: Nature
var _age: float = -1.0
var _swapped: bool = false
var _puffs: Array[MeshInstance3D] = []
var _cover_scale: Vector3
var _cover_center: Vector3
var _material: ShaderMaterial
var transformation_count: int = 0

func setup(player: PlayerController) -> void:
	_player = player
	_player.chakra_word.changed.connect(_on_word_changed)
	reset()

func reset() -> void:
	_clear_smoke()
	_age = -1.0
	_target = _desired()
	_requested = _target
	_apply_appearance(_target)

func _desired() -> Nature:
	if _player != null and _player.state != PlayerController.State.DEAD and _player.chakra_word.is_active():
		return _player.chakra_word.nature
	return profile.baseline

func _on_word_changed(_word: ChakraWordDef, _empowered: bool, _remaining: float, _duration: float) -> void:
	var desired: Nature = _desired()
	if desired == _requested:
		return
	_requested = desired
	_target = desired
	_clear_smoke()
	_age = 0.0
	_swapped = false
	transformation_count += 1
	_build_smoke()

func _process(delta: float) -> void:
	if _player == null:
		return
	if _player.state == PlayerController.State.DEAD:
		if _age >= 0.0 or _requested != profile.baseline:
			reset()
		return
	advance(delta)

func advance(delta: float) -> void:
	if _age < 0.0:
		return
	_age += maxf(0.0, delta)
	if not _swapped and _age >= profile.swap_delay:
		_fit_cover_to_pose()
		_puffs[0].position = _cover_center
		_apply_appearance(_target)
		_swapped = true
		# Guarantee a covered rendered frame even when a stall spans the entire effect.
		_age = minf(_age, profile.swap_delay + 0.01)
	# Keep a completely opaque shell through the swap, then dissolve it with the same
	# Voronoi texture and violet gradient as the dash smoke.
	var dissolve: float = clampf((_age - profile.swap_delay - 0.04) / maxf(profile.lifetime - profile.swap_delay - 0.04, 0.01), 0.0, 1.0)
	_material.set_shader_parameter("transformation_age", dissolve)
	for puff: MeshInstance3D in _puffs:
		puff.scale = (_cover_scale if puff == _puffs[0] else _cover_scale * profile.lobe_radius * 0.5) * (1.0 + profile.growth * _age / profile.lifetime)
	if _age >= profile.lifetime:
		_clear_smoke()
		_age = -1.0

func _apply_appearance(appearance: Nature) -> void:
	var renderer: ShinobiNatureRenderer = _player.nature_renderer
	if renderer == null:
		return
	renderer.markings_glow_intensity = profile.baseline_markings_glow if appearance == profile.baseline else profile.active_markings_glow
	renderer.apply_nature(appearance)

func _build_smoke() -> void:
	if _player.dash_vfx == null:
		return
	_fit_cover_to_pose()
	_material = _player.dash_vfx.smoke_material().duplicate() as ShaderMaterial
	_material.set_shader_parameter("transformation_cover", true)
	_material.set_shader_parameter("transformation_age", 0.0)
	for i: int in profile.lobes + 1:
		var puff := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 16
		sphere.rings = 8
		puff.mesh = sphere
		puff.material_override = _material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		puff.position = _cover_center
		puff.scale = _cover_scale if i == 0 else _cover_scale * profile.lobe_radius * 0.5
		if i > 0:
			var angle: float = TAU * float(i - 1) / float(maxi(profile.lobes, 1))
			puff.position += Vector3(cos(angle) * _cover_scale.x * 0.32, sin(angle * 2.0) * _cover_scale.y * 0.22, sin(angle) * _cover_scale.z * 0.32)
		_puffs.append(puff)

func _clear_smoke() -> void:
	for puff: MeshInstance3D in _puffs:
		puff.visible = false
		puff.queue_free()
	_puffs.clear()
	_material = null

func _fit_cover_to_pose() -> void:
	# Include skinned bone positions and every attached gear mesh. An ellipsoid enlarged by
	# sqrt(3) encloses the full AABB, including its corners, rather than just its six faces.
	var bounds := AABB(profile.center, Vector3.ZERO)
	bounds = _pose_bounds(_player.shinobi_model, bounds)
	_cover_center = bounds.get_center()
	_cover_scale = (bounds.size * sqrt(3.0)).max(profile.cover_scale)

func _pose_bounds(node: Node, bounds: AABB) -> AABB:
	var to_local: Transform3D = global_transform.affine_inverse()
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		bounds = bounds.merge((to_local * instance.global_transform) * instance.get_aabb())
	if node is Skeleton3D:
		var skeleton: Skeleton3D = node as Skeleton3D
		for i: int in skeleton.get_bone_count():
			var point: Vector3 = to_local * (skeleton.global_transform * skeleton.get_bone_global_pose(i).origin)
			bounds = bounds.expand(point - Vector3.ONE * profile.pose_margin)
			bounds = bounds.expand(point + Vector3.ONE * profile.pose_margin)
	for child: Node in node.get_children():
		bounds = _pose_bounds(child, bounds)
	return bounds

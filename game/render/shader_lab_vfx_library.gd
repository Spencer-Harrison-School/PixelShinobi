class_name ShaderLabVfxLibrary
extends Node3D
## T-126: the Shader Lab's "VFX library" mode. One column per nature style, one row per shape:
## a projectile orb (surface shader), a slash smear (smear shader) and the hit effect (burst
## shader plus particles). Everything loops on the gallery's own clock, so pause and seek work.

const LIBRARY: NatureVfxLibrary = preload("res://data/vfx/library.tres")

## Length of one loop of the smear and the hit, in seconds.
@export var loop_seconds: float = 1.1
@export var column_spacing: float = 1.7
@export var orb_height: float = 2.7
@export var smear_height: float = 1.65
@export var hit_height: float = 0.6
@export var orb_radius: float = 0.38
@export var hit_direction: Vector3 = Vector3(1.0, 0.25, 0.0)
@export var heavy_hits: bool = false
## Real particles on the hit row. Off shows the shader-only burst.
@export var particles_enabled: bool = true

var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
var paused: bool = false
var _clock: float = 0.0
var _loop_index: int = -1
var _columns: Array[Dictionary] = []


func setup(profile: CombatFeedbackProfile) -> void:
	if profile != null:
		feedback_profile = profile
	rebuild()


## Rebuilds every material from the style resources (after editing a .tres or toggling ink style).
func rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	_columns.clear()
	var styles: Array[NatureVfxStyle] = LIBRARY.all_styles()
	for i: int in range(styles.size()):
		var x: float = (float(i) - float(styles.size() - 1) * 0.5) * column_spacing
		_columns.append(_build_column(styles[i], x, float(i) * 17.0 + 3.0))
	_loop_index = -1
	_apply(_clock)


func styles() -> Array[NatureVfxStyle]:
	return LIBRARY.all_styles()


func _build_column(style: NatureVfxStyle, x: float, effect_seed: float) -> Dictionary:
	var root := Node3D.new()
	root.name = style.display_name if style.display_name != "" else "Style"
	root.position = Vector3(x, 0.0, 0.0)
	add_child(root)

	var orb := MeshInstance3D.new()
	orb.name = "Orb"
	var sphere := SphereMesh.new()
	sphere.radius = orb_radius
	sphere.height = orb_radius * 2.0
	orb.mesh = sphere
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface: ShaderMaterial = NatureVfx.surface_material(style, feedback_profile, effect_seed)
	orb.material_override = surface
	orb.position = Vector3(0.0, orb_height, 0.0)
	root.add_child(orb)

	var smear := MeshInstance3D.new()
	smear.name = "Smear"
	smear.mesh = NatureVfx.ribbon_mesh(0.62, 0.34, deg_to_rad(150.0))
	smear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smear_material: ShaderMaterial = NatureVfx.smear_material(style, feedback_profile, effect_seed)
	smear_material.set_shader_parameter("aspect", 4.8)
	smear_material.set_shader_parameter("duration", loop_seconds * 0.6)
	smear.material_override = smear_material
	# Stand the arc up to face the camera: it sweeps overhead like a rising slash.
	smear.position = Vector3(0.0, smear_height - 0.3, 0.0)
	smear.rotation = Vector3(deg_to_rad(90.0), 0.0, 0.0)
	root.add_child(smear)

	var hit := MeshInstance3D.new()
	hit.name = "Hit"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * style.burst_size_for(heavy_hits) * 2.0
	hit.mesh = quad
	hit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var burst: ShaderMaterial = NatureVfx.burst_material(style, heavy_hits, feedback_profile, effect_seed)
	burst.set_shader_parameter("hit_direction", hit_direction.normalized())
	hit.material_override = burst
	hit.position = Vector3(0.0, hit_height, 0.0)
	root.add_child(hit)
	NatureVfx.attach_shockwave(hit, style, heavy_hits)

	return {"style": style, "root": root, "surface": surface, "smear": smear_material, "burst": burst, "hit": hit}


func _process(delta: float) -> void:
	if not is_visible_in_tree() or paused:
		return
	_clock += delta
	_apply(_clock)


## Jump to a time in seconds. `loop_phase` 0..1 places the smear and the hit inside their loop.
func seek(loop_phase: float) -> void:
	_clock = loop_seconds * (2.0 + clampf(loop_phase, 0.0, 0.999))
	_loop_index = int(floor(_clock / loop_seconds))
	_apply(_clock)


func _apply(clock: float) -> void:
	var loop: int = int(floor(clock / loop_seconds))
	var phase: float = fposmod(clock, loop_seconds) / loop_seconds
	# The effect plays in the first 60% of the loop, then the row rests so each hit reads alone.
	var progress: float = clampf(phase / 0.6, 0.0, 1.0)
	var fresh: bool = loop != _loop_index
	_loop_index = loop
	for column: Dictionary in _columns:
		var style: NatureVfxStyle = column["style"]
		(column["surface"] as ShaderMaterial).set_shader_parameter("time_sec", clock)
		(column["smear"] as ShaderMaterial).set_shader_parameter("progress", progress)
		var burst: ShaderMaterial = column["burst"]
		burst.set_shader_parameter("progress", progress)
		NatureVfx.set_extra_progress(column["hit"] as Node, progress)
		(column["hit"] as MeshInstance3D).visible = progress < 1.0
		if fresh:
			var effect_seed: float = float(loop) * 1.37 + (column["root"] as Node3D).position.x
			burst.set_shader_parameter("seed", effect_seed)
			if particles_enabled and is_visible_in_tree() and not paused:
				NatureVfx.spawn_hit_particles(self, (column["hit"] as MeshInstance3D).global_position,
					hit_direction, style, heavy_hits, feedback_profile, effect_seed)
				NatureVfx.attach_flash_light(column["hit"] as MeshInstance3D, style, heavy_hits, style.burst_duration_for(heavy_hits))

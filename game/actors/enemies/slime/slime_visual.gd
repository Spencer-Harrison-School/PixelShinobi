class_name SlimeVisual
extends Node3D
## Deterministic source geometry. Root scaling deforms eyes and core with the jelly.
var profile: SlimeVisualProfile
var body: Node3D
var material: ShaderMaterial
var motion: float = 0.0
var clock: float = 0.0
var phase: float = 0.0

func build(value: SlimeVisualProfile, ground_shadow: bool = true) -> void:
	profile = value
	if ground_shadow:
		var shadow := MeshInstance3D.new()
		var plane := QuadMesh.new()
		plane.size = Vector2.ONE * profile.shadow_radius * 2.0
		plane.orientation = PlaneMesh.FACE_Y
		shadow.mesh = plane
		var shadow_material := ShaderMaterial.new()
		shadow_material.shader = preload("res://render/contact_shadow.gdshader")
		shadow.material_override = shadow_material
		shadow.position.y = 0.018
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)
	body = Node3D.new()
	add_child(body)
	var shell := MeshInstance3D.new()
	shell.mesh = _body_mesh()
	material = ShaderMaterial.new()
	material.shader = preload("res://render/shaders/slime/jelly.gdshader")
	material.set_shader_parameter("jelly_color", profile.body_color)
	material.set_shader_parameter("opacity", profile.opacity)
	material.set_shader_parameter("edge_opacity", profile.edge_opacity)
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(shell)
	var core := StandardMaterial3D.new()
	core.albedo_color = profile.core_color
	core.roughness = 0.65
	_add_sphere(Vector3(0.0, profile.height * 0.35, 0.0), Vector3(profile.radius * 0.37, profile.height * 0.25, profile.radius * 0.37), core)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("17272b")
	dark.roughness = 0.45
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color("fff5da")
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * profile.eye_spacing, profile.height * profile.eye_height, profile.radius * 0.91)
		_add_sphere(center, profile.eye_size, dark)
		_add_sphere(center + Vector3(-0.018, 0.036, 0.03), Vector3.ONE * 0.018, shine)
	_add_sphere(Vector3(0.0, profile.height * 0.41, profile.radius * 0.97), Vector3(0.045, 0.024, 0.025), dark)

func _add_sphere(position_value: Vector3, size: Vector3, surface: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.material_override = surface
	mesh.position = position_value
	mesh.scale = size
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)

func _body_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = profile.segments
	sphere.rings = profile.rings
	var arrays: Array = sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in range(vertices.size()):
		var original: Vector3 = vertices[i]
		var t: float = clampf((original.y + 1.0) * 0.5, 0.0, 1.0)
		vertices[i] = Vector3(original.x * profile.radius, pow(t, profile.flatten_power) * profile.height, original.z * profile.radius)
		var derivative: float = profile.height * profile.flatten_power * 0.5 * pow(maxf(t, 0.0001), profile.flatten_power - 1.0)
		normals[i] = Vector3(original.x / profile.radius, original.y / derivative, original.z / profile.radius).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	# Original sphere tangents no longer describe the reshaped surface. No normal map is used.
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func advance(delta: float, speed_fraction: float, flash: float, tint: Color) -> void:
	clock += delta
	motion = lerpf(motion, clampf(speed_fraction, 0.0, 1.0), 1.0 - exp(-profile.settling_speed * delta))
	phase += delta * profile.cycle_frequency * TAU * lerpf(0.5, 1.0, motion)
	var stretch: float = 1.0 + sin(phase) * profile.compression * motion + sin(clock * 2.0) * profile.idle_breath * (1.0 - motion)
	var width: float = 1.0 / sqrt(stretch)
	var forward: float = sqrt(1.0 + cos(phase) * profile.forward_stretch * motion)
	body.scale = Vector3(width / forward, stretch, width * forward)
	body.rotation.x = sin(phase - 0.6) * profile.tilt * motion
	# Tilt around a grounded base without putting the lower edge below the floor.
	body.position.y = absf(sin(body.rotation.x)) * profile.radius
	material.set_shader_parameter("hit_flash", flash)
	material.set_shader_parameter("jelly_color", tint)


func set_swipe(definition: EnemyDef, phase_value: EnemyAttackPose.Phase, progress: float) -> void:
	var pose: Dictionary = SlimeSwipe.sample(definition, phase_value, progress)
	var angle: float = pose["angle"]
	var height: float = pose["height"]
	if phase_value != EnemyAttackPose.Phase.NONE:
		body.scale = Vector3(1.0, height, 1.0)
		body.rotation = Vector3.ZERO
		body.position = Vector3.ZERO
	material.set_shader_parameter("swipe_direction", Vector3(sin(angle), 0.0, cos(angle)))
	material.set_shader_parameter("swipe_extension", (definition.swipe_tip_radius - profile.radius) * float(pose["extension"]))
	material.set_shader_parameter("swipe_height", definition.swipe_height / height)
	material.set_shader_parameter("swipe_width", definition.swipe_arm_radius)
	# Vertex displacement must remain visible outside the original blob bounds.
	var shell: MeshInstance3D = body.get_child(0) as MeshInstance3D
	shell.extra_cull_margin = definition.swipe_tip_radius

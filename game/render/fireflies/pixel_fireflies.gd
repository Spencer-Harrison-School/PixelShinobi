class_name PixelFireflies
extends Node3D
## Depth-tested world-space fireflies in one MultiMesh draw. Forward+ clusters the
## unshadowed light spill into nearby cells, with an explicit per-field light budget.

const FIREFLY_SHADER: Shader = preload("res://render/fireflies/pixel_firefly.gdshader")
const MAX_LOCAL_LIGHTS: int = 48

@export_range(1, 96, 1) var count: int = 32
@export var seed_value: int = 873
@export var field_origin: Vector3 = Vector3(0.0, 1.25, 0.0)
@export var field_size: Vector3 = Vector3(16.0, 1.65, 10.0)
@export var drift_extent: Vector3 = Vector3(0.75, 0.22, 0.65)
@export_range(0.05, 2.0, 0.05) var drift_speed: float = 0.7
@export_range(0.05, 2.0, 0.05) var pulse_speed: float = 0.6

@export_group("Glow")
@export var core_color: Color = Color(0.94, 1.0, 0.57)
@export var halo_color: Color = Color(0.57, 0.83, 0.20)
@export_range(1, 10, 1) var halo_radius: int = 4
@export_range(1, 6, 1) var halo_bands: int = 3
@export_range(0.0, 1.0, 0.01) var halo_intensity: float = 0.26

@export_group("Local Lights")
@export var local_lighting_enabled: bool = true:
	set(value):
		local_lighting_enabled = value
		for light: OmniLight3D in _lights:
			light.visible = value
@export_range(0, MAX_LOCAL_LIGHTS, 1) var local_light_count: int = 32
@export_range(0.1, 4.0, 0.1) var local_light_range: float = 2.15
@export_range(0.0, 4.0, 0.05) var local_light_energy: float = 1.40
@export_range(0.25, 3.0, 0.05) var local_light_falloff: float = 1.0

var _origins: PackedVector3Array = PackedVector3Array()
var _phases: PackedVector3Array = PackedVector3Array()
var _speeds: PackedFloat32Array = PackedFloat32Array()
var _lights: Array[OmniLight3D] = []
var _instances: MultiMesh
var _glow_material: ShaderMaterial
var _elapsed: float = 0.0


func _ready() -> void:
	_build_field()
	_process(0.0)


func _build_field() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in range(count):
		var spread := Vector3(rng.randf(), rng.randf(), rng.randf()) - Vector3.ONE * 0.5
		_origins.append(field_origin + spread * field_size)
		_phases.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		_speeds.append(rng.randf_range(0.7, 1.3))

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = FIREFLY_SHADER
	quad.material = _glow_material

	_instances = MultiMesh.new()
	_instances.transform_format = MultiMesh.TRANSFORM_3D
	_instances.use_colors = true
	_instances.mesh = quad
	_instances.instance_count = count
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = _instances
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Billboards expand in the shader, so include the field, drift, and halos in culling.
	var bounds: Vector3 = field_size.abs() * 0.5 + drift_extent.abs() + Vector3.ONE * 2.0
	batch.custom_aabb = AABB(field_origin - bounds, bounds * 2.0)
	add_child(batch)

	for i: int in range(clampi(local_light_count, 0, mini(MAX_LOCAL_LIGHTS, count))):
		var light := OmniLight3D.new()
		light.light_color = halo_color
		light.omni_range = local_light_range
		light.omni_attenuation = local_light_falloff
		light.light_bake_mode = Light3D.BAKE_DISABLED
		light.visible = local_lighting_enabled
		add_child(light)
		_lights.append(light)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	_glow_material.set_shader_parameter("core_color", core_color)
	_glow_material.set_shader_parameter("halo_color", halo_color)
	_glow_material.set_shader_parameter("halo_radius", halo_radius)
	_glow_material.set_shader_parameter("halo_bands", halo_bands)
	_glow_material.set_shader_parameter("halo_intensity", halo_intensity)

	for i: int in range(_instances.instance_count):
		var phase: Vector3 = _phases[i]
		var drift: float = _elapsed * drift_speed * _speeds[i]
		var position_offset := Vector3(sin(drift + phase.x), sin(drift * 1.3 + phase.y), cos(drift * 0.8 + phase.z))
		var firefly_position: Vector3 = _origins[i] + position_offset * drift_extent
		var pulse: float = 0.5 + 0.5 * sin(_elapsed * pulse_speed * TAU * _speeds[i] + phase.z)
		var brightness: float = smoothstep(0.24, 0.92, pulse)

		_instances.set_instance_transform(i, Transform3D(Basis.IDENTITY, firefly_position))
		_instances.set_instance_color(i, Color(1.0, 1.0, 1.0, brightness))
		if local_lighting_enabled and i < _lights.size():
			var light: OmniLight3D = _lights[i]
			light.position = firefly_position
			light.light_energy = local_light_energy * brightness

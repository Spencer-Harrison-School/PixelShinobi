class_name NatureVfxParticleLayer
extends Resource
## T-126: one emitter of a nature's hit: a fast spray, lingering embers, popping static.
## A NatureVfxStyle lists a few of these; each becomes one one-shot GPUParticles3D.

@export var label: String = ""
@export_range(0, 64) var count: int = 12
@export_range(0, 96) var heavy_count: int = 20
@export var shape: NatureVfxStyle.ParticleShape = NatureVfxStyle.ParticleShape.DROPLET
## Quad half-width in metres, smallest and largest.
@export var size: Vector2 = Vector2(0.035, 0.06)
## Streak along the travel direction. Off draws the shape upright.
@export var align_velocity: bool = true
@export_range(1.0, 6.0, 0.05) var stretch: float = 2.0

@export_group("Motion")
@export var speed: Vector2 = Vector2(2.5, 5.0)
## Cone half-angle around the strike direction, in degrees. 180 throws them every way.
@export_range(0.0, 180.0, 1.0) var spread: float = 70.0
@export var gravity: Vector3 = Vector3(0.0, -9.0, 0.0)
@export var damping: float = 1.5
## Random curl added to the flight (embers, mist). 0 is off.
@export_range(0.0, 8.0, 0.05) var turbulence: float = 0.0
## Particles start anywhere inside this radius, in metres. 0 starts them at the contact point.
@export var emission_radius: float = 0.0

@export_group("Life")
@export var lifetime: float = 0.45
## 1 emits everything at once. Lower spreads the emission over the lifetime (pops, trickles).
@export_range(0.0, 1.0, 0.01) var explosiveness: float = 1.0
@export_range(0.0, 1.0, 0.01) var lifetime_randomness: float = 0.35

@export_group("Look")
@export_range(0.0, 1.0, 0.01) var cooling: float = 0.5
@export_range(0.0, 0.5, 0.005) var contour_width: float = 0.25
@export_range(0.0, 1.0, 0.01) var flicker: float = 0.0
@export_range(-0.5, 0.5, 0.01) var tone_bias: float = 0.0


func count_for(heavy: bool) -> int:
	return heavy_count if heavy else count


## Longest distance a particle can travel, for the emitter's visibility box.
func reach() -> float:
	return speed.y * lifetime + emission_radius + 1.0


func apply(material: ShaderMaterial) -> void:
	material.set_shader_parameter("contour_width", contour_width)
	material.set_shader_parameter("particle_shape", int(shape))
	material.set_shader_parameter("align_velocity", align_velocity)
	material.set_shader_parameter("stretch", stretch)
	material.set_shader_parameter("cooling", cooling)
	material.set_shader_parameter("flicker", flicker)
	material.set_shader_parameter("tone_bias", tone_bias)


func process_material(direction: Vector3) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.direction = direction
	process.spread = spread
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = gravity
	process.damping_min = damping
	process.damping_max = damping
	process.scale_min = size.x
	process.scale_max = size.y
	process.lifetime_randomness = lifetime_randomness
	process.particle_flag_align_y = align_velocity
	if emission_radius > 0.0:
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = emission_radius
	if turbulence > 0.0:
		process.turbulence_enabled = true
		process.turbulence_noise_strength = turbulence
		process.turbulence_noise_scale = 2.0
	return process

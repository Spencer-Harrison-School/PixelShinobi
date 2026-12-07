class_name NatureVfxStyle
extends Resource
## T-126: how one nature looks in every attack effect. One resource restyles the four nature
## shaders (surface, smear, burst, particle), so a new effect only has to pick a shape.
## The fields mirror the uniforms in render/shaders/vfx/nature_material.gdshaderinc.

enum NoiseKind { FLOW, TONGUES, VEINS }
enum ParticleShape { DROPLET, EMBER, SHARD }

## Matches Nature.id. Empty is the neutral chakra style used when no nature applies.
@export var nature_id: StringName
@export var display_name: String = ""

@export_group("Bands")
@export var band_deep: Color = Color(0.06, 0.2, 0.62)
@export var band_mid: Color = Color(0.16, 0.47, 0.95)
@export var band_light: Color = Color(0.4, 0.72, 1.0)
@export var band_foam: Color = Color(0.86, 0.96, 1.0)
@export_range(0.2, 3.0, 0.01) var band_bias: float = 1.0
@export_range(0.0, 1.0, 0.01) var band_breakup: float = 0.35
@export_range(0.0, 0.5, 0.005) var contour_width: float = 0.1
@export_range(1.0, 4.0, 0.05) var emission_boost: float = 1.4

@export_group("Noise")
@export var noise_kind: NoiseKind = NoiseKind.FLOW
@export var noise_scale: Vector2 = Vector2(3.0, 3.0)
@export var noise_scroll: Vector2 = Vector2(0.0, 0.6)
@export_range(0.0, 2.0, 0.01) var noise_warp: float = 0.6

@export_group("Surface")
## 0 bright silhouette (water foam rim), 1 bright centre (hot core).
@export_range(0.0, 1.0, 0.01) var surface_core: float = 0.0
@export var surface_wave_height: float = 0.05
@export_range(0.0, 1.0, 0.01) var surface_churn: float = 0.35

@export_group("Hit burst")
@export_range(1, 24) var burst_lobes: int = 7
@export_range(0.0, 0.5, 0.01) var burst_lobe_depth: float = 0.3
@export_range(0.0, 1.0, 0.01) var burst_lobe_sharpness: float = 0.2
@export_range(0.0, 1.0, 0.01) var burst_jag: float = 0.0
@export_range(-1.0, 1.0, 0.01) var burst_rise: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_ring: float = 0.6
@export_range(0.0, 2.0, 0.01) var burst_direction_bias: float = 0.6
@export_range(0, 12) var burst_flecks: int = 5
@export_range(-2.0, 2.0, 0.01) var burst_fleck_gravity: float = 0.6
## Quad half-extent in metres, and seconds, for a light hit. Heavy hits scale both.
@export var burst_size: float = 0.7
@export var burst_duration: float = 0.3
@export var burst_heavy_scale: float = 1.35

@export_group("Hit particles")
@export_range(0, 64) var particle_count: int = 12
@export var particle_heavy_count: int = 20
@export var particle_shape: ParticleShape = ParticleShape.DROPLET
## Quad half-width in metres.
@export var particle_size: Vector2 = Vector2(0.035, 0.06)
@export_range(1.0, 6.0, 0.05) var particle_stretch: float = 2.0
@export var particle_speed: Vector2 = Vector2(2.5, 5.0)
## Cone half-angle around the strike direction, in degrees. 180 throws them every way.
@export_range(0.0, 180.0, 1.0) var particle_spread: float = 70.0
@export var particle_gravity: Vector3 = Vector3(0.0, -9.0, 0.0)
@export var particle_damping: float = 1.5
@export var particle_lifetime: float = 0.45
@export_range(0.0, 1.0, 0.01) var particle_cooling: float = 0.5
@export_range(0.0, 0.5, 0.005) var particle_contour_width: float = 0.25


## Sets the shared nature-material uniforms. Shape uniforms are set by the apply_* calls below.
func apply_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter("band_deep", band_deep)
	material.set_shader_parameter("band_mid", band_mid)
	material.set_shader_parameter("band_light", band_light)
	material.set_shader_parameter("band_foam", band_foam)
	material.set_shader_parameter("band_bias", band_bias)
	material.set_shader_parameter("band_breakup", band_breakup)
	material.set_shader_parameter("contour_width", contour_width)
	material.set_shader_parameter("emission_boost", emission_boost)
	material.set_shader_parameter("noise_kind", int(noise_kind))
	material.set_shader_parameter("noise_scale", noise_scale)
	material.set_shader_parameter("noise_scroll", noise_scroll)
	material.set_shader_parameter("noise_warp", noise_warp)


func apply_surface(material: ShaderMaterial) -> void:
	apply_material(material)
	material.set_shader_parameter("surface_core", surface_core)
	material.set_shader_parameter("wave_height", surface_wave_height)
	material.set_shader_parameter("surface_churn", surface_churn)


func apply_burst(material: ShaderMaterial, heavy: bool) -> void:
	apply_material(material)
	material.set_shader_parameter("lobes", burst_lobes + (3 if heavy else 0))
	material.set_shader_parameter("lobe_depth", burst_lobe_depth)
	material.set_shader_parameter("lobe_sharpness", burst_lobe_sharpness)
	material.set_shader_parameter("jag", burst_jag)
	material.set_shader_parameter("rise", burst_rise)
	material.set_shader_parameter("ring", burst_ring)
	material.set_shader_parameter("direction_bias", burst_direction_bias)
	material.set_shader_parameter("flecks", burst_flecks)
	material.set_shader_parameter("fleck_gravity", burst_fleck_gravity)
	material.set_shader_parameter("duration", burst_duration_for(heavy))


func apply_particles(material: ShaderMaterial) -> void:
	apply_material(material)
	material.set_shader_parameter("contour_width", particle_contour_width)
	material.set_shader_parameter("particle_shape", int(particle_shape))
	material.set_shader_parameter("stretch", particle_stretch)
	material.set_shader_parameter("cooling", particle_cooling)


func burst_size_for(heavy: bool) -> float:
	return burst_size * (burst_heavy_scale if heavy else 1.0)


func burst_duration_for(heavy: bool) -> float:
	return burst_duration * (1.25 if heavy else 1.0)


func particle_count_for(heavy: bool) -> int:
	return particle_heavy_count if heavy else particle_count

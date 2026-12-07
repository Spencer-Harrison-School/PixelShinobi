class_name NatureVfxStyle
extends Resource
## T-126: how one nature looks in every attack effect. One resource restyles the nature shaders
## (surface, smear, burst, particle), so a new effect only has to pick a shape.
## The fields mirror the uniforms in render/shaders/vfx/nature_material.gdshaderinc and the shape
## shaders next to it; see those files for what each number does.

enum NoiseKind { FLOW, TONGUES, VEINS, CHUNKS }
enum ParticleShape { DROPLET, EMBER, SHARD, CHUNK, PUFF }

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

@export_group("Hit burst: body")
@export_range(0.2, 1.2, 0.01) var burst_body_scale: float = 1.0
@export_range(1, 24) var burst_lobes: int = 7
@export_range(0.0, 0.5, 0.01) var burst_lobe_depth: float = 0.3
@export_range(0.0, 1.0, 0.01) var burst_lobe_sharpness: float = 0.2
@export_range(0.0, 1.0, 0.01) var burst_jag: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_fan: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_blocky: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_stretch: float = 0.4
@export_range(0.0, 1.0, 0.01) var burst_overshoot: float = 0.3
@export_range(-1.0, 1.0, 0.01) var burst_rise: float = 0.0
@export_range(-1.0, 1.0, 0.01) var burst_lift: float = 0.0
@export_range(0.5, 2.5, 0.01) var burst_heat: float = 1.0
@export_range(0.0, 1.0, 0.01) var burst_ring: float = 0.6
@export_range(0.0, 2.0, 0.01) var burst_erode: float = 0.6
@export_range(-1.0, 1.0, 0.01) var burst_cooling: float = 0.0
@export_range(-1.0, 1.0, 0.01) var burst_swirl: float = 0.0
@export_range(0.0, 2.0, 0.01) var burst_direction_bias: float = 0.6

@export_group("Hit burst: shock ring and streaks")
@export_range(0.0, 1.0, 0.01) var burst_shock: float = 0.7
@export_range(0.5, 4.0, 0.01) var burst_shock_speed: float = 1.8
@export_range(0.0, 1.0, 0.01) var burst_shock_flatten: float = 0.0
@export_range(0, 16) var burst_streaks: int = 6
@export_range(0.2, 1.0, 0.01) var burst_streak_length: float = 0.9
@export_range(0.005, 0.08, 0.001) var burst_streak_width: float = 0.022
@export_range(0.0, 1.0, 0.01) var burst_streak_jag: float = 0.0
@export_range(0.0, 1.0, 0.01) var burst_flicker: float = 0.0

@export_group("Hit burst: flash, flecks, timing")
@export_range(0.0, 0.5, 0.01) var burst_flash_time: float = 0.12
@export_range(0.0, 0.6, 0.01) var burst_flash_radius: float = 0.24
@export_range(0.0, 1.0, 0.01) var burst_glint: float = 0.6
@export_range(0, 12) var burst_flecks: int = 5
@export_range(-2.0, 2.0, 0.01) var burst_fleck_gravity: float = 0.6
@export_range(0.5, 3.0, 0.01) var burst_fleck_size: float = 1.0
@export_range(0.0, 1.0, 0.01) var burst_blob: float = 0.0
@export_range(0.05, 0.8, 0.01) var burst_expand_time: float = 0.28
@export_range(0.0, 30.0, 1.0) var burst_boil_fps: float = 12.0
## Quad half-extent in metres, and seconds, for a light hit. Heavy hits scale both.
@export var burst_size: float = 0.7
@export var burst_duration: float = 0.3
@export var burst_heavy_scale: float = 1.35

@export_group("Hit extras")
## A brief light in the nature's colour on the things around the hit. 0 energy turns it off.
@export var flash_light_energy: float = 1.6
@export var flash_light_range: float = 3.0
## How hard the shockwave bends the scene behind the hit, as a fraction of the screen. 0 is off.
@export_range(0.0, 0.05, 0.001) var shockwave_strength: float = 0.012
@export_range(0.5, 4.0, 0.01) var shockwave_speed: float = 1.6

@export_group("Hit particles")
@export var particle_layers: Array[NatureVfxParticleLayer] = []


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
	material.set_shader_parameter("body_scale", burst_body_scale)
	material.set_shader_parameter("lobes", burst_lobes + (2 if heavy else 0))
	material.set_shader_parameter("lobe_depth", burst_lobe_depth)
	material.set_shader_parameter("lobe_sharpness", burst_lobe_sharpness)
	material.set_shader_parameter("jag", burst_jag)
	material.set_shader_parameter("fan", burst_fan)
	material.set_shader_parameter("stretch", burst_stretch)
	material.set_shader_parameter("overshoot", burst_overshoot)
	material.set_shader_parameter("rise", burst_rise)
	material.set_shader_parameter("lift", burst_lift)
	material.set_shader_parameter("heat", burst_heat)
	material.set_shader_parameter("ring", burst_ring)
	material.set_shader_parameter("erode", burst_erode)
	material.set_shader_parameter("cooling", burst_cooling)
	material.set_shader_parameter("swirl", burst_swirl)
	material.set_shader_parameter("blocky", burst_blocky)
	material.set_shader_parameter("fleck_size", burst_fleck_size)
	material.set_shader_parameter("blob", burst_blob)
	material.set_shader_parameter("direction_bias", burst_direction_bias)
	material.set_shader_parameter("shock", burst_shock)
	material.set_shader_parameter("shock_speed", burst_shock_speed)
	material.set_shader_parameter("shock_flatten", burst_shock_flatten)
	material.set_shader_parameter("streaks", mini(burst_streaks + (3 if heavy and burst_streaks > 0 else 0), 16))
	material.set_shader_parameter("streak_length", burst_streak_length)
	material.set_shader_parameter("streak_width", burst_streak_width)
	material.set_shader_parameter("streak_jag", burst_streak_jag)
	material.set_shader_parameter("flicker", burst_flicker)
	material.set_shader_parameter("flash_time", burst_flash_time)
	material.set_shader_parameter("flash_radius", burst_flash_radius)
	material.set_shader_parameter("glint", burst_glint)
	material.set_shader_parameter("flecks", burst_flecks)
	material.set_shader_parameter("fleck_gravity", burst_fleck_gravity)
	material.set_shader_parameter("expand_time", burst_expand_time)
	material.set_shader_parameter("boil_fps", burst_boil_fps)
	material.set_shader_parameter("duration", burst_duration_for(heavy))


func burst_size_for(heavy: bool) -> float:
	return burst_size * (burst_heavy_scale if heavy else 1.0)


func burst_duration_for(heavy: bool) -> float:
	return burst_duration * (1.25 if heavy else 1.0)


## Total particles one hit throws, across the layers.
func particle_count_for(heavy: bool) -> int:
	var total: int = 0
	for layer: NatureVfxParticleLayer in particle_layers:
		if layer != null:
			total += layer.count_for(heavy)
	return total

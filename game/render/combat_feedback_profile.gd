class_name CombatFeedbackProfile
extends Resource
@export var enabled: bool = true
enum Impact { LIGHT, HEAVY, FINISHER, JUTSU, ELITE_KILL }
const IMPACT_IDS: Array[StringName] = [&"light_impact", &"heavy_impact", &"finisher_impact", &"jutsu_impact", &"elite_kill"]

@export_group("Actor time")
@export var presentation_hold_enabled: bool = true
@export var light_hold: float = 0.055
@export var light_curve: Curve
@export var heavy_hold: float = 0.115
@export var heavy_curve: Curve
@export var finisher_hold: float = 0.08
@export var finisher_curve: Curve
@export var jutsu_hold_enabled: bool = true
@export var jutsu_hold: float = 0.115
@export var jutsu_curve: Curve
@export var elite_kill_hold_enabled: bool = true
@export var elite_kill_hold: float = 0.115
@export var elite_kill_curve: Curve
@export var twin_weave_slow_enabled: bool = true
@export_range(0.0, 1.0) var twin_weave_rate: float = 0.4
@export var heavy_anticipation_enabled: bool = false
@export var heavy_anticipation_duration: float = 0.075
@export var heavy_anticipation_curve: Curve

@export_group("Ink combat effects")
@export var ink_vfx_enabled: bool = true
@export var vfx_ink_color: Color = Color("171f2c")
@export var vfx_paper_color: Color = Color("e8dcc2")
@export var vfx_midtone_color: Color = Color("515c70")
@export_range(0.0, 0.6, 0.01) var vfx_brush_breakup: float = 0.22
@export_range(0.0, 1.0, 0.01) var vfx_nature_accent: float = 0.18
@export_range(0.0, 0.6, 0.01) var vfx_surface_offset: float = 0.32


func apply_ink_style(material: ShaderMaterial) -> void:
	material.set_shader_parameter("ink_style_enabled", ink_vfx_enabled)
	material.set_shader_parameter("vfx_ink", vfx_ink_color)
	material.set_shader_parameter("vfx_paper", vfx_paper_color)
	material.set_shader_parameter("vfx_midtone", vfx_midtone_color)
	material.set_shader_parameter("brush_breakup", vfx_brush_breakup)
	material.set_shader_parameter("nature_accent", vfx_nature_accent)


@export_group("Contact feedback")
@export var heavy_knockback_threshold: float = 1.0
## Ink hit-splat (render/impact_burst.gdshader). Sizes are quad half-extents in meters.
@export var burst_duration: float = 0.24
@export var light_size: float = 0.6
@export var heavy_size: float = 0.85
@export var max_bursts: int = 12
@export var recoil_duration: float = 0.18
@export var recoil_distance: float = 0.10
@export var deflections_enabled: bool = true
@export var deflection_duration: float = 0.10
@export var sound_enabled: bool = true
## Played over the T-064 body-and-punch exports (lights -13.5 dBFS RMS, heavies -11.5).
@export_range(0.0, 1.0) var sound_volume: float = 0.4
## Rumble plays whenever shake does (T-064). Per-class strength is under Reaction classes.
@export var rumble_enabled: bool = true
## Legacy rumble for moves without an authored reaction.
@export_range(0.0, 1.0) var rumble_strength: float = 0.15
@export var rumble_duration: float = 0.06

## Screen shake on confirmed contact only (never on whiffs).
@export var camera_impulse_enabled: bool = true
## Fallback amplitude in meters when the camera is not a pixel camera.
@export var camera_impulse_distance: float = 0.025
## Amplitude in internal-resolution pixels; whole pixels keep the pixel art from shimmering.
@export var camera_impulse_light_pixels: float = 1.0
@export var camera_impulse_heavy_pixels: float = 2.0
@export var camera_impulse_duration: float = 0.1


## Hold length is scaled by the player's hit-stop setting (T-064); 0 skips the hold.
func request_impact(channel: TimeScaleChannel, strength: Impact) -> void:
	if not enabled or not presentation_hold_enabled:
		return
	match strength:
		Impact.LIGHT:
			channel.play(IMPACT_IDS[strength], light_hold * hit_stop_scale, light_curve)
		Impact.HEAVY:
			channel.play(IMPACT_IDS[strength], heavy_hold * hit_stop_scale, heavy_curve)
		Impact.FINISHER:
			channel.play(IMPACT_IDS[strength], finisher_hold * hit_stop_scale, finisher_curve)
		Impact.JUTSU:
			if jutsu_hold_enabled:
				channel.play(IMPACT_IDS[strength], jutsu_hold * hit_stop_scale, jutsu_curve)
		Impact.ELITE_KILL:
			if elite_kill_hold_enabled:
				channel.play(IMPACT_IDS[strength], elite_kill_hold * hit_stop_scale, elite_kill_curve)


static func clear_impacts(channel: TimeScaleChannel) -> void:
	for id: StringName in IMPACT_IDS:
		channel.clear(id)


static func has_impact(channel: TimeScaleChannel) -> bool:
	for id: StringName in IMPACT_IDS:
		if channel.has_request(id):
			return true
	return false

@export_group("Reaction classes (T-064)")
## Indexed by Hit.Reaction: STUN, STAGGER, FLYBACK, POP_UP, KNOCKDOWN. Weight order is
## stun < stagger < pop-up < knockdown < flyback. Moves without an authored reaction (-1) use the
## light/heavy pixel fields above.
@export var reaction_shake_pixels: PackedFloat32Array = PackedFloat32Array([1.0, 2.0, 4.0, 2.0, 3.0])
## Rumble motor strength (0-1) per class. The strong motor joins from stagger up.
@export var reaction_rumble: PackedFloat32Array = PackedFloat32Array([0.14, 0.24, 0.55, 0.32, 0.42])
## Hit flash per class: how long the struck enemy holds white (seconds) and how white it goes.
@export var reaction_flash_time: PackedFloat32Array = PackedFloat32Array([0.034, 0.034, 0.05, 0.05, 0.05])
@export var reaction_flash_amount: PackedFloat32Array = PackedFloat32Array([0.7, 0.85, 1.0, 0.95, 1.0])

@export_group("Player hit (T-064)")
## When the player is struck, shake is much weaker than when the player lands a hit.
## Half a pixel at half the duration: one 1 px jolt, then still.
@export var received_shake_pixels: float = 0.5
@export var received_shake_duration_scale: float = 0.5
@export_range(0.0, 1.0) var received_rumble: float = 0.1

@export_group("Impact VFX (T-064)")
## Style-matched shapes keyed by TaijutsuMove.contact_family (STYLE_VFX_* values). Families not
## listed keep the ink splat. Infused strikes add a nature layer (embers, spark, splash).
@export var style_vfx_enabled: bool = true
@export var family_vfx: Dictionary[StringName, int] = {&"hand": 0, &"kick": 1}
## Quad half-extent in meters. Kept small so the shape frames the pose instead of covering it.
@export var style_vfx_size: float = 0.42
@export var style_vfx_heavy_size: float = 0.55
@export var style_vfx_duration: float = 0.24
## T-126: enhanced and jutsu hits (ImpactFeedback.ELEMENTAL with a NATURE) use the nature's own
## burst and particles from this library instead of the shapes above. Plain hits are unchanged.
@export var nature_hit_vfx_enabled: bool = true
@export var nature_hit_particles_enabled: bool = true
## The scene-bending shockwave and the brief coloured light of a nature hit.
@export var nature_hit_shockwave_enabled: bool = true
@export var nature_hit_light_enabled: bool = true
@export var nature_vfx: NatureVfxLibrary = preload("res://data/vfx/library.tres")
## Damage numbers are off by default: whether to ship them is the human's call.
@export var damage_numbers_enabled: bool = false

@export_group("Player settings (T-064)")
## Multipliers the settings sliders write. 1 is the authored feel, 0 turns the layer off.
@export_range(0.0, 2.0, 0.05) var shake_scale: float = 1.0
@export_range(0.0, 2.0, 0.05) var rumble_scale: float = 1.0
@export_range(0.0, 2.0, 0.05) var flash_scale: float = 1.0
@export_range(0.0, 2.0, 0.05) var hit_stop_scale: float = 1.0

const STYLE_VFX_PULSE := 0
const STYLE_VFX_ARC := 1


static func _pick(values: PackedFloat32Array, reaction: int, fallback: float) -> float:
	if reaction < 0 or reaction >= values.size():
		return fallback
	return maxf(0.0, values[reaction])


## Shake amplitude in internal pixels, before the player's shake setting.
func shake_pixels_for(reaction: int, heavy: bool) -> float:
	var legacy: float = camera_impulse_heavy_pixels if heavy else camera_impulse_light_pixels
	return _pick(reaction_shake_pixels, reaction, legacy)


## Rumble strength after the player's rumble setting.
func rumble_for(reaction: int, heavy: bool) -> float:
	return clampf(_pick(reaction_rumble, reaction, rumble_strength * (1.6 if heavy else 1.0)) * rumble_scale, 0.0, 1.0)


func flash_time_for(reaction: int, heavy: bool) -> float:
	return _pick(reaction_flash_time, reaction, 0.05 if heavy else 0.034)


## Flash whiteness after the player's flash setting.
func flash_amount_for(reaction: int, heavy: bool) -> float:
	return clampf(_pick(reaction_flash_amount, reaction, 1.0 if heavy else 0.7) * flash_scale, 0.0, 1.0)

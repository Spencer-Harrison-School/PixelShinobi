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
@export_range(0.0, 1.0) var sound_volume: float = 0.4
@export var rumble_enabled: bool = false
@export_range(0.0, 1.0) var rumble_strength: float = 0.15

## Screen shake on confirmed contact only (never on whiffs).
@export var camera_impulse_enabled: bool = true
## Fallback amplitude in meters when the camera is not a pixel camera.
@export var camera_impulse_distance: float = 0.025
## Amplitude in internal-resolution pixels; whole pixels keep the pixel art from shimmering.
@export var camera_impulse_light_pixels: float = 1.0
@export var camera_impulse_heavy_pixels: float = 2.0
@export var camera_impulse_duration: float = 0.1


func request_impact(channel: TimeScaleChannel, strength: Impact) -> void:
	if not enabled or not presentation_hold_enabled:
		return
	match strength:
		Impact.LIGHT:
			channel.play(IMPACT_IDS[strength], light_hold, light_curve)
		Impact.HEAVY:
			channel.play(IMPACT_IDS[strength], heavy_hold, heavy_curve)
		Impact.FINISHER:
			channel.play(IMPACT_IDS[strength], finisher_hold, finisher_curve)
		Impact.JUTSU:
			if jutsu_hold_enabled:
				channel.play(IMPACT_IDS[strength], jutsu_hold, jutsu_curve)
		Impact.ELITE_KILL:
			if elite_kill_hold_enabled:
				channel.play(IMPACT_IDS[strength], elite_kill_hold, elite_kill_curve)


static func clear_impacts(channel: TimeScaleChannel) -> void:
	for id: StringName in IMPACT_IDS:
		channel.clear(id)


static func has_impact(channel: TimeScaleChannel) -> bool:
	for id: StringName in IMPACT_IDS:
		if channel.has_request(id):
			return true
	return false

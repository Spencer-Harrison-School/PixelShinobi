class_name CombatFeedbackProfile
extends Resource
@export var enabled: bool = true
## Hit stop: attacker and target freeze (pose, move timer, movement) on confirmed contact.
## heavy_hold applies to heavy inputs only. Finishers (knockback >= heavy_knockback_threshold)
## get the larger splat and shake but the light hold, so spin momentum carries through.
@export var presentation_hold_enabled: bool = true
@export var light_hold: float = 0.055
@export var heavy_hold: float = 0.09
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

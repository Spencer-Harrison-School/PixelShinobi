class_name DashVfxProfile
extends Resource
## T-078: every tunable of the dash's purple smoke puff and ghost trail. Shared through the
## preload cache, so lab edits apply live.

@export_group("Smoke puff")
@export var smoke_enabled: bool = true
## Base tint (the shader's Color). The gradient below runs over the puff's life.
@export var smoke_color: Color = Color(0.71, 0.55, 1.0, 1.0)
@export var smoke_birth_color: Color = Color(0.92, 0.72, 1.0, 1.0)
@export var smoke_mid_color: Color = Color(0.5, 0.26, 0.9, 1.0)
@export var smoke_death_color: Color = Color(0.16, 0.06, 0.28, 1.0)
@export_range(1, 96, 1) var smoke_count: int = 28
@export_range(0.05, 2.0, 0.01) var smoke_lifetime: float = 0.5
## Puff radius range (m) at birth; they swell a little, then dissolve.
@export var smoke_size: Vector2 = Vector2(0.28, 0.62)
@export_range(0.0, 3.0, 0.05) var smoke_growth: float = 1.6
## Initial speed (m/s), thrown mostly backward from the dash and along the floor.
@export_range(0.0, 20.0, 0.1) var smoke_speed: float = 5.0
@export_range(0.0, 180.0, 1.0) var smoke_spread_degrees: float = 85.0
@export_range(0.0, 30.0, 0.5) var smoke_damping: float = 14.0
@export_range(-5.0, 5.0, 0.05) var smoke_rise: float = 0.8
@export_range(0.0, 8.0, 0.1) var smoke_emission: float = 0.55
@export_range(0.5, 12.0, 0.1) var smoke_noise_scale: float = 3.0
@export_range(0.0, 4.0, 0.05) var smoke_noise_speed: float = 0.6
## Thins the puff's silhouette edges first, so it dissolves from the outside in.
@export_range(0.0, 6.0, 0.05) var smoke_fresnel_power: float = 1.2
## A smaller puff kicked up where a skid stop digs in (after a standing dash or a run).
@export_range(0, 96, 1) var skid_puff_count: int = 14
@export_range(0.0, 1.0, 0.05) var skid_puff_delay: float = 0.05
## A smoke kick behind the back foot when the run launches from a standstill.
@export_range(0, 96, 1) var launch_puff_count: int = 12
@export_range(0.1, 2.0, 0.05) var launch_puff_scale: float = 0.6

@export_group("Ghost trail")
@export var ghost_trail_enabled: bool = true
## Brightness of the afterimages. Their colour is always the smoke's purple (trail_color()).
@export_range(0.0, 100.0, 0.1) var ghost_gain: float = 1.5
## How much of the trail survives each 60 fps frame (higher is a longer trail).
@export_range(0.01, 0.99, 0.01) var ghost_length: float = 0.6
## The trail feeds while dashing and for this long after (it then fades on its own).
@export_range(0.0, 1.0, 0.01) var ghost_tail_time: float = 0.08


## The one shinobi purple: the smoke's mid-life colour as the shader draws it (base tint times
## gradient). The ghost trail uses exactly this, so the two always match.
func trail_color() -> Color:
	var c: Color = smoke_color * smoke_mid_color
	c.a = 1.0
	return c

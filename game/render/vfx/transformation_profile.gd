class_name TransformationProfile
extends Resource
## Shared tuning for enhancement transformations; gameplay owns the enhancement timer.
@export var baseline: Nature = preload("res://data/natures/baseline.tres")
@export_range(0.01, 0.3, 0.01) var swap_delay: float = 0.08
@export_range(0.2, 2.0, 0.01) var lifetime: float = 0.6
@export var center: Vector3 = Vector3(0, 1.0, 0)
## Central opaque puff encloses the full outfit and carried tools at swap time.
@export var cover_scale: Vector3 = Vector3(2.8, 3.0, 2.8)
@export_range(0, 16, 1) var lobes: int = 8
@export var lobe_radius: float = 0.85
@export var growth: float = 0.18
@export var baseline_markings_glow: float = 0.6
@export var active_markings_glow: float = 1.4
@export var pose_margin: float = 0.2

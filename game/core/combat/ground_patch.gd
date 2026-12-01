class_name GroundPatch
extends Area3D
## A patch a nature leaves on the ground: Fire's burning patch, Water's puddle. Lightning's ELECTRIFY
## is a stub for milestone 2 (it will electrify existing puddles); it spawns nothing yet.
## Every tick_interval it sends one hit to each enemy standing in it, and it frees itself when
## its duration runs out. Collision layer 6 (ground_effects), mask 3 (enemies).

signal expired

const LAYER_GROUND_EFFECTS := 1 << 5
const MASK_ENEMIES := 1 << 2

@export var kind: Nature.GroundEffect = Nature.GroundEffect.NONE
@export var radius: float = 1.5
@export var duration: float = 4.0
## Direct damage per second to enemies inside.
@export var dps: float = 0.0
## Fire patch: how long the burn it applies lasts after leaving. Puddle: how long the soak lasts.
@export var linger: float = 1.0
@export var burn_dps: float = 0.0
@export var tick_interval: float = 0.5
@export var color: Color = Color.WHITE

var element: Element.Kind = Element.Kind.NONE
var source: Node
var age: float = 0.0
var _tick_timer: float = 0.0
var _done: bool = false


## Spawns the profile's ground effect at `position` under `parent`. Returns null if the nature
## leaves none (or it's the ELECTRIFY stub).
static func spawn(parent: Node, p: VerbProfile, position: Vector3, p_source: Node = null) -> GroundPatch:
	var g := from_profile(p)
	if g == null:
		return null
	g.source = p_source
	parent.add_child(g)
	g.global_position = position
	return g


## Builds (without adding to the tree) the ground effect for a profile, or null.
static func from_profile(p: VerbProfile) -> GroundPatch:
	if p == null or p.ground_effect_radius <= 0.0 or p.ground_effect_duration <= 0.0:
		return null
	if p.ground_effect != Nature.GroundEffect.FIRE_PATCH and p.ground_effect != Nature.GroundEffect.PUDDLE:
		return null
	var g := GroundPatch.new()
	g.kind = p.ground_effect
	g.radius = p.ground_effect_radius
	g.duration = p.ground_effect_duration
	g.dps = p.ground_effect_dps
	g.element = p.element
	g.color = p.effect_color
	match p.ground_effect:
		Nature.GroundEffect.FIRE_PATCH:
			g.burn_dps = p.burn_dps
			g.linger = p.burn_duration
		Nature.GroundEffect.PUDDLE:
			g.linger = p.soak_duration
	return g


func _ready() -> void:
	add_to_group(&"ground_effects")
	collision_layer = LAYER_GROUND_EFFECTS
	collision_mask = MASK_ENEMIES
	monitorable = true
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.0
	shape.shape = cyl
	shape.position.y = 0.5
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.55)
	disc.material = mat
	mesh.mesh = disc
	mesh.position.y = 0.02
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _physics_process(delta: float) -> void:
	var ticks := advance(delta)
	for i in ticks:
		for body in get_overlapping_bodies():
			if body.is_in_group(&"enemies") and body.has_method("take_hit"):
				body.take_hit(tick_hit(body))
	if _done:
		queue_free()


## Pure timing step: ages the effect and returns how many damage ticks fall in this step.
## Emits `expired` once when the duration runs out.
func advance(delta: float) -> int:
	if _done:
		return 0
	age += delta
	_tick_timer += delta
	var ticks: int = 0
	while _tick_timer >= tick_interval and tick_interval > 0.0:
		_tick_timer -= tick_interval
		ticks += 1
	if age >= duration:
		_done = true
		expired.emit()
	return ticks


func is_expired() -> bool:
	return _done


## The hit one tick sends to a body standing in the effect.
func tick_hit(body: Node3D = null) -> Dictionary:
	var statuses: Array[Dictionary] = []
	match kind:
		Nature.GroundEffect.FIRE_PATCH:
			if burn_dps > 0.0 and linger > 0.0:
				statuses.append(StatusSet.burning(linger, burn_dps))
		Nature.GroundEffect.PUDDLE:
			if linger > 0.0:
				statuses.append(StatusSet.soaked(linger))
	var at := Vector3.ZERO
	if body != null and body.is_inside_tree():
		at = body.global_position
	elif is_inside_tree():
		at = global_position
	return Hit.make(dps * tick_interval, Vector3.ZERO, statuses, source, element, at, Hit.HitClass.AFTER_EFFECT)

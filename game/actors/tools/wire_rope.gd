class_name WireRope
extends Node3D
## T-094: the thin white wire between the hand and a thrown tool (shuriken, kunai, giant shuriken).
##
## Runs a WireRopeSolver on the physics clock with its ends pinned to two nodes, and draws the
## points as a line strip. Lines are one pixel wide at the game's internal resolution, which is
## the thin-string look we want. The node is top-level, so it draws in world space whatever its
## parent does.

## The wire's start (usually a hand bone attachment). Unpinned if empty.
@export var start_target: Node3D
## The wire's end (usually the tool's `Wire` socket). Unpinned if empty.
@export var end_target: Node3D
@export_range(4, 64, 1) var segments: int = 28
## Extra length over the straight-line distance, as a fraction. Gives the wire its sag.
@export_range(0.0, 1.0, 0.01) var slack: float = 0.06
## While true, the wire pays out to follow the tool (length = distance × (1 + slack)) and never
## reels back in by itself. Turn it off to hold the length fixed (a taut leash, a wrap).
@export var reel_out: bool = true
@export var min_length: float = 0.3
@export var max_length: float = 14.0
@export var gravity: Vector3 = Vector3(0.0, -9.8, 0.0)
@export_range(0.0, 10.0, 0.05) var drag: float = 1.6
@export_range(1, 40, 1) var iterations: int = 12
@export var ground_height: float = 0.01
@export var color: Color = Color(0.96, 0.96, 0.94, 1.0)

var solver: WireRopeSolver = WireRopeSolver.new()
var _mesh: ImmediateMesh = ImmediateMesh.new()
var _draw: MeshInstance3D
var _started: bool = false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	_draw = MeshInstance3D.new()
	_draw.name = "WireLines"
	_draw.mesh = _mesh
	_draw.material_override = mat
	_draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_draw)
	_sync_settings()
	restart()


## Re-lay the wire straight between the targets (for a fresh throw).
func restart() -> void:
	var a: Vector3 = start_target.global_position if start_target != null else global_position
	var b: Vector3 = end_target.global_position if end_target != null else a + Vector3.DOWN * min_length
	solver.segments = segments
	solver.reset(a, b, clampf(a.distance_to(b) * (1.0 + slack), min_length, max_length))
	_started = true
	_redraw()


## Kick the free wire near the tool end, e.g. on impact, so the hit travels down the string.
func impact(velocity_change: Vector3, spread: int = 6) -> void:
	solver.add_impulse(solver.points.size() - 2, velocity_change, spread)


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_sync_settings()
	solver.pin_start = start_target != null
	solver.pin_end = end_target != null
	if start_target != null:
		solver.start_anchor = start_target.global_position
	if end_target != null:
		solver.end_anchor = end_target.global_position
	if reel_out and start_target != null and end_target != null:
		var want: float = solver.start_anchor.distance_to(solver.end_anchor) * (1.0 + slack)
		solver.set_length(clampf(maxf(want, solver.length()), min_length, max_length))
	solver.step(delta)
	_redraw()


func _sync_settings() -> void:
	solver.gravity = gravity
	solver.drag = drag
	solver.iterations = iterations
	solver.ground_height = ground_height


func _redraw() -> void:
	_mesh.clear_surfaces()
	if solver.points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for p: Vector3 in solver.points:
		_mesh.surface_add_vertex(p)
	_mesh.surface_end()

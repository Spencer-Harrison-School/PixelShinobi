class_name TaijutsuReachOverlay
extends MeshInstance3D
## T-110 inspection overlay (Shader Lab): draws a player's taijutsu lock zones and real hit reach
## on the floor from the same data gameplay uses. Amber: the 225-degree facing-centered cone out to the
## move's pressure_reach R. Cyan: the full circle at lock_inner_fraction * R. White: the
## committed pressure lane (MeleeHitbox.pressure_box, wall-capped) while a strike is under way.
## Red ring: the locked enemy. T-120: green lines bound the front priority cone; magenta is the
## equipped tool's throw snap cone. Presentation only.

@export var cone_color: Color = Color(1.0, 0.72, 0.25)
@export var front_color: Color = Color(0.45, 1.0, 0.45)
@export var throw_color: Color = Color(1.0, 0.35, 0.9)
@export var inner_color: Color = Color(0.35, 0.85, 1.0)
@export var lane_color: Color = Color(1.0, 1.0, 1.0)
@export var lock_color: Color = Color(1.0, 0.3, 0.3)
@export var floor_height: float = 0.04
@export_range(8, 96) var segments: int = 48

var player: PlayerController
var _lines: ImmediateMesh = ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _lines
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material.render_priority = 20
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The move the overlay describes: the strike under way, else the next one in the chain.
func shown_move() -> TaijutsuMove:
	if player == null:
		return null
	if player.state == PlayerController.State.ATTACK and player.taijutsu.current_move != null:
		return player.taijutsu.current_move
	return TaijutsuSelector.chain_move(player.taijutsu_style, player.taijutsu.chain_position)


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	_lines.clear_surfaces()
	if not visible or player == null or not is_instance_valid(player):
		return
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	_draw_throw_snap()
	_draw_taijutsu()
	# An empty line surface is invalid; pad with a degenerate segment.
	_line(Vector3.ZERO, Vector3.ZERO, Color.TRANSPARENT)
	_lines.surface_end()


## T-120: the equipped tool's throw snap cone (magenta) and the snapped enemy during a throw.
func _draw_throw_snap() -> void:
	var tool: NinjaToolDef = player.tool_definition
	if tool == null or not tool.is_throw_move(tool.b_move) or tool.throw_snap_cone_degrees <= 0.0:
		return
	var throwing: bool = player.state == PlayerController.State.ATTACK and tool.is_throw_move(player.taijutsu.current_move)
	var dir: Vector3 = player._strike_aim if throwing else player.melee_direction()
	dir = Vector3(dir.x, 0.0, dir.z)
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.FORWARD
	var origin: Vector3 = player.global_position + Vector3.UP * floor_height
	var half: float = deg_to_rad(tool.throw_snap_cone_degrees * 0.5)
	var reach: float = tool.throw_snap_reach()
	_line(origin, origin + dir.rotated(Vector3.UP, half) * reach, throw_color)
	_line(origin, origin + dir.rotated(Vector3.UP, -half) * reach, throw_color)
	_arc(origin, dir, reach, -half, half, throw_color)
	if throwing and player._throw_target != null and is_instance_valid(player._throw_target):
		var at: Vector3 = player._throw_target.global_position
		at.y = origin.y
		_arc(at, Vector3.FORWARD, 0.45, -PI, PI, lock_color)


func _draw_taijutsu() -> void:
	var move: TaijutsuMove = shown_move()
	if move == null or not move.has_pressure():
		return
	var attacking: bool = player.state == PlayerController.State.ATTACK and player.taijutsu.current_move == move
	var origin: Vector3 = player._strike_origin if attacking else player.global_position
	var dir: Vector3 = player._strike_aim if attacking else player.melee_direction()
	dir = Vector3(dir.x, 0.0, dir.z)
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.FORWARD
	origin.y += floor_height
	var reach: float = move.pressure_reach
	var style: TaijutsuStyle = player.taijutsu_style
	var half_cone: float = deg_to_rad((style.lock_cone_degrees if style != null else 225.0) * 0.5)
	var inner: float = reach * (style.lock_inner_fraction if style != null else 0.5)
	# T-120: front priority cone (green): enemies inside it are chosen before any outside it.
	var half_front: float = deg_to_rad((style.lock_front_degrees if style != null else 90.0) * 0.5)
	if half_front > 0.0:
		_line(origin, origin + dir.rotated(Vector3.UP, half_front) * reach, front_color)
		_line(origin, origin + dir.rotated(Vector3.UP, -half_front) * reach, front_color)
	# Front cone: two edges and the far arc at R.
	_line(origin + dir.rotated(Vector3.UP, half_cone) * inner, origin + dir.rotated(Vector3.UP, half_cone) * reach, cone_color)
	_line(origin + dir.rotated(Vector3.UP, -half_cone) * inner, origin + dir.rotated(Vector3.UP, -half_cone) * reach, cone_color)
	_arc(origin, dir, reach, -half_cone, half_cone, cone_color)
	# Inner full circle at R/2.
	_arc(origin, dir, inner, -PI, PI, inner_color)
	# The committed pressure lane, exactly as the hit query uses it.
	if attacking:
		var box: Dictionary = MeleeHitbox.pressure_box(player._strike_origin, player._strike_aim, move, player._strike_reach)
		if not box.is_empty():
			var xform: Transform3D = box["transform"]
			var size: Vector3 = box["size"]
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = xform * Vector3(c.x * size.x * 0.5, 0.0, c.y * size.z * 0.5)
				corners.append(Vector3(p.x, origin.y, p.z))
			for i: int in 4:
				_line(corners[i], corners[(i + 1) % 4], lane_color)
		if player._lock_target != null and is_instance_valid(player._lock_target):
			var at: Vector3 = player._lock_target.global_position
			at.y = origin.y
			_arc(at, Vector3.FORWARD, 0.45, -PI, PI, lock_color)


func _line(a: Vector3, b: Vector3, color: Color) -> void:
	_lines.surface_set_color(color)
	_lines.surface_add_vertex(a)
	_lines.surface_set_color(color)
	_lines.surface_add_vertex(b)


func _arc(center: Vector3, dir: Vector3, radius: float, from: float, to: float, color: Color) -> void:
	var count: int = maxi(4, int(ceil(float(segments) * (to - from) / TAU)))
	for i: int in count:
		var a: Vector3 = center + dir.rotated(Vector3.UP, lerpf(from, to, float(i) / count)) * radius
		var b: Vector3 = center + dir.rotated(Vector3.UP, lerpf(from, to, float(i + 1) / count)) * radius
		_line(a, b, color)

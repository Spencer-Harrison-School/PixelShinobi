class_name ShaderLabToolsPreview
extends Node3D
## T-094: the Shader Lab's "Ninja Tools" mode.
##
## Left: the five tool models at true scale on a slow turntable. Right: a looping wire demo. The
## giant shuriken is thrown on its wire, curls around a post (the wire wraps it), bites into the
## post and whips the wire, then is pulled back to the hand. A kunai on a second wire arcs out and
## sticks in the ground, its wire settling on the floor.

const TOOL_PATHS: Array[String] = [
	"res://actors/tools/model/ninjato.glb",
	"res://actors/tools/model/jian.glb",
	"res://actors/tools/model/kunai.glb",
	"res://actors/tools/model/shuriken.glb",
	"res://actors/tools/model/giant_shuriken.glb",
]
const GIANT_PATH := "res://actors/tools/model/giant_shuriken.glb"
const KUNAI_PATH := "res://actors/tools/model/kunai.glb"

## Length of one demo loop, in seconds.
@export var loop_seconds: float = 6.0
## Turntable speed for the display rack, in radians per second.
@export var rack_spin: float = 0.7
@export var hand_position: Vector3 = Vector3(0.2, 1.3, 0.2)
@export var post_position: Vector3 = Vector3(2.6, 0.0, -0.7)
@export var post_radius: float = 0.14
@export var post_height: float = 1.9
@export var kunai_target: Vector3 = Vector3(2.4, 0.0, 1.3)

var _rack: Array[Node3D] = []
var _hand: Node3D
var _giant: Node3D
var _giant_wire_end: Node3D
var _giant_wire: WireRope
var _kunai: Node3D
var _kunai_wire_end: Node3D
var _kunai_wire: WireRope
var _t: float = 0.0
var _impacted: bool = false
var _kunai_landed: bool = false
var _profile: VisualStyleProfile


func setup(profile: VisualStyleProfile) -> void:
	_profile = profile
	_build()


## Jump the demo to a time in the loop (seconds) and run the wire up to it. For captures.
func seek(seconds: float) -> void:
	_restart_loop()
	var step: float = 1.0 / 60.0
	while _t < seconds:
		_advance(step)
		_giant_wire._physics_process(step)
		_kunai_wire._physics_process(step)


func _build() -> void:
	# Display rack: swords and kunai stand point up, shuriken stand on edge, all spinning.
	var xs: Array[float] = [-2.3, -1.95, -1.62, -1.35, -0.75]
	for i: int in range(TOOL_PATHS.size()):
		var tool: Node3D = _instance(TOOL_PATHS[i])
		if tool == null:
			continue
		var pivot := Node3D.new()
		pivot.name = "Rack%d" % i
		var is_star: bool = TOOL_PATHS[i].contains("shuriken")
		pivot.position = Vector3(xs[i], 1.0 if is_star else 0.32, 0.0)
		add_child(pivot)
		if is_star:
			tool.rotation.x = PI * 0.5
		pivot.add_child(tool)
		_rack.append(pivot)
	# Post the giant shuriken wraps around and bites into.
	var post := MeshInstance3D.new()
	post.name = "Post"
	var cyl := CylinderMesh.new()
	cyl.top_radius = post_radius
	cyl.bottom_radius = post_radius
	cyl.height = post_height
	post.mesh = cyl
	post.position = post_position + Vector3(0.0, post_height * 0.5, 0.0)
	var wood := StylizedMaterial.new()
	wood.base_color = Color(0.36, 0.25, 0.16)
	if _profile != null:
		wood.apply_profile(_profile)
	post.material_override = wood
	add_child(post)

	_hand = Node3D.new()
	_hand.name = "Hand"
	_hand.position = hand_position
	add_child(_hand)

	_giant = _instance(GIANT_PATH)
	add_child(_giant)
	_giant_wire_end = _giant.find_child("Wire", true, false) as Node3D
	_giant_wire = _make_wire("GiantWire", _giant_wire_end)
	for k: int in range(6):  # the wire wraps the post: stack of spheres along it
		var y: float = post_height * (float(k) + 0.5) / 6.0
		_giant_wire.solver.colliders.append(Vector4(post_position.x, y, post_position.z, post_radius + 0.015))

	_kunai = _instance(KUNAI_PATH)
	add_child(_kunai)
	_kunai_wire_end = _kunai.find_child("Wire", true, false) as Node3D
	_kunai_wire = _make_wire("KunaiWire", _kunai_wire_end)
	_restart_loop()


func _make_wire(wire_name: String, end: Node3D) -> WireRope:
	var wire := WireRope.new()
	wire.name = wire_name
	wire.start_target = _hand
	wire.end_target = end
	add_child(wire)
	return wire


func _instance(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("ShaderLabToolsPreview: missing %s" % path)
		return null
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	_stylize(node)
	return node


## Swap the imported glTF materials for the game's banded StylizedMaterial.
func _stylize(root: Node) -> void:
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := m as MeshInstance3D
		for s: int in range(mesh_instance.mesh.get_surface_count()):
			var src := mesh_instance.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			var mat := StylizedMaterial.new()
			# Metals keep their diffuse here: with no reflections to show, a metallic toon surface
			# goes black. A specular band gives the steel its glint instead.
			mat.base_color = src.albedo_color
			mat.specular_intensity = 0.8 if src.metallic > 0.5 else 0.0
			if _profile != null:
				mat.apply_profile(_profile)
			mesh_instance.set_surface_override_material(s, mat)


func _restart_loop() -> void:
	_t = 0.0
	_impacted = false
	_kunai_landed = false
	_place_giant(0.0)
	_place_kunai(0.0)
	_giant_wire.reel_out = true
	_giant_wire.restart()
	_kunai_wire.reel_out = true
	_kunai_wire.restart()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _giant == null:
		return
	for pivot: Node3D in _rack:
		pivot.rotation.y += rack_spin * delta
	_advance(delta)


func _advance(delta: float) -> void:
	_t += delta
	if _t >= loop_seconds:
		_restart_loop()
		return
	_place_giant(_t)
	_place_kunai(_t)


## Throw (0–1.5 s): out past the post and round behind it. Bite (1.5 s): stops dead in the post.
## Hold, then pull back to the hand (3.6–4.6 s), reeling the wire in.
func _place_giant(t: float) -> void:
	var bite: Vector3 = post_position + Vector3(-post_radius - 0.05, 1.15, 0.05)
	var spin: float = 0.0
	if t < 1.5:
		var f: float = t / 1.5
		var ease: float = 1.0 - pow(1.0 - f, 1.6)
		# Orbit the post: start at the hand, swing wide past it, come round the far side.
		var start_angle: float = PI * 0.95
		var angle: float = start_angle + ease * TAU * 1.0
		var radius: float = lerpf(post_position.distance_to(hand_position), post_radius + 0.25, ease)
		var orbit := Vector3(cos(angle), 0.0, sin(angle)) * radius
		var height: float = lerpf(hand_position.y, bite.y, ease) + sin(f * PI) * 0.35
		var p: Vector3 = post_position + orbit
		p.y = height
		_giant.position = hand_position.lerp(p, smoothstep(0.0, 0.12, f)) if f < 0.12 else p
		if f > 0.92:
			_giant.position = _giant.position.lerp(bite, (f - 0.92) / 0.08)
		spin = t * 26.0
		_giant.rotation = Vector3(0.18, spin, 0.0)
	elif t < 3.6:
		if not _impacted:
			_impacted = true
			_giant_wire.impact(Vector3(0.0, 2.5, 1.5))
		_giant.position = bite
		_giant.rotation = Vector3(0.18 + 0.03 * sin(t * 40.0) * maxf(0.0, 1.8 - t + 1.5), 1.5 * 26.0, 0.0)
	else:
		var f: float = clampf((t - 3.6) / 1.0, 0.0, 1.0)
		_giant.position = bite.lerp(hand_position, f * f * (3.0 - 2.0 * f))
		_giant.rotation = Vector3(0.18, 1.5 * 26.0 - (t - 3.6) * 22.0, 0.0)
		_giant_wire.reel_out = false
		var dist: float = _giant.position.distance_to(hand_position)
		_giant_wire.solver.set_length(maxf(_giant_wire.min_length, minf(_giant_wire.solver.length(), dist * 1.08)))


## Kunai: ballistic arc from the hand into the ground (0.4–1.3 s), wire settles; reset with the loop.
func _place_kunai(t: float) -> void:
	var f: float = clampf((t - 0.4) / 0.9, 0.0, 1.0)
	var start: Vector3 = hand_position + Vector3(0.0, 0.05, 0.25)
	var land: Vector3 = kunai_target + Vector3(0.0, 0.06, 0.0)
	var p: Vector3 = start.lerp(land, f)
	p.y += sin(f * PI) * 0.9
	var ahead: Vector3 = start.lerp(land, minf(f + 0.02, 1.0))
	ahead.y += sin(minf(f + 0.02, 1.0) * PI) * 0.9
	var dir: Vector3 = (ahead - p).normalized() if f < 1.0 else Vector3(0.45, -0.8, 0.2).normalized()
	_kunai.position = p
	_kunai.basis = _point_basis(dir)
	if f >= 1.0 and not _kunai_landed:
		_kunai_landed = true
		_kunai_wire.impact(Vector3(1.2, 1.5, 0.0), 8)


## Basis whose +Y (the blade) points along `dir`.
func _point_basis(dir: Vector3) -> Basis:
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length() < 1e-3:
		side = Vector3.RIGHT
	side = side.normalized()
	var fwd: Vector3 = side.cross(dir).normalized()
	return Basis(side, dir, fwd)

extends GutTest
## T-094: the shuriken wire's Verlet string.

const TICK: float = 1.0 / 60.0


func _solver(a: Vector3, b: Vector3, length: float = -1.0) -> WireRopeSolver:
	var s := WireRopeSolver.new()
	s.segments = 20
	s.reset(a, b, length)
	return s


func _run(s: WireRopeSolver, seconds: float) -> void:
	for _i: int in range(int(seconds / TICK)):
		s.step(TICK)


func test_pinned_ends_stay_on_their_anchors() -> void:
	var s := _solver(Vector3(0, 2, 0), Vector3(3, 2, 0), 4.0)
	_run(s, 1.0)
	assert_almost_eq(s.points[0], Vector3(0, 2, 0), Vector3.ONE * 1e-5)
	assert_almost_eq(s.points[s.points.size() - 1], Vector3(3, 2, 0), Vector3.ONE * 1e-5)


func test_slack_wire_sags_under_gravity_and_settles() -> void:
	var s := _solver(Vector3(0, 2, 0), Vector3(3, 2, 0), 4.0)
	_run(s, 4.0)
	var mid: Vector3 = s.points[s.segments / 2]
	assert_lt(mid.y, 1.4, "a 4 m wire between anchors 3 m apart hangs well below them")
	assert_lt(s.velocity(s.segments / 2, TICK).length(), 0.05, "drag settles it")


func test_wire_does_not_stretch_past_its_length() -> void:
	var s := _solver(Vector3(0, 2, 0), Vector3(1, 2, 0), 2.0)
	_run(s, 1.0)
	# Yank the end far away in one go and keep it there.
	s.pin_end = false
	s.add_impulse(s.segments, Vector3(30, 0, 0))
	_run(s, 0.5)
	assert_lt(s.current_length(), 2.0 * 1.03, "a string holds its length")
	assert_lt(s.points[0].distance_to(s.points[s.segments]), 2.0 * 1.03)


func test_slack_segments_do_not_push() -> void:
	# A straight wire whose ends move closer must buckle, not shove the ends apart.
	var s := _solver(Vector3(0, 1, 0), Vector3(2, 1, 0))
	s.gravity = Vector3.ZERO
	s.end_anchor = Vector3(1, 1, 0)
	_run(s, 0.2)
	assert_almost_eq(s.points[s.segments], Vector3(1, 1, 0), Vector3.ONE * 1e-5)


func test_released_end_keeps_flying() -> void:
	var s := _solver(Vector3(0, 1, 0), Vector3(1, 1, 0), 5.0)
	s.gravity = Vector3.ZERO
	for i: int in range(10):
		s.end_anchor = Vector3(1.0 + 0.1 * float(i + 1), 1, 0)
		s.step(TICK)
	s.pin_end = false
	var before: float = s.points[s.segments].x
	_run(s, 0.1)
	assert_gt(s.points[s.segments].x, before + 0.2, "momentum carries the end on after release")


func test_sudden_stop_whips_the_wire_forward() -> void:
	# The tool flies along +X, then stops dead (an impact): the wire behind it overshoots.
	var s := _solver(Vector3(0, 1, 0), Vector3(0.5, 1, 0), 6.0)
	s.gravity = Vector3.ZERO
	s.drag = 0.0
	for i: int in range(30):
		s.end_anchor = Vector3(0.5 + 0.15 * float(i + 1), 1, 0)
		s.step(TICK)
	var stop_x: float = s.end_anchor.x
	_run(s, 0.25)
	var furthest: float = -INF
	for p: Vector3 in s.points:
		furthest = maxf(furthest, p.x)
	assert_gt(furthest, stop_x + 0.05, "slack wire runs on past the stopped tool")


func test_wire_drapes_over_a_sphere() -> void:
	var s := _solver(Vector3(-1, 1, 0), Vector3(1, 1, 0), 3.0)
	s.colliders = [Vector4(0, 0.6, 0, 0.5)]
	_run(s, 3.0)
	for p: Vector3 in s.points:
		assert_gt(p.distance_to(Vector3(0, 0.6, 0)), 0.5 - 0.02, "no point inside the collider")


func test_ground_stops_the_wire() -> void:
	var s := _solver(Vector3(0, 0.5, 0), Vector3(1, 0.5, 0), 5.0)
	s.ground_height = 0.0
	_run(s, 3.0)
	for p: Vector3 in s.points:
		assert_gte(p.y, -1e-4)


func test_reel_out_changes_length() -> void:
	var s := _solver(Vector3.ZERO, Vector3(1, 0, 0))
	s.set_length(3.0)
	assert_almost_eq(s.length(), 3.0, 1e-6)


func test_wire_rope_node_follows_targets() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var hand := Node3D.new()
	var tool := Node3D.new()
	root.add_child(hand)
	root.add_child(tool)
	hand.position = Vector3(0, 1.2, 0)
	tool.position = Vector3(2, 1.2, 0)
	var wire := WireRope.new()
	wire.start_target = hand
	wire.end_target = tool
	root.add_child(wire)
	tool.position = Vector3(5, 1.2, 0)
	for _i: int in range(10):
		wire._physics_process(TICK)
	var pts: PackedVector3Array = wire.solver.points
	assert_almost_eq(pts[pts.size() - 1], Vector3(5, 1.2, 0), Vector3.ONE * 1e-4)
	assert_gte(wire.solver.length(), 5.0, "reels out to follow the tool")

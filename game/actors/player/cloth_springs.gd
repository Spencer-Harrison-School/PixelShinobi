class_name ClothSprings
extends Node
## Cloth follow-through for the Shinobi Mage (T-031), built on the model's Skeleton3D from a
## ClothSpringProfile: a SpringBoneSimulator3D for the scarf tails, and a ClothPanelModifier
## that swings the poncho panels on a clamped hinge so they never pass into the body. The
## authored clip stays the rest pose; the springs add lag, overshoot and settle on top. No
## mesh change and no addon.

@export var model_root: Node3D
@export var profile: ClothSpringProfile = preload("res://data/cloth/shinobi_cloth_springs.tres")
@export var enabled: bool = true:
	set(value):
		enabled = value
		if _simulator != null:
			_simulator.active = value
			if value:
				_simulator.reset()
		if _panels != null:
			_panels.active = value
			_panels.reset()

var _skeleton: Skeleton3D
var _simulator: SpringBoneSimulator3D
var _panels: ClothPanelModifier
var _last_position: Vector3


func _ready() -> void:
	# Run after the controller has moved the body this frame, so a teleport is seen before
	# the skeleton's modifiers run in the idle step.
	process_physics_priority = 100
	if model_root != null:
		bind_model(model_root)


func bind_model(root: Node3D) -> void:
	_clear()
	model_root = root
	if root == null or profile == null:
		return
	_skeleton = _find_skeleton(root)
	if _skeleton == null:
		push_warning("ClothSprings: no Skeleton3D under %s" % root.name)
		return
	# Simulate on the physics clock: the body moves once per physics tick, and springs fed a
	# target that only moves on some render frames twitch. The clips must be sampled on the
	# same clock, or render frames between ticks would show the pose without the cloth.
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	for anim: Node in root.find_children("*", "AnimationMixer", true, false):
		(anim as AnimationMixer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_simulator = build_simulator(_skeleton, profile)
	_simulator.active = enabled
	_skeleton.add_child(_simulator)
	if not profile.panels.is_empty():
		_panels = ClothPanelModifier.new()
		_panels.name = "ClothPanelModifier"
		_panels.setup(profile.panels)
		_panels.active = enabled
		_skeleton.add_child(_panels)
	_last_position = _skeleton.global_position if _skeleton.is_inside_tree() else Vector3.ZERO


## The simulator for `profile` on `skeleton`, not yet in the tree. Chains whose bones are
## missing are skipped with a warning.
static func build_simulator(skeleton: Skeleton3D, cloth: ClothSpringProfile) -> SpringBoneSimulator3D:
	var sim := SpringBoneSimulator3D.new()
	sim.name = "ClothSpringSimulator"
	var valid: Array[ClothSpringChain] = []
	for c: ClothSpringChain in cloth.chains:
		if c == null:
			continue
		if skeleton.find_bone(c.root_bone) < 0 or skeleton.find_bone(c.end_bone) < 0:
			push_warning("ClothSprings: chain %s names a missing bone" % c.id)
			continue
		valid.append(c)
	sim.setting_count = valid.size()
	for i: int in valid.size():
		var c: ClothSpringChain = valid[i]
		sim.set_root_bone_name(i, c.root_bone)
		sim.set_end_bone_name(i, c.end_bone)
		sim.set_extend_end_bone(i, c.tip_length > 0.0)
		sim.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
		sim.set_end_bone_length(i, c.tip_length)
		sim.set_stiffness(i, c.stiffness)
		sim.set_drag(i, c.drag)
		sim.set_gravity(i, c.gravity)
		sim.set_gravity_direction(i, c.gravity_direction)
		sim.set_radius(i, c.radius)
		sim.set_enable_all_child_collisions(i, true)
	for col: ClothSpringCollider in cloth.colliders:
		if col == null or skeleton.find_bone(col.bone) < 0:
			continue
		var capsule := SpringBoneCollisionCapsule3D.new()
		capsule.name = "Collider_%s" % col.bone
		capsule.bone_name = col.bone
		capsule.radius = col.radius
		capsule.mid_height = col.length
		capsule.position_offset = Vector3(0.0, col.start + col.length * 0.5, 0.0) + col.offset
		sim.add_child(capsule)
	return sim


func simulator() -> SpringBoneSimulator3D:
	return _simulator


func panel_modifier() -> ClothPanelModifier:
	return _panels


## Restart the springs from the current animated pose (respawn, cutscene cut, model swap).
func reset() -> void:
	if _simulator != null:
		_simulator.reset()
	if _panels != null:
		_panels.reset()
	if _skeleton != null and _skeleton.is_inside_tree():
		_last_position = _skeleton.global_position


func _physics_process(_delta: float) -> void:
	if _skeleton == null or not _skeleton.is_inside_tree():
		return
	var pos: Vector3 = _skeleton.global_position
	if profile != null and pos.distance_to(_last_position) > profile.teleport_reset_distance:
		reset()
	_last_position = pos


func _clear() -> void:
	if _simulator != null and is_instance_valid(_simulator):
		_simulator.queue_free()
	_simulator = null
	if _panels != null and is_instance_valid(_panels):
		_panels.queue_free()
	_panels = null
	_skeleton = null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

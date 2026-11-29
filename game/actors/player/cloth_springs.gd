class_name ClothSprings
extends Node
## Soft cloth for the Ronin's coat panels and scarf pennons (T-069), built on the model's
## Skeleton3D from a ClothSpringProfile as one ClothChainModifier. The authored clip is the pose
## the cloth is pulled toward; the modifier adds the drag, swing and settle on top. No mesh
## change and no addon.

@export var model_root: Node3D
@export var profile: ClothSpringProfile = preload("res://data/cloth/shinobi_cloth_springs.tres")
@export var enabled: bool = true:
	set(value):
		enabled = value
		if _chains != null:
			_chains.active = value
			_chains.reset()

var _skeleton: Skeleton3D
var _chains: ClothChainModifier
var _last_position: Vector3


func _ready() -> void:
	# Run after the controller has moved the body this frame, so a teleport is seen before
	# the skeleton's modifiers run.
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
	# Simulate on the physics clock: the body moves once per physics tick, and cloth fed a
	# target that only moves on some render frames twitches. The clips must be sampled on the
	# same clock, or render frames between ticks would show the pose without the cloth.
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	for anim: Node in root.find_children("*", "AnimationMixer", true, false):
		(anim as AnimationMixer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_chains = ClothChainModifier.new()
	_chains.name = "ClothChainModifier"
	_chains.setup(profile)
	_chains.active = enabled
	_skeleton.add_child(_chains)
	_last_position = _skeleton.global_position if _skeleton.is_inside_tree() else Vector3.ZERO


func chain_modifier() -> ClothChainModifier:
	return _chains


## Restart the cloth from the current animated pose (respawn, cutscene cut, model swap).
func reset() -> void:
	if _chains != null:
		_chains.reset()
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
	if _chains != null and is_instance_valid(_chains):
		_chains.queue_free()
	_chains = null
	_skeleton = null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

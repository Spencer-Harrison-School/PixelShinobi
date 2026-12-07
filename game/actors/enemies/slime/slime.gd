class_name Slime
extends Grunt

@export var slime_profile: SlimeVisualProfile = preload("res://data/enemies/slime/green.tres")
var jelly: SlimeVisual
var actor_delta: float = 0.0
var previous_sweep: float = 0.0
var warning: SlimeSwipeWarning

func _ready() -> void:
	super._ready()
	for child: Node in visual.get_children():
		if child is Node3D:
			(child as Node3D).hide()
	var collision: CollisionShape3D = $CollisionShape3D
	var capsule: CapsuleShape3D = collision.shape as CapsuleShape3D
	capsule.height = maxf(slime_profile.height, capsule.radius * 2.0)
	collision.position.y = capsule.height * 0.5
	var shadow: MeshInstance3D = $ContactShadow
	var plane: QuadMesh = shadow.mesh.duplicate() as QuadMesh
	plane.size = Vector2.ONE * slime_profile.shadow_radius * 2.0
	shadow.mesh = plane
	jelly = SlimeVisual.new()
	visual.add_child(jelly)
	jelly.build(slime_profile, false)
	_setup_warning()
	_update_visual()

func _advance_actor_clock(delta: float) -> float:
	var rate: float = super._advance_actor_clock(delta)
	actor_delta = delta * rate
	return rate

func _update_visual() -> void:
	super._update_visual()
	if jelly == null:
		return
	var tint: Color = slime_profile.body_color
	if has_status(&"burning"):
		tint = tint.lerp(profile.burn_color, 0.5)
	elif has_status(&"soaked"):
		tint = tint.lerp(profile.soaked_color, 0.4)
	if state == State.WINDUP:
		tint = tint.lerp(profile.telegraph_color, 0.35)
	jelly.advance(actor_delta, Vector2(velocity.x, velocity.z).length() / maxf(definition.move_speed, 0.01), hit_flash, tint)
	actor_delta = 0.0
	var phase: EnemyAttackPose.Phase = attack_phase()
	if phase != EnemyAttackPose.Phase.NONE:
		# Slime deformation replaces the capsule's upright-arm pose.
		visual.position = Vector3.ZERO
		visual.rotation = Vector3.ZERO
		visual.scale = Vector3.ONE
	jelly.set_swipe(definition, phase, attack_progress())
	if state != State.LUNGE:
		previous_sweep = 0.0
	if warning != null:
		warning.sample(phase, attack_progress())


func _setup_warning() -> void:
	warning = SlimeSwipeWarning.new()
	add_child(warning)
	warning.build(definition)

func _try_attack() -> void:
	var progress: float = attack_progress()
	var from: float = previous_sweep
	previous_sweep = progress
	if _attack_hit or not is_instance_valid(target):
		return
	if not SlimeSwipe.connects(target.global_position - global_position, _direction, from, progress, definition):
		return
	if definition.attack_clearance_height > 0.0 and target.has_method("get_jump_height") and float(target.call("get_jump_height")) >= definition.attack_clearance_height:
		return
	_attack_hit = true
	if target.has_method("is_invulnerable") and target.call("is_invulnerable"):
		return
	var hit: Dictionary = Hit.make(definition.attack_damage, Vector3.ZERO, [], self, definition.element, global_position)
	hit["clearance_height"] = definition.attack_clearance_height
	attack_landed.emit(target, hit)
	if target.has_method("take_hit"):
		target.call("take_hit", hit)

func _cancel_attack_presentation() -> void:
	super._cancel_attack_presentation()
	previous_sweep = 0.0
	if warning != null:
		warning.hide()
	if jelly != null:
		jelly.set_swipe(definition, EnemyAttackPose.Phase.NONE, 0.0)

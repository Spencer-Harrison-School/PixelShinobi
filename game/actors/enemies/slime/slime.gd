class_name Slime
extends Grunt

@export var slime_profile: SlimeVisualProfile = preload("res://data/enemies/slime/green.tres")
var jelly: SlimeVisual
var actor_delta: float = 0.0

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

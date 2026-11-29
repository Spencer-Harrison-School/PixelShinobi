class_name EnemyReactionLab
extends CombatAnimationLab

const HEAVY: EnemyDef = preload("res://data/enemies/heavy_dummy.tres")
const STANDARD: EnemyDef = preload("res://data/enemies/grunt.tres")
const CAPSULE: PackedScene = preload("res://actors/enemies/grunt.tscn")

var _heavy: bool = true


func _build_target() -> void:
	target = CAPSULE.instantiate() as Grunt
	target.definition = (HEAVY if _heavy else STANDARD).duplicate() as EnemyDef
	target.definition.max_health = 10000.0
	if _heavy:
		target.profile = target.profile.duplicate() as GruntProfile
		target.profile.body_color = Color("88669e")
	target.target = player
	target.position = Vector3(0.65, 0.0, 0.0)
	world.add_child(target)
	_set_target_ai(not _freeze_target)


func _build_ui() -> void:
	super._build_ui()
	# Keep the player on the floor while measuring follow-up reach against the capsule.
	player.collision_mask &= ~MeleeHitbox.ENEMIES_LAYER_MASK
	var variant := CheckButton.new()
	variant.text = "Heavy dummy"
	variant.button_pressed = _heavy
	variant.toggled.connect(func(enabled: bool) -> void:
		_heavy = enabled
		_reset())
	_style_picker.get_parent().add_child(variant)

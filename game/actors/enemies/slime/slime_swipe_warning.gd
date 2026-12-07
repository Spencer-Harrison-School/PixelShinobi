class_name SlimeSwipeWarning
extends MeshInstance3D

var definition: EnemyDef
var surface: ShaderMaterial

func build(value: EnemyDef) -> void:
	definition = value
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (definition.swipe_tip_radius + definition.swipe_arm_radius) * 2.0
	mesh = plane
	surface = ShaderMaterial.new()
	surface.shader = preload("res://render/shaders/slime/swipe_warning.gdshader")
	surface.set_shader_parameter("reach", definition.swipe_tip_radius)
	surface.set_shader_parameter("inner_radius", definition.swipe_inner_radius)
	surface.set_shader_parameter("arm_radius", definition.swipe_arm_radius)
	surface.set_shader_parameter("half_angle", definition.swipe_half_angle)
	material_override = surface
	position.y = 0.026
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func sample(phase: EnemyAttackPose.Phase, progress: float) -> void:
	visible = phase in [EnemyAttackPose.Phase.WINDUP, EnemyAttackPose.Phase.ACTIVE]
	surface.set_shader_parameter("fill", progress)
	surface.set_shader_parameter("active", phase == EnemyAttackPose.Phase.ACTIVE)
	surface.set_shader_parameter("sweep_angle", SlimeSwipe.sample(definition, phase, progress)["angle"])

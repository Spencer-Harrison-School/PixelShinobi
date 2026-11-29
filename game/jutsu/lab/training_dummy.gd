class_name TrainingDummy
extends CharacterBody3D
## A stand-in enemy for the Jutsu Lab until T-007's grunt lands. It takes hits the way enemies
## should (Hit + StatusSet), slides from knockback, and shows its health and statuses.

signal hit_taken(hit: Dictionary)

@export var max_health: float = 100.0
@export var friction: float = 18.0
@export var gravity: float = 24.0

var health: float
var statuses := StatusSet.new()
var _label: Label3D
@export var style_profile: VisualStyleProfile

var _mat: StylizedMaterial
var _flash: float = 0.0


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = JutsuShape.LAYER_ENEMIES
	collision_mask = JutsuShape.LAYER_WORLD
	health = max_health
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.4
	cap_mesh.height = 1.6
	_mat = StylizedMaterial.new()
	_mat.apply_profile(style_profile)
	cap_mesh.material = _mat
	mesh.mesh = cap_mesh
	mesh.position.y = 0.8
	add_child(mesh)
	_label = Label3D.new()
	_label.position.y = 2.1
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.01
	_label.font_size = 28
	_label.outline_size = 8
	add_child(_label)
	_refresh()


func take_hit(hit: Dictionary) -> void:
	health -= Hit.damage_of(hit)
	velocity += Hit.knockback_of(hit)
	statuses.apply_hit(hit)
	_flash = 0.1
	hit_taken.emit(hit)
	if health <= 0.0:
		health = max_health
	_refresh()


func _physics_process(delta: float) -> void:
	var dot := statuses.tick(delta)
	if dot > 0.0:
		health -= dot
		if health <= 0.0:
			health = max_health
	_flash = maxf(0.0, _flash - delta)
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, friction * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	_refresh()


func _refresh() -> void:
	if _label == null:
		return
	var names: PackedStringArray = []
	for id in statuses.ids():
		names.append("%s %.1f" % [id, statuses.remaining(id)])
	_label.text = "%d HP\n%s" % [ceili(health), " ".join(names)]
	var c := Color(0.55, 0.55, 0.6)
	if statuses.has(StatusSet.BURNING):
		c = Color(1.0, 0.45, 0.2)
	elif statuses.has(StatusSet.STUNNED):
		c = Color(1.0, 0.9, 0.3)
	elif statuses.has(StatusSet.SOAKED):
		c = Color(0.35, 0.6, 1.0)
	_mat.base_color = Color.WHITE if _flash > 0.0 else c

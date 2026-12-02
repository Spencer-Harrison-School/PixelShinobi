class_name TrainingDummy
extends CharacterBody3D
## A minimal stand-in enemy for tests. It resolves hits the way enemies should
## (docs/tech/combat-model.md §2: damage, stacks, knockback, crowd control and statuses, then
## a report to the source), slides from knockback, and shows its health and statuses.

signal hit_taken(hit: Dictionary)

@export var max_health: float = 100.0
@export var friction: float = 18.0
@export var gravity: float = 24.0

var combat_voice: CombatVoice
var health: float
var statuses := StatusSet.new()
var control := EnemyControl.new()
var stacks := EnhancementStacks.new()
var _label: Label3D
var _pips: StackPips
@export var style_profile: VisualStyleProfile

var _mat: StylizedMaterial
var _flash: float = 0.0


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = JutsuShape.LAYER_ENEMIES
	collision_mask = JutsuShape.LAYER_WORLD
	combat_voice = CombatVoice.new()
	add_child(combat_voice)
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
	_pips = StackPips.attach(self, 2.5, stacks.profile.max_stacks)
	_refresh()


## The dummy never dies: health refills at 0, so `killed` is always false.
func take_hit(hit: Dictionary) -> void:
	var result: Dictionary = { HitResolution.HIT_CLASS: Hit.class_of(hit), HitResolution.KILLED: false }
	combat_voice.hurt(Hit.damage_of(hit))
	health -= Hit.damage_of(hit)
	result.merge(stacks.register_hit(hit), true)
	result[HitResolution.STACK_ID] = stacks.stack_id
	if control.takes_knockback():
		velocity += Hit.knockback_of(hit)
	HitResolution.apply_statuses(hit, statuses, control)
	if not control.takes_knockback():
		velocity = Vector3.ZERO
	_flash = 0.1
	hit_taken.emit(hit)
	if health <= 0.0:
		health = max_health
	result[HitResolution.CONTROL] = control.control_state()
	_refresh()
	HitResolution.report(self, hit, result)


func has_status(status: StringName) -> bool:
	match status:
		StatusSet.STUNNED:
			return control.is_stunned()
		StatusSet.TRAPPED:
			return control.is_trapped()
	return statuses.has(status)


func _physics_process(delta: float) -> void:
	control.tick(delta)
	stacks.tick(delta)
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
	if control.is_trapped():
		names.append("trapped %.1f" % control.trap_remaining)
	if control.is_stunned():
		names.append("stunned %.1f" % control.stun_remaining)
	_label.text = "%d HP\n%s" % [ceili(health), " ".join(names)]
	if _pips != null:
		_pips.show_stacks(stacks.count, stacks.color)
	var c := Color(0.55, 0.55, 0.6)
	if statuses.has(StatusSet.BURNING):
		c = Color(1.0, 0.45, 0.2)
	elif control.is_stunned() or control.is_trapped():
		c = Color(1.0, 0.9, 0.3)
	elif statuses.has(StatusSet.SOAKED):
		c = Color(0.35, 0.6, 1.0)
	_mat.base_color = Color.WHITE if _flash > 0.0 else c

class_name EncounterDirector
extends Node3D
## Configure wave counts and EnemyDefs, then connect lock_changed to the room.
## Enemies removed without died() also release their slot, avoiding locked rooms.

signal lock_changed(locked: bool)
signal wave_started(index: int, count: int)
signal room_cleared

@export var enemy_definitions: Array[EnemyDef] = []
@export var wave_counts: Array[int] = [10, 15, 20]
@export var spawn_points: Array[Vector3] = []
@export var spawn_radius: float = 7.0
@export var wave_delay: float = 1.0
@export var auto_start: bool = true
@export var target: Node3D
@export var room: Node

var running: bool = false
var wave_index: int = -1
var _alive: Dictionary[int, Node3D] = {}
var _delay: float = 0.0
var _waiting: bool = false


func _ready() -> void:
	if room == null and get_parent().has_method("set_encounter_locked"):
		room = get_parent()
	if room != null and room.has_method("set_encounter_locked"):
		lock_changed.connect(Callable(room, "set_encounter_locked"))
	if auto_start:
		start.call_deferred()


func start() -> bool:
	if running:
		return false
	for definition: EnemyDef in enemy_definitions:
		if definition == null or definition.scene == null:
			push_error("Encounter requires EnemyDefs with scenes")
			return false
	if enemy_definitions.is_empty():
		push_error("Encounter requires at least one EnemyDef")
		return false
	running = true
	wave_index = -1
	lock_changed.emit(true)
	_spawn_wave()
	return true


func _physics_process(delta: float) -> void:
	if running and _waiting:
		_delay -= delta
		if _delay <= 0.0:
			_waiting = false
			_spawn_wave()


func _spawn_wave() -> void:
	wave_index += 1
	while wave_index < wave_counts.size() and wave_counts[wave_index] <= 0:
		wave_index += 1
	if wave_index >= wave_counts.size():
		running = false
		lock_changed.emit(false)
		room_cleared.emit()
		return
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
	var count: int = wave_counts[wave_index]
	for index: int in count:
		var definition: EnemyDef = enemy_definitions[index % enemy_definitions.size()]
		var instance: Node = definition.scene.instantiate()
		var enemy: Grunt = instance as Grunt
		if enemy == null:
			push_error("Encounter's melee scene must use Grunt")
			instance.free()
			continue
		enemy.definition = definition
		enemy.target = target
		var offset: Vector3
		if spawn_points.is_empty():
			var angle: float = TAU * index / count
			offset = Vector3(cos(angle), 0.1, sin(angle)) * Vector3(spawn_radius, 1.0, spawn_radius)
		else:
			offset = spawn_points[index % spawn_points.size()]
		enemy.position = offset
		var enemy_id: int = enemy.get_instance_id()
		_alive[enemy_id] = enemy
		enemy.died.connect(func(_position: Vector3) -> void: _release_enemy(enemy_id))
		enemy.tree_exited.connect(_release_enemy.bind(enemy_id), CONNECT_ONE_SHOT)
		add_child(enemy)
	wave_started.emit(wave_index, _alive.size())
	if _alive.is_empty():
		_schedule_next_wave()


func _release_enemy(enemy_id: int) -> void:
	if not _alive.has(enemy_id):
		return
	_alive.erase(enemy_id)
	if running and _alive.is_empty():
		_schedule_next_wave()


func _schedule_next_wave() -> void:
	_waiting = true
	_delay = maxf(0.0, wave_delay)


func living_count() -> int:
	return _alive.size()

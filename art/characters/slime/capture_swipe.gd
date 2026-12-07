extends SceneTree
## T-129 focused regression checks through real slime actors in the approved scenes.
class Victim extends Node3D:
	var hits: int = 0
	var jump_height: float = 0.0
	var invulnerable: bool = false
	func get_jump_height() -> float:
		return jump_height
	func is_invulnerable() -> bool:
		return invulnerable
	func take_hit(_hit: Dictionary) -> void:
		hits += 1

var folder: String
var world: Node3D
var victim: Victim
var definition: EnemyDef

func _initialize() -> void:
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame

func _image(name: String) -> void:
	await _frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name))

func _enemy() -> Slime:
	var enemy: Slime = definition.scene.instantiate() as Slime
	enemy.definition = definition
	enemy.target = victim
	enemy.position = Vector3.ZERO
	world.add_child(enemy)
	return enemy

func _run() -> void:
	folder = ProjectSettings.globalize_path("res://../art/characters/slime/swipe_evidence")
	DirAccess.make_dir_recursive_absolute(folder)
	definition = load("res://data/enemies/slime/green_enemy.tres") as EnemyDef
	assert(SlimeSwipe.connects(Vector3(0.0, 0.0, 1.4), Vector3.BACK, 0.0, 1.0, definition))
	assert(not SlimeSwipe.connects(Vector3(0.0, 0.0, 3.0), Vector3.BACK, 0.0, 1.0, definition))
	assert(not SlimeSwipe.connects(Vector3(0.0, 0.0, -1.4), Vector3.BACK, 0.0, 1.0, definition))
	assert(not SlimeSwipe.connects(Vector3(0.0, 0.0, 1.4), Vector3.BACK, 0.0, 0.1, definition))
	print("SWIPE swept geometry PASS reach rear early-angle and full-frame crossing")
	var lab: Node = load("res://render/shader_lab.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	await _frames(35)
	var controller: ShaderLabController = lab.get_node("WorldViewport/LabWorld")
	controller.set_model_mode(ShaderLabController.ModelMode.SLIMES)
	controller._is_playing = false
	controller.set_ui_visible(false)
	var camera: ThirdPersonCamera = controller.camera_controller as ThirdPersonCamera
	camera.arm_length = 4.8
	camera.focus_height = 0.55
	camera.orbit_pitch = 0.35
	camera.orbit_yaw = 0.2
	for index: int in range(1, 3):
		controller._slime_previews[index].hide()
	controller._slime_previews[0].position.x = 0.0
	controller._slime_warnings[0].position.x = 0.0
	var poses: Array[Dictionary] = [
		{"name": "01_windup", "phase": EnemyAttackPose.Phase.WINDUP, "progress": 0.8},
		{"name": "02_sweep_start", "phase": EnemyAttackPose.Phase.ACTIVE, "progress": 0.0},
		{"name": "03_sweep_middle", "phase": EnemyAttackPose.Phase.ACTIVE, "progress": 0.5},
		{"name": "04_sweep_end", "phase": EnemyAttackPose.Phase.ACTIVE, "progress": 1.0},
		{"name": "05_recovery", "phase": EnemyAttackPose.Phase.RECOVERY, "progress": 0.5}]
	for pose: Dictionary in poses:
		controller._slime_previews[0].set_swipe(definition, pose["phase"], pose["progress"])
		controller._slime_warnings[0].sample(pose["phase"], pose["progress"])
		await _image(pose["name"] + ".png")
	lab.queue_free()
	await _frames(4)
	var arena: Node = load("res://rooms/arena_main.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await _frames(30)
	world = arena.get_node("WorldViewport/ArenaWorld")
	world.get_node("EncounterDirector").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.queue_free()
	await _frames(3)
	victim = Victim.new()
	world.add_child(victim)
	victim.position = Vector3(0.0, 0.0, 1.4)
	var enemy: Slime = _enemy()
	await _wait(0.3)
	assert(enemy.state == Grunt.State.WINDUP)
	var locked: Vector3 = enemy._direction
	victim.position.x = 0.1
	await _wait(0.1)
	assert(enemy._direction == locked, "Attack direction retargeted during warning")
	enemy.time_scale_channel.set_rate(&"swipe_test", 0.0)
	var progress: float = enemy.attack_progress()
	await _wait(0.1)
	assert(enemy.attack_progress() == progress)
	enemy.time_scale_channel.clear(&"swipe_test")
	await _wait(0.7)
	assert(victim.hits == 1, "Expected one hit per swipe")
	await _image("06_arena_recovery.png")
	enemy.queue_free()
	await _frames(3)
	victim.hits = 0
	victim.jump_height = definition.attack_clearance_height
	enemy = _enemy()
	await _wait(1.1)
	assert(victim.hits == 0, "Cleared low swipe still hit")
	enemy.queue_free()
	await _frames(3)
	victim.jump_height = 0.0
	victim.position = Vector3(0.0, 0.0, 1.4)
	enemy = _enemy()
	await _wait(0.25)
	victim.position = Vector3(0.0, 0.0, 3.0)
	await _wait(0.9)
	assert(victim.hits == 0, "Whiff hit out-of-range target")
	enemy.queue_free()
	await _frames(3)
	victim.position = Vector3(0.0, 0.0, 1.4)
	enemy = _enemy()
	await _wait(0.2)
	enemy.take_hit(Hit.make(0.0, Vector3.ZERO, [{"id": StatusSet.STUNNED, "duration": 1.5}]))
	await _wait(0.9)
	assert(victim.hits == 0 and not enemy.warning.visible, "Interrupt left active swipe")
	enemy.queue_free()
	await _frames(3)
	enemy = _enemy()
	await _wait(0.2)
	enemy.take_hit(Hit.make(999.0))
	assert(not enemy.warning.visible, "Death left warning visible")
	await _wait(0.1)
	assert(not is_instance_valid(enemy), "Dead slime remained in tree")
	victim.hits = 0
	victim.position = Vector3(0.0, 0.0, 1.4)
	enemy = _enemy()
	await _wait(0.25)
	victim.position = Vector3(0.0, 0.0, 3.2)
	await _wait(0.48)
	victim.position = Vector3(0.0, 0.0, 1.4)
	await _wait(0.35)
	assert(victim.hits == 1, "Target entering active arc was missed")
	enemy.queue_free()
	await _frames(3)
	victim.hits = 0
	enemy = _enemy()
	var second: Slime = _enemy()
	second.position.x = 0.8
	await _wait(1.1)
	assert(victim.hits == 2, "Two attackers should each hit once")
	enemy.queue_free()
	second.queue_free()
	await _frames(3)
	victim.hits = 0
	victim.invulnerable = true
	enemy = _enemy()
	await _wait(1.1)
	assert(victim.hits == 0, "Invulnerable victim took swipe damage")
	print("SWIPE actor PASS direction-lock hitstop one-hit clearance whiff stun death crossing two-attackers invulnerability")
	quit()

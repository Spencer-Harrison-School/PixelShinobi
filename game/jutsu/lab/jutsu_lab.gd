extends Node3D
## Jutsu Lab: the test room with static-button jutsu casting and Chakra Word weaving (T-072).
##   godot --path game res://jutsu/lab/jutsu_lab.tscn
## Press LB/Q/1 (Wall) or RB/E/2 (Infusion) to cast directly; weave with RT (+ LT for Empowered)
## to activate the active nature's Chakra Word buff.
## Keys: N / D-pad right = next nature, R / D-pad up = next rank (C, B, A),
## T / D-pad down = reset the training dummies.

const ROOM := preload("res://rooms/test_room.tscn")
const NATURE_DIR := "res://data/natures/"
const JUTSU_DIR := "res://data/jutsu/"
const WORD_DIR := "res://data/chakra_words/"
const RANK_NAMES: PackedStringArray = ["C", "B", "A"]
## Dummy positions relative to the player's start.
const DUMMY_OFFSETS: Array[Vector3] = [
	Vector3(0, 0, -5), Vector3(1.2, 0, -6), Vector3(-1.2, 0, -6.5),
	Vector3(4, 0, -3), Vector3(-4, 0, -3),
]

var natures: Array[Nature] = []
var carried: Array[JutsuDef] = []
var chakra_words: Array[ChakraWordDef] = []
var nature_index: int = 0
var rank: int = 1

var _room: TestRoom
var _player: Node3D
var _weave: WeaveInput
var _spawner: JutsuSpawner
var _dummies: Array[TrainingDummy] = []
var _hud: Label
var _last: String = "Press LB/Q (Wall) or RB/E (Infusion), or weave a Chakra Word."


func _ready() -> void:
	GameInput.ensure_actions()
	natures.assign(_load_all(NATURE_DIR))
	carried.assign(_load_all(JUTSU_DIR))
	chakra_words.assign(_load_all(WORD_DIR))
	_room = ROOM.instantiate() as TestRoom
	add_child(_room)
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	_weave = WeaveInput.new()
	_weave.name = "WeaveInput"
	add_child(_weave)
	_weave.weave_released.connect(_on_weave_released)
	_weave.weave_cancelled.connect(func() -> void: _last = "Weave cancelled.")
	_spawner = JutsuSpawner.new()
	_spawner.world = _room.room_world
	add_child(_spawner)
	_reset_dummies()
	var layer := CanvasLayer.new()
	_hud = Label.new()
	_hud.position = Vector2(24, 24)
	_hud.add_theme_font_size_override("font_size", 28)
	_hud.add_theme_constant_override("outline_size", 8)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	add_child(layer)


func _load_all(dir: String) -> Array:
	var out: Array = []
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with(".tres"):
			out.append(load(dir + f))
	return out


func nature() -> Nature:
	return natures[nature_index] if not natures.is_empty() else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if _matches(event, KEY_N, JOY_BUTTON_DPAD_RIGHT):
		nature_index = (nature_index + 1) % maxi(natures.size(), 1)
	elif _matches(event, KEY_R, JOY_BUTTON_DPAD_UP):
		rank = rank % RANK_NAMES.size() + 1
	elif _matches(event, KEY_T, JOY_BUTTON_DPAD_DOWN):
		_reset_dummies()
	elif event.is_action_pressed(GameInput.JUTSU_1):
		_cast_slot(0)
	elif event.is_action_pressed(GameInput.JUTSU_2):
		_cast_slot(1)


func _cast_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= carried.size():
		return
	var jutsu: JutsuDef = carried[slot_index]
	var cast := JutsuCast.create(jutsu, nature(), rank)
	cast.caster = _player
	cast.origin = _player.global_position
	cast.aim = _player.get("aim") if _player.get("aim") is Vector3 else Vector3.FORWARD
	var shape := _spawner.spawn(cast)
	_last = "%s %s (%s)" % [nature().display_name, jutsu.display_name, RANK_NAMES[rank - 1]] \
			if shape else "%s has no shape scene" % jutsu.display_name


func _matches(event: InputEvent, key: Key, button: JoyButton) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == key
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == button
	return false


func _on_weave_released(result: WeaveResult) -> void:
	var available: Array[ChakraWordDef] = ChakraWordMatcher.words_for_nature(nature(), chakra_words)
	var r := ChakraWordMatcher.match_weave(result, available)
	match r.outcome:
		ChakraWordMatcher.Outcome.NONE:
			return
		ChakraWordMatcher.Outcome.FIZZLE:
			_last = "FIZZLE  %s" % result.describe()
			return
	_last = "%s %s (%s)" % [
		nature().display_name,
		r.word.display_name,
		"EMPOWERED" if r.empowered else "ACTIVE",
	]


func _reset_dummies() -> void:
	for d in _dummies:
		if is_instance_valid(d):
			d.queue_free()
	_dummies.clear()
	var base := _player.global_position if _player else Vector3.ZERO
	for off in DUMMY_OFFSETS:
		var d := TrainingDummy.new()
		d.style_profile = _room.style_profile
		_room.room_world.add_child(d)
		d.global_position = Vector3(base.x + off.x, 0.1, base.z + off.z)
		_dummies.append(d)


func _process(_delta: float) -> void:
	var n := nature()
	var signs := ""
	if _weave.is_weaving():
		signs = "  weaving: %s" % Sign.sequence_to_string(_weave.signs_for(WeaveInput.Hand.RIGHT))
	_hud.text = "Nature: %s   Rank: %s   [N] nature  [R] rank  [T] reset dummies\n%s%s" % [
		n.display_name if n else "?", RANK_NAMES[rank - 1], _last, signs]

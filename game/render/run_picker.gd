class_name RunPicker
extends VBoxContainer
## Shared run selections (nature, style, tool) for the Shader Lab and the arena F2 panel.
signal nature_selected(value: Nature)
signal style_selected(value: TaijutsuStyle)

const NATURES: Array[Nature] = [preload("res://data/natures/fire.tres"), preload("res://data/natures/water.tres"), preload("res://data/natures/lightning.tres")]
## T-127: Wind Step is dropped from play for now (its data and clips stay dormant).
const STYLES: Array[TaijutsuStyle] = [preload("res://data/taijutsu/gentle_palm.tres")]
## T-120: the giant shuriken is dropped from play for now (its code and data stay dormant).
const TOOL_IDS: Array[StringName] = [&"kunai", &"shuriken", &"sword"]
const TOOL_NAMES: Array[String] = ["Kunai", "Shuriken", "Sword"]
var player: PlayerController
var nature_option: OptionButton
var style_option: OptionButton
var tool_option: OptionButton
## True while the picker was entered on purpose (Start / F3, or the arena drawer opening it).
## Focus that a mouse click leaves behind is dropped on the next controller input, so the left
## stick moves the player instead of walking through the options (T-107).
var pad_selecting: bool = false

func _ready() -> void:
	name = "RunPicker"
	add_to_group(&"gameplay_input_blockers")
	var title := Label.new()
	title.text = "RUN PICKS"
	add_child(title)
	nature_option = _option("Nature")
	for value: Nature in NATURES:
		nature_option.add_item(value.display_name)
	style_option = _option("Style")
	for value: TaijutsuStyle in STYLES:
		style_option.add_item(value.display_name)
	tool_option = _option("Tool")
	for label: String in TOOL_NAMES:
		tool_option.add_item(label)
	nature_option.item_selected.connect(select_nature)
	style_option.item_selected.connect(select_style)
	tool_option.item_selected.connect(select_tool)
	var hint := Label.new()
	hint.text = "Controller: Start (or F3) to pick with the pad."
	hint.add_theme_font_size_override("font_size", 11)
	add_child(hint)
	_process(0.0)

func _option(label: String) -> OptionButton:
	var row := HBoxContainer.new()
	add_child(row)
	var text := Label.new()
	text.text = label
	text.custom_minimum_size.x = 55.0
	row.add_child(text)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.focus_mode = Control.FOCUS_ALL
	row.add_child(option)
	return option

var _bound_player: PlayerController

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as PlayerController
	if player == null or nature_option == null:
		return
	if player != _bound_player:
		_bind_player_signals(player)
		_sync_options()

func _bind_player_signals(target: PlayerController) -> void:
	_bound_player = target
	if not target.nature_changed.is_connected(_on_player_pick_changed):
		target.nature_changed.connect(_on_player_pick_changed)
	if not target.style_changed.is_connected(_on_player_pick_changed):
		target.style_changed.connect(_on_player_pick_changed)
	if not target.tool_changed.is_connected(_on_player_pick_changed):
		target.tool_changed.connect(_on_player_pick_changed)

func _on_player_pick_changed(_unused: Variant = null) -> void:
	_sync_options()

func _sync_options() -> void:
	if not is_instance_valid(player) or nature_option == null:
		return
	nature_option.select(NATURES.find(player.nature))
	style_option.select(STYLES.find(player.taijutsu_style))
	tool_option.select(TOOL_IDS.find(StringName(player.ninja_tool)))

func select_nature(index: int) -> void:
	if not is_instance_valid(player) or index < 0 or index >= NATURES.size():
		return
	player.set_nature(NATURES[index])
	nature_selected.emit(NATURES[index])
	_release_mouse_focus()

func select_style(index: int) -> void:
	if not is_instance_valid(player) or index < 0 or index >= STYLES.size():
		return
	player.set_taijutsu_style(STYLES[index])
	style_selected.emit(STYLES[index])
	_release_mouse_focus()

func select_tool(index: int) -> void:
	if not is_instance_valid(player) or index < 0 or index >= TOOL_IDS.size():
		return
	player.set_ninja_tool(TOOL_IDS[index])
	_release_mouse_focus()


func focus_first() -> void:
	if nature_option != null:
		pad_selecting = true
		nature_option.grab_focus()


func _has_focus_inside() -> bool:
	var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return focus != null and is_ancestor_of(focus)


## A pick made with the mouse hands control straight back to the game.
func _release_mouse_focus() -> void:
	if not pad_selecting and _has_focus_inside():
		get_viewport().gui_get_focus_owner().release_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		return
	if not _has_focus_inside():
		pad_selecting = false
	elif not pad_selecting:
		get_viewport().gui_get_focus_owner().release_focus()

func blocks_gameplay_input() -> bool:
	if not is_visible_in_tree():
		return false
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		return true
	for option: OptionButton in [nature_option, style_option, tool_option]:
		if option != null and option.get_popup().visible:
			return true
	return get_global_rect().has_point(get_global_mouse_position()) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _unhandled_input(event: InputEvent) -> void:
	# In the lab, Start/F3 enters or exits selection. Arena's drawer owns Start.
	if not is_visible_in_tree() or get_tree().get_first_node_in_group(&"arena_settings") != null:
		return
	var toggle: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if not toggle:
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		focus.release_focus()
		pad_selecting = false
	else:
		focus_first()
	get_viewport().set_input_as_handled()

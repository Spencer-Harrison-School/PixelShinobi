class_name ShaderLabInput
extends Node
## The native UI handles events first; unhandled events reach the world SubViewport.
@export var renderer: PixelRenderController
@export var controller: ShaderLabController

func _input(event: InputEvent) -> void:
	if controller == null:
		return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		controller._using_controller = true
		_drop_stray_focus()
	elif event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		controller._using_controller = false

## T-107: a lab control clicked with the mouse keeps GUI focus, and the left stick (ui_left etc.)
## would then walk through the panel and change options. Controller input drops that focus so the
## stick drives the player. Text fields keep focus, and so does a RunPicker entered with Start.
func _drop_stray_focus() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null or focus is LineEdit or focus is TextEdit:
		return
	var node: Node = focus
	while node != null:
		if node is RunPicker and (node as RunPicker).pad_selecting:
			return
		node = node.get_parent()
	focus.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if renderer == null or renderer.world_viewport == null:
		return
	renderer.push_world_input(event)
	get_viewport().set_input_as_handled()

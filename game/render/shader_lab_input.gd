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
	elif event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		controller._using_controller = false

func _unhandled_input(event: InputEvent) -> void:
	if renderer == null or renderer.world_viewport == null:
		return
	renderer.push_world_input(event)
	get_viewport().set_input_as_handled()

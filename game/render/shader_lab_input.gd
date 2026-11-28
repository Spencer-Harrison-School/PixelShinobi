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
	var forwarded: InputEvent = event.duplicate() as InputEvent
	if forwarded is InputEventMouse:
		var mouse: InputEventMouse = forwarded as InputEventMouse
		mouse.position = renderer.screen_to_world_viewport_pos(mouse.position)
		mouse.global_position = mouse.position
		if forwarded is InputEventMouseMotion:
			var rect: Rect2 = renderer.display_rect.get_global_rect()
			var factor: Vector2 = Vector2(renderer.world_viewport.size) / rect.size.max(Vector2.ONE)
			(forwarded as InputEventMouseMotion).relative *= factor
	renderer.world_viewport.push_input(forwarded, true)
	get_viewport().set_input_as_handled()

class_name AnimationAuditionInput
extends Node

var handle_input: Callable

func _input(event: InputEvent) -> void:
	if handle_input.is_valid():
		handle_input.call(event)

class_name RunMotion
extends RefCounted
## Shared run/launch/skid state. Actors supply intent and tuning; animation follows events.
var slide_remaining: float = 0.0
var slide_duration: float = 0.0
var slide_peak: float = 0.0
var slide_direction: Vector3 = Vector3.ZERO
var run_time: float = 0.0
var since_run: float = 0.0
var run_direction: Vector3 = Vector3.ZERO
var was_moving: bool = false


func cancel_action() -> void:
	slide_remaining = 0.0
	run_time = 0.0
	was_moving = true


func is_sliding() -> bool:
	return slide_remaining > 0.0


func start_slide(direction: Vector3, distance: float, duration: float) -> void:
	slide_direction = Vector3(direction.x, 0.0, direction.z).normalized()
	slide_duration = duration
	slide_peak = 2.0 * distance / maxf(duration, 0.001)
	slide_remaining = duration


func should_skid(heading: Vector3, velocity: Vector3, delta: float, release_threshold: float,
		min_speed: float, min_time: float, grace: float) -> bool:
	var ground_speed: float = Vector2(velocity.x, velocity.z).length()
	var pushed: bool = heading.length() >= release_threshold
	if pushed and ground_speed >= min_speed and not is_sliding():
		run_time += delta
		since_run = 0.0
		run_direction = Vector3(velocity.x, 0.0, velocity.z)
	else:
		since_run += delta
		if since_run > grace:
			run_time = 0.0
	if pushed:
		return false
	var ran: bool = run_time >= min_time and since_run <= grace
	run_time = 0.0
	return ran and not is_sliding()


func should_launch(heading: Vector3, velocity: Vector3, release_threshold: float, max_speed: float) -> bool:
	var moving: bool = heading.length() >= release_threshold
	var starting: bool = moving and not was_moving
	was_moving = moving
	return starting and not is_sliding() and Vector2(velocity.x, velocity.z).length() <= max_speed


func slide_velocity(heading: Vector3, delta: float, cancel_threshold: float) -> Vector3:
	if slide_remaining <= 0.0 or slide_duration <= 0.0:
		return Vector3.ZERO
	if heading.length() > cancel_threshold:
		slide_remaining = 0.0
		return Vector3.ZERO
	var speed: float = slide_peak * slide_remaining / slide_duration
	slide_remaining = maxf(0.0, slide_remaining - delta)
	return slide_direction * speed

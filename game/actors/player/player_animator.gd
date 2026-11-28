class_name PlayerAnimator
extends Node
## Drives all 15 T-018 Shinobi Mage animations (idle, run, dash, 7 Wind Step moves,
## weave, twin_weave, cast_release, hit, death) and manages ShinobiNatureRenderer.

signal animation_changed(clip_name: StringName)

@export var model_root: Node3D
@export var nature_renderer: ShinobiNatureRenderer
@export var locomotion_blend: float = 0.10
@export var combat_blend: float = 0.04
@export var cast_release_hold: float = 0.24
@export var move_animations: Dictionary[StringName, StringName] = {
	&"ws_step_kick": &"light_1",
	&"ws_wheel_kick": &"light_2",
	&"ws_gale_heel": &"light_3",
	&"ws_rising_crescent": &"launcher",
	&"ws_shoulder_breaker": &"guard_break",
	&"ws_cyclone_kick": &"charged_heavy",
	&"ws_swallow_dive": &"dash_strike",
}

var _anim_player: AnimationPlayer
var _current_clip: StringName = &""
var _cast_release_timer: float = 0.0


func _ready() -> void:
	if model_root != null:
		bind_model(model_root)


func bind_model(root: Node3D) -> void:
	model_root = root
	_anim_player = _find_animation_player(root)
	if nature_renderer != null and root != null:
		nature_renderer.bind_model(root)
	_current_clip = &""


func apply_nature(target_nature: Nature) -> void:
	if nature_renderer != null:
		nature_renderer.apply_nature(target_nature)


func apply_style_profile(profile: VisualStyleProfile) -> void:
	if nature_renderer != null:
		nature_renderer.style_profile = profile


func tick(delta: float) -> void:
	if _cast_release_timer > 0.0:
		_cast_release_timer = maxf(0.0, _cast_release_timer - delta)


func is_cast_releasing() -> bool:
	return _cast_release_timer > 0.0


func current_animation_name() -> StringName:
	return _current_clip


func has_clip(clip_name: StringName) -> bool:
	return _anim_player != null and _anim_player.has_animation(clip_name)


func play_locomotion(is_moving: bool) -> void:
	if _cast_release_timer > 0.0:
		return
	var clip: StringName = &"run" if is_moving else &"idle"
	_play(clip, locomotion_blend, 1.0, false)


func play_dash(dash_duration: float) -> void:
	_cast_release_timer = 0.0
	var speed: float = _speed_for_duration(&"dash", maxf(dash_duration, 0.08))
	_play(&"dash", combat_blend, speed, true)


func play_move(move: TaijutsuMove) -> void:
	_cast_release_timer = 0.0
	var prev_clip: StringName = _current_clip
	var clip: StringName = resolve_move_clip(move)
	var target_dur: float = move.total_time() if move != null else 0.4
	var speed: float = _speed_for_duration(clip, maxf(target_dur, 0.12))
	# Intelligent Wind Step combo chaining: carry rotational momentum smoothly across
	# light_1 (Mawashi R) -> light_2 (Mawashi L) -> light_3 (360 Ushiro Mawashi Geri).
	var blend_time: float = combat_blend
	var start_frac: float = 0.0
	if prev_clip == &"light_1" and clip == &"light_2":
		blend_time = 0.09
		start_frac = 0.09
	elif prev_clip == &"light_2" and clip == &"light_3":
		blend_time = 0.09
		start_frac = 0.10
	_play(clip, blend_time, speed, true, start_frac)


func play_charge_hold() -> void:
	_cast_release_timer = 0.0
	if _current_clip != &"charged_heavy":
		_play(&"charged_heavy", 0.08, 0.35, true)
	elif _anim_player != null and _anim_player.current_animation_position > 0.32:
		# Hold anticipation pose until release triggers the full Cyclone Kick swing.
		_anim_player.speed_scale = 0.0


func play_weave(is_twin: bool) -> void:
	_cast_release_timer = 0.0
	var clip: StringName = &"twin_weave" if is_twin else &"weave"
	_play(clip, 0.06, 1.0, false)


func play_cast_release() -> void:
	_cast_release_timer = cast_release_hold
	_play(&"cast_release", combat_blend, 1.4, true)


func play_hit() -> void:
	_cast_release_timer = 0.0
	_play(&"hit", 0.03, 1.15, true)


func play_death() -> void:
	_cast_release_timer = 0.0
	_play(&"death", 0.05, 1.0, true)


func resolve_move_clip(move: TaijutsuMove) -> StringName:
	if move == null:
		return &"light_1"
	if move_animations.has(move.id):
		return move_animations[move.id]
	return TaijutsuRouter.animation_for_move(move)


func _play(clip: StringName, blend: float, speed: float, restart: bool, start_fraction: float = 0.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(clip):
		_current_clip = clip
		return
	if not restart and _current_clip == clip and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return
	_anim_player.speed_scale = speed
	_anim_player.play(clip, blend)
	if restart:
		var seek_pos: float = 0.0
		if start_fraction > 0.001:
			var anim: Animation = _anim_player.get_animation(clip)
			if anim != null:
				seek_pos = clampf(start_fraction, 0.0, 0.5) * anim.length
		_anim_player.seek(seek_pos, true)
	_current_clip = clip
	animation_changed.emit(clip)


func _speed_for_duration(clip: StringName, desired_seconds: float) -> float:
	if _anim_player == null or not _anim_player.has_animation(clip):
		return 1.0
	var anim: Animation = _anim_player.get_animation(clip)
	if anim == null or anim.length <= 0.01 or desired_seconds <= 0.01:
		return 1.0
	return clampf(anim.length / desired_seconds, 0.55, 2.6)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null

class_name PlayerAnimator
extends Node
## Manual sampling keeps gameplay phases and authored limb contact aligned.
signal animation_changed(clip_name: StringName)
@export var model_root: Node3D
@export var nature_renderer: ShinobiNatureRenderer
@export var locomotion_blend: float = 0.10
@export var combat_blend: float = 0.04
@export var cast_release_hold: float = 0.24
## T-059: ground speed (m/s) the `run` clip's planted feet were built for
## (art/characters/ronin_shinobi/locomotion.py RUN_SPEED). The clip's playback rate follows the
## real speed so the feet don't slide; the range keeps very slow tilts from looking like a crawl.
@export var run_cycle_speed: float = 6.0
@export var run_rate_range: Vector2 = Vector2(0.55, 1.3)
var _anim_player: AnimationPlayer
var _skeleton: Skeleton3D
var _current_clip: StringName = &""
var _cast_release_timer: float = 0.0
var _hold_remaining: float = 0.0
var _held_pose: Array[Transform3D] = []
var _combat: bool = false
var _blend_elapsed: float = 0.0
var _blend_duration: float = 0.0
var _blend_from: Array[Transform3D] = []

func _ready() -> void:
	if model_root != null:
		bind_model(model_root)

func bind_model(root: Node3D) -> void:
	model_root = root
	_anim_player = _find_player(root)
	_skeleton = _find_skeleton(root)
	if _anim_player != null:
		_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if nature_renderer != null:
		nature_renderer.bind_model(root)
	_current_clip = &""

func apply_nature(target_nature: Nature) -> void:
	if nature_renderer != null:
		nature_renderer.apply_nature(target_nature)

func apply_style_profile(profile: VisualStyleProfile) -> void:
	if nature_renderer != null:
		nature_renderer.style_profile = profile

func tick(delta: float) -> void:
	_hold_remaining = maxf(0.0, _hold_remaining - delta)
	if _hold_remaining > 0.0 and _skeleton != null:
		for i: int in mini(_held_pose.size(), _skeleton.get_bone_count()):
			_skeleton.set_bone_pose(i, _held_pose[i])
		return
	_cast_release_timer = maxf(0.0, _cast_release_timer - delta)
	if not _combat and _anim_player != null:
		_anim_player.advance(delta)

func is_cast_releasing() -> bool:
	return _cast_release_timer > 0.0

func current_animation_name() -> StringName:
	return _current_clip

func has_clip(clip: StringName) -> bool:
	return _anim_player != null and _anim_player.has_animation(clip)

func play_locomotion(moving: bool) -> void:
	if not is_cast_releasing():
		_play(&"run" if moving else &"idle", locomotion_blend, false)

## Match the run cycle to the actual ground speed. No effect on any other clip.
func set_locomotion_speed(speed: float) -> void:
	if _anim_player == null or _combat or _current_clip != &"run" or is_cast_releasing():
		return
	_anim_player.speed_scale = run_rate_for(speed)

func run_rate_for(speed: float) -> float:
	return clampf(speed / maxf(run_cycle_speed, 0.01), run_rate_range.x, run_rate_range.y)

func play_dash(duration: float) -> void:
	_play(&"dash", combat_blend, true)
	if _anim_player != null and has_clip(&"dash"):
		_anim_player.speed_scale = _anim_player.get_animation(&"dash").length / maxf(duration, 0.001)

func play_move(move: TaijutsuMove) -> void:
	_hold_remaining = 0.0
	_cast_release_timer = 0.0
	_blend_from.clear()
	_blend_elapsed = 0.0
	_blend_duration = clampf(move.blend_time, 0.0, move.startup * 0.75)
	if _blend_duration > 0.0 and _skeleton != null:
		for i: int in _skeleton.get_bone_count():
			_blend_from.append(_skeleton.get_bone_pose(i))
	_combat = true
	_current_clip = move.animation
	if has_clip(move.animation):
		_anim_player.play(move.animation, 0.0)
		_anim_player.seek(0.0, true)
	animation_changed.emit(move.animation)

func sync_move(move: TaijutsuMove, elapsed: float, delta: float) -> void:
	if move == null or not has_clip(move.animation):
		return
	if _hold_remaining > 0.0 and _skeleton != null:
		for i: int in mini(_held_pose.size(), _skeleton.get_bone_count()):
			_skeleton.set_bone_pose(i, _held_pose[i])
		return
	var fraction: float
	if elapsed < move.startup:
		fraction = lerpf(0.0, move.animation_contact, elapsed / move.startup)
	elif elapsed < move.startup + move.active:
		fraction = lerpf(move.animation_contact, move.animation_recovery, (elapsed - move.startup) / move.active)
	else:
		fraction = lerpf(move.animation_recovery, 1.0, clampf((elapsed - move.startup - move.active) / move.recovery, 0.0, 1.0))
	_anim_player.seek(fraction * _anim_player.get_animation(move.animation).length, true)
	_blend_elapsed += delta
	if _skeleton != null and _blend_elapsed < _blend_duration:
		var weight: float = smoothstep(0.0, _blend_duration, _blend_elapsed)
		for i: int in mini(_skeleton.get_bone_count(), _blend_from.size()):
			_skeleton.set_bone_pose(i, _blend_from[i].interpolate_with(_skeleton.get_bone_pose(i), weight))

func play_weave(twin: bool) -> void:
	_play(&"twin_weave" if twin else &"weave", 0.06, false)

func play_cast_release() -> void:
	_play(&"cast_release", combat_blend, true)
	_cast_release_timer = cast_release_hold

func play_hit() -> void:
	_play(&"hit", 0.03, true)

func play_death() -> void:
	_play(&"death", 0.05, true)

func resolve_move_clip(move: TaijutsuMove) -> StringName:
	return move.animation if move != null else &""

func _play(clip: StringName, blend: float, restart: bool) -> void:
	_hold_remaining = 0.0
	_combat = false
	if not restart and clip == _current_clip:
		return
	_current_clip = clip
	if has_clip(clip):
		_anim_player.speed_scale = 1.0
		_anim_player.play(clip, blend)
		_anim_player.advance(0.0)
	animation_changed.emit(clip)

func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_player(child)
		if found != null:
			return found
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

func strike_position(bone_name: StringName) -> Vector3:
	if _skeleton != null:
		var index: int = _skeleton.find_bone(bone_name)
		if index >= 0:
			return (_skeleton.global_transform * _skeleton.get_bone_global_pose(index)).origin
	return model_root.global_position + Vector3.UP if model_root != null else Vector3.ZERO

func hold_contact(duration: float) -> void:
	_hold_remaining = maxf(_hold_remaining, duration)
	_held_pose.clear()
	if _skeleton != null:
		for i: int in _skeleton.get_bone_count():
			_held_pose.append(_skeleton.get_bone_pose(i))

func is_holding_contact() -> bool:
	return _hold_remaining > 0.0

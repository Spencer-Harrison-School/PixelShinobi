class_name PlayerAnimator
extends Node
## Manual sampling keeps gameplay phases and authored limb contact aligned.
signal animation_changed(clip_name: StringName)
## T-134: the owner's clock moved on by `delta` (already scaled by hit stop and slow motion).
## Layers that must stay in step with the clips (RunPosture) advance from this.
signal ticked(delta: float)
@export var model_root: Node3D
@export var nature_renderer: ShinobiNatureRenderer
@export var locomotion_blend: float = 0.10
@export var combat_blend: float = 0.04
@export var cast_release_hold: float = 0.24
## T-059: ground speed (m/s) the `run` clip's planted feet were built for
## (art/characters/ronin_shinobi/locomotion.py RUN_SPEED). The clip's playback rate follows the
## real speed so the feet don't slide; the range keeps very slow tilts from looking like a crawl.
@export var run_cycle_speed: float = 9.0
@export var run_rate_range: Vector2 = Vector2(0.38, 1.45)
## T-133: share of a change of run speed taken by the stride instead of the step rate (as a
## power), and the stride limits as multiples of the clip's. (1, 1) is no stride change: the
## rate carries all of it. RunPosture sets these from its profile and warps the legs to match.
@export_range(0.0, 1.0, 0.01) var run_stride_share: float = 0.0
@export var run_stride_range: Vector2 = Vector2.ONE
## T-090: playback-rate cap sitting under the uncapped attack-speed stat so sakuga kicks
## and palms stay readable and contact frames never get skipped at extreme stack counts.
@export_range(1.0, 4.0, 0.05) var max_attack_playback_rate: float = 2.2
@export var weave_sign_blend: float = 0.045
## T-078: the dash clip ends on the run's REACH beat (art/characters/ronin_shinobi/dash.py
## RUN_ENTRY). With the stick held, the run starts at that phase, so the lunge's front foot lands
## as the run's next touchdown.
@export_range(0.0, 1.0, 0.01) var dash_run_entry_phase: float = 0.9
@export var dash_exit_blend: float = 0.05
@export var skid_blend: float = 0.06
## T-078: the run-start launch hands over to the run at its DRIVE beat
## (art/characters/ronin_shinobi/dash.py LAUNCH_ENTRY).
@export_range(0.0, 1.0, 0.01) var launch_run_entry_phase: float = 0.7
@export var launch_blend: float = 0.04
@export var launch_exit_blend: float = 0.04
## T-096: the run's ToolMount (found as a sibling named ToolMount when empty). Tool moves draw
## their tool; any other clip releases it back to its carry spot after ToolMount.stow_delay.
@export var tool_mount: ToolMount
## T-101 / T-102: upper-body blends and additive steer-direction lean for giant shuriken wire hold.
@export var wire_hold_blend: float = 0.06
@export var wire_steer_yaw_degrees: float = 28.0
@export var wire_steer_pitch_degrees: float = 14.0
@export var wire_steer_smooth_rate: float = 14.0
@export var giant_catch_blend: float = 0.04
var _anim_player: AnimationPlayer
var _skeleton: Skeleton3D
var _upper_body_bones: PackedInt32Array = PackedInt32Array()
var _spine_bone: int = -1
var _chest_bone: int = -1
var _throw_arm_bone: int = -1
var _current_clip: StringName = &""
var _cast_release_timer: float = 0.0
var _combat: bool = false
var _blend_elapsed: float = 0.0
var _blend_duration: float = 0.0
var _blend_from: Array[Transform3D] = []
var _weave_layered: bool = false
var _weave_clip: StringName = &""
var _weave_elapsed: float = 0.0
var _loco_clip: StringName = &"idle"
var _loco_elapsed: float = 0.0
var _loco_speed: float = 0.0
var _weave_blend_from: Array[Transform3D] = []
var _weave_blend_elapsed: float = 0.0
var _weave_blend_duration: float = 0.0
var _wire_holding: bool = false
var _wire_steer_local: Vector2 = Vector2.ZERO
var _wire_steer_smooth: Vector2 = Vector2.ZERO
var _upper_one_shot: bool = false

func _ready() -> void:
	if tool_mount == null and get_parent() != null:
		tool_mount = get_parent().get_node_or_null(^"ToolMount") as ToolMount
	if model_root != null:
		bind_model(model_root)

func bind_model(root: Node3D) -> void:
	model_root = root
	_anim_player = _find_player(root)
	_skeleton = _find_skeleton(root)
	_upper_body_bones = _collect_upper_body_bones(_skeleton)
	_spine_bone = _skeleton.find_bone(&"Spine") if _skeleton != null else -1
	_chest_bone = _skeleton.find_bone(&"Chest") if _skeleton != null else -1
	_throw_arm_bone = _skeleton.find_bone(&"UpperArm_L") if _skeleton != null else -1
	if _anim_player != null:
		_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if nature_renderer != null:
		nature_renderer.bind_model(root)
	_current_clip = &""
	_weave_layered = false
	_wire_holding = false
	_upper_one_shot = false

func apply_nature(target_nature: Nature) -> void:
	if nature_renderer != null:
		nature_renderer.apply_nature(target_nature)

func apply_style_profile(profile: VisualStyleProfile) -> void:
	if nature_renderer != null:
		nature_renderer.style_profile = profile

func tick(delta: float) -> void:
	ticked.emit(delta)
	_cast_release_timer = maxf(0.0, _cast_release_timer - delta)
	if _weave_layered:
		_tick_weave_layer(delta)
		return
	if not _combat and _anim_player != null:
		_anim_player.advance(delta)

func is_cast_releasing() -> bool:
	return _cast_release_timer > 0.0

func current_animation_name() -> StringName:
	return _current_clip

func has_clip(clip: StringName) -> bool:
	return _anim_player != null and _anim_player.has_animation(clip)

func play_locomotion(moving: bool) -> void:
	if is_cast_releasing():
		return
	# T-101 / T-102: wire hold and catch play on the upper-body layer over idle/run.
	if _weave_layered and (_wire_holding or _upper_one_shot):
		update_weave_locomotion(moving, _loco_speed)
		return
	# T-078: the landing plays out while standing still; any stick input takes over at once.
	if not moving and is_landing():
		return
	# T-078: the launch plays out, then the run carries on from the beat it lands on.
	if moving and _current_clip == &"run_launch" and not _combat:
		if is_launching():
			return
		_enter_run(launch_run_entry_phase, launch_exit_blend)
		return
	_play(&"run" if moving else &"idle", locomotion_blend, false)

## T-078: starting to run from a standstill: load and explode off the back foot. Visual only; the
## game is already at full speed. Ends on the run's DRIVE beat and hands over to the run there.
func play_run_launch() -> void:
	if has_clip(&"run_launch"):
		_play(&"run_launch", launch_blend, true)
	else:
		_play(&"run", locomotion_blend, false)

func is_launching() -> bool:
	return _current_clip == &"run_launch" and not _combat and _anim_player != null \
		and _anim_player.is_playing() and _anim_player.current_animation == &"run_launch"

func _enter_run(phase: float, blend: float) -> void:
	if not has_clip(&"run"):
		return
	_play(&"run", blend, true)
	_anim_player.seek(_anim_player.get_animation(&"run").length * phase, true)

## T-078: the dash is over. Moving: hand straight to the run at its REACH beat (the lunge's front
## foot becomes the run's next touchdown). Standing: play `dash_land`, which locomotion, attacks,
## weaves and dashes all interrupt. Never holds the state machine.
func play_dash_exit(moving: bool) -> void:
	if moving and has_clip(&"run"):
		_play(&"run", dash_exit_blend, true)
		_anim_player.seek(_anim_player.get_animation(&"run").length * dash_run_entry_phase, true)
		return
	if has_clip(&"dash_land"):
		_play(&"dash_land", dash_exit_blend, true)
	else:
		_play(&"idle", locomotion_blend, false)

## T-078: the skid stop (the `dash_land` clip), after a standing dash or a run released at speed.
## Blends in from whatever pose the run or dash is in; interruptible like the dash landing.
func play_skid_stop() -> void:
	if has_clip(&"dash_land"):
		_play(&"dash_land", skid_blend, true)
	else:
		_play(&"idle", locomotion_blend, false)

func is_landing() -> bool:
	return _current_clip == &"dash_land" and not _combat and _anim_player != null \
		and _anim_player.is_playing() and _anim_player.current_animation == &"dash_land"

## Match the run cycle to the actual ground speed. No effect on any other clip.
func set_locomotion_speed(speed: float) -> void:
	if _weave_layered:
		_loco_speed = speed
		return
	if _anim_player == null or _combat or _current_clip != &"run" or is_cast_releasing():
		return
	_anim_player.speed_scale = run_rate_for(speed)

func run_rate_for(speed: float) -> float:
	var pace: float = speed / maxf(run_cycle_speed, 0.01)
	return clampf(pace / _wanted_stride(pace), run_rate_range.x, run_rate_range.y)


## T-133: stride length (multiple of the clip's) that keeps the feet planted at `speed` given
## the rate run_rate_for returns: rate x stride = speed / run_cycle_speed, inside the limits.
func run_stride_for(speed: float) -> float:
	var pace: float = speed / maxf(run_cycle_speed, 0.01)
	return clampf(pace / maxf(run_rate_for(speed), 0.0001), run_stride_range.x, run_stride_range.y)


func _wanted_stride(pace: float) -> float:
	if run_stride_share <= 0.0 or pace <= 0.0:
		return clampf(1.0, run_stride_range.x, run_stride_range.y)
	return clampf(pow(pace, run_stride_share), run_stride_range.x, run_stride_range.y)


## T-133: the clip the legs are in: the layered locomotion clip under a weave or hold.
func locomotion_clip() -> StringName:
	return _loco_clip if _weave_layered else _current_clip

func play_dash(duration: float) -> void:
	_play(&"dash", combat_blend, true)
	if _anim_player != null and has_clip(&"dash"):
		_anim_player.speed_scale = _anim_player.get_animation(&"dash").length / maxf(duration, 0.001)

func play_move(move: TaijutsuMove) -> void:
	_weave_layered = false
	_wire_holding = false
	_upper_one_shot = false
	_cast_release_timer = 0.0
	_blend_from.clear()
	_blend_elapsed = 0.0
	_blend_duration = clampf(move.blend_time, 0.0, move.startup * 0.75)
	if _blend_duration > 0.0 and _skeleton != null:
		for i: int in _skeleton.get_bone_count():
			_blend_from.append(_skeleton.get_bone_pose(i))
	_combat = true
	_current_clip = move.animation
	if tool_mount != null and not tool_mount.use_for_move(move.id):
		tool_mount.release()
	var first: StringName = AnimationCatalog.phase_clips(move)[0] if _plays_by_phase(move) else move.animation
	if has_clip(first):
		_anim_player.play(first, 0.0)
		_anim_player.seek(0.0, true)
	animation_changed.emit(move.animation)

func clamp_attack_rate(rate: float) -> float:
	if not is_finite(rate):
		return 1.0
	return clampf(rate, 0.1, maxf(1.0, max_attack_playback_rate))


func sync_tool_hold(tool: NinjaToolDef, elapsed: float) -> void:
	if has_clip(tool.link_hold_clip):
		if _anim_player.current_animation != tool.link_hold_clip:
			_anim_player.play(tool.link_hold_clip, 0.0)
		_anim_player.seek(fposmod(elapsed, _anim_player.get_animation(tool.link_hold_clip).length), true)
	if tool_mount != null and tool_mount.rig != null:
		var piece_id: StringName = tool_mount.rig.ammo_piece
		var model: Node3D = tool_mount.tool_node(piece_id)
		var grip: ToolGrip = tool_mount.current_grip(piece_id)
		if model != null and grip != null:
			model.transform = grip.offset.rotated_local(Vector3.UP, elapsed * tool.link_hold_spin_speed)


func end_tool_hold() -> void:
	if tool_mount != null and tool_mount.rig != null:
		var piece_id: StringName = tool_mount.rig.ammo_piece
		if tool_mount.is_drawn(piece_id):
			tool_mount.draw(piece_id) # Restore the authored grip before recovery.


## T-104: moves with <clip>_start and <clip>_end clips (the twin spin) play one clip per phase:
## the startup clip stretched over startup, the loop cycling through the active window, and the
## recovery clip over recovery, so invulnerability and the dash cancel line up with the clips.
func _plays_by_phase(move: TaijutsuMove) -> bool:
	if move == null:
		return false
	var clips: Array[StringName] = AnimationCatalog.phase_clips(move)
	return has_clip(clips[0]) and has_clip(clips[1]) and has_clip(clips[2])


func _sync_phase_clips(move: TaijutsuMove, elapsed: float) -> void:
	var clips: Array[StringName] = AnimationCatalog.phase_clips(move)
	var clip: StringName
	var at: float
	if elapsed < move.startup:
		clip = clips[0]
		at = elapsed / maxf(move.startup, 0.0001) * _anim_player.get_animation(clip).length
	elif elapsed < move.startup + move.active:
		clip = clips[1]
		at = fposmod(elapsed - move.startup, _anim_player.get_animation(clip).length)
	else:
		clip = clips[2]
		var into: float = (elapsed - move.startup - move.active) / maxf(move.recovery, 0.0001)
		at = clampf(into, 0.0, 1.0) * _anim_player.get_animation(clip).length
	if _anim_player.current_animation != clip:
		_anim_player.play(clip, 0.0)
	_anim_player.seek(at, true)


func sync_move(move: TaijutsuMove, elapsed: float, delta: float) -> void:
	if move != null and _plays_by_phase(move):
		_sync_phase_clips(move, elapsed)
		_blend_elapsed += delta
		return
	if move == null or not has_clip(move.animation):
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

static func weave_clip_for_sign(sign_dir: int) -> StringName:
	match sign_dir:
		Sign.UP:
			return &"weave_up"
		Sign.RIGHT:
			return &"weave_right"
		Sign.DOWN:
			return &"weave_down"
		Sign.LEFT:
			return &"weave_left"
		_:
			return &"weave"

func play_weave(twin: bool) -> void:
	if twin:
		_play(&"twin_weave", 0.06, false)
		return
	_start_weave_layer(&"weave", 0.05)

func play_weave_sign(sign_dir: int) -> void:
	var clip: StringName = weave_clip_for_sign(sign_dir)
	if not has_clip(clip):
		clip = &"weave"
	_start_weave_layer(clip, weave_sign_blend)

func update_weave_locomotion(moving: bool, speed: float) -> void:
	var target_loco: StringName = &"run" if moving else &"idle"
	if target_loco != _loco_clip:
		_loco_clip = target_loco
		_loco_elapsed = 0.0
	_loco_speed = speed
	if _weave_layered:
		_apply_weave_layer_pose()

func is_weave_layered() -> bool:
	return _weave_layered

## T-101: one-shot upper-body catch clip when the returning giant shuriken reaches the hand.
## Keeps the legs running underneath and returns to locomotion when the clip ends.
func play_giant_catch() -> void:
	if not has_clip(&"tool_giant_catch"):
		return
	_wire_holding = false
	_wire_steer_local = Vector2.ZERO
	_wire_steer_smooth = Vector2.ZERO
	_upper_one_shot = true
	_start_weave_layer(&"tool_giant_catch", giant_catch_blend, false)

## T-102: upper-body wire-steer hold layered over locomotion, with additive lean toward steer_local.
func update_wire_hold(active: bool, moving: bool, speed: float, steer_local: Vector2 = Vector2.ZERO) -> void:
	if active:
		_wire_steer_local = steer_local.limit_length(1.0)
		if not _wire_holding or not _weave_layered or _weave_clip != &"tool_giant_wire_hold":
			_wire_holding = true
			_upper_one_shot = false
			_wire_steer_smooth = _wire_steer_local
			_start_weave_layer(&"tool_giant_wire_hold", wire_hold_blend, false)
		update_weave_locomotion(moving, speed)
	elif _wire_holding:
		_wire_holding = false
		_wire_steer_local = Vector2.ZERO
		_wire_steer_smooth = Vector2.ZERO
		if _weave_layered and _weave_clip == &"tool_giant_wire_hold":
			_weave_layered = false
			_play(&"run" if moving else &"idle", wire_hold_blend, false)

func is_wire_holding() -> bool:
	return _wire_holding and _weave_layered and _weave_clip == &"tool_giant_wire_hold"

func wire_steer_offset() -> Vector2:
	return _wire_steer_smooth

func play_cast_release() -> void:
	_play(&"cast_release", combat_blend, true)
	_cast_release_timer = cast_release_hold

## T-086 jutsu animation hooks with placeholder clips until T-091..T-093 author dedicated clips.
var last_jutsu_hook: StringName = &""

func play_cast_start() -> void:
	last_jutsu_hook = &"cast_start"
	if tool_mount != null:
		tool_mount.stow_all()
	var clip: StringName = &"cast_start" if has_clip(&"cast_start") else &"cast_release"
	_play(clip, combat_blend, true)
	var clip_len: float = _anim_player.get_animation(clip).length if _anim_player != null and _anim_player.has_animation(clip) else cast_release_hold
	_cast_release_timer = maxf(cast_release_hold, clip_len)

func play_channel_loop() -> void:
	last_jutsu_hook = &"channel_loop"
	_cast_release_timer = 0.0
	var clip: StringName = &"channel_loop" if has_clip(&"channel_loop") else &"cast_release"
	if not _weave_layered or _weave_clip != clip:
		_start_weave_layer(clip, 0.06)
	var parent_body: Node = get_parent()
	var moving: bool = false
	var speed: float = 0.0
	if parent_body is CharacterBody3D:
		var v: Vector3 = (parent_body as CharacterBody3D).velocity
		speed = Vector2(v.x, v.z).length()
		var heading_var: Variant = parent_body.get(&"heading")
		if heading_var is Vector3:
			moving = not (heading_var as Vector3).is_zero_approx()
		else:
			moving = speed > 0.25
	update_weave_locomotion(moving, speed)

func play_rush() -> void:
	last_jutsu_hook = &"rush"
	_cast_release_timer = 0.0
	if tool_mount != null:
		tool_mount.stow_all()
	var clip: StringName = &"rush" if has_clip(&"rush") else &"dash"
	_play(clip, 0.03, true)


## T-093: snaps into an alternating hand-authored strike pose at its contact frame for
## 2-3 frames per Storm Rush hit so the rush reads as a sequence of strikes, not a blur.
func play_rush_strike(step_index: int) -> void:
	last_jutsu_hook = &"rush_strike"
	_cast_release_timer = 0.0
	if tool_mount != null:
		tool_mount.stow_all()
	var candidates: Array[StringName] = [&"light_1", &"light_2", &"gp_piercing_palm"]
	var clip: StringName = candidates[absi(step_index) % candidates.size()]
	if not has_clip(clip):
		clip = &"dash"
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	_weave_layered = false
	_wire_holding = false
	_upper_one_shot = false
	_combat = true
	_current_clip = clip
	_anim_player.speed_scale = 0.0
	_anim_player.play(clip, 0.0)
	var anim_len: float = _anim_player.get_animation(clip).length
	_anim_player.seek(anim_len * 0.42, true)
	animation_changed.emit(clip)

func play_hit() -> void:
	if tool_mount != null:
		tool_mount.stow_all()
	_play(&"hit", 0.03, true)

func play_death() -> void:
	if tool_mount != null:
		tool_mount.stow_all()
	_play(&"death", 0.05, true)

func resolve_move_clip(move: TaijutsuMove) -> StringName:
	return move.animation if move != null else &""

func _play(clip: StringName, blend: float, restart: bool) -> void:
	_weave_layered = false
	_wire_holding = false
	_upper_one_shot = false
	_combat = false
	if tool_mount != null:
		tool_mount.release()
	if not restart and clip == _current_clip:
		return
	_current_clip = clip
	if has_clip(clip):
		_anim_player.speed_scale = 1.0
		_anim_player.play(clip, blend)
		_anim_player.advance(0.0)
	animation_changed.emit(clip)

func _start_weave_layer(clip: StringName, blend: float, stow_tools: bool = true) -> void:
	_cast_release_timer = 0.0
	if stow_tools:
		_wire_holding = false
		_upper_one_shot = false
		if tool_mount != null:
			tool_mount.stow_all()  # seals need open hands
	_combat = false
	# Preserve current locomotion phase when entering weave from idle/run.
	if not _weave_layered:
		if _current_clip == &"run" or _current_clip == &"idle":
			_loco_clip = _current_clip
			_loco_elapsed = _anim_player.current_animation_position if _anim_player != null else 0.0
		else:
			_loco_clip = &"idle"
			_loco_elapsed = 0.0
	_weave_blend_from.clear()
	_weave_blend_elapsed = 0.0
	_weave_blend_duration = maxf(0.0, blend)
	if _weave_blend_duration > 0.0 and _skeleton != null:
		for bone_idx: int in _upper_body_bones:
			_weave_blend_from.append(_skeleton.get_bone_pose(bone_idx))
	_weave_layered = true
	_weave_clip = clip
	_weave_elapsed = 0.0
	_current_clip = clip
	_apply_weave_layer_pose()
	animation_changed.emit(clip)

func _tick_weave_layer(delta: float) -> void:
	if _anim_player == null:
		return
	if _wire_holding:
		_wire_steer_smooth = _wire_steer_smooth.lerp(_wire_steer_local, clampf(wire_steer_smooth_rate * delta, 0.0, 1.0))
	if has_clip(_loco_clip):
		var loco_len: float = _anim_player.get_animation(_loco_clip).length
		if loco_len > 0.0:
			var rate: float = run_rate_for(_loco_speed) if _loco_clip == &"run" else 1.0
			_loco_elapsed = fposmod(_loco_elapsed + delta * rate, loco_len)
	if has_clip(_weave_clip):
		var weave_anim: Animation = _anim_player.get_animation(_weave_clip)
		var weave_len: float = weave_anim.length
		if weave_anim.loop_mode != Animation.LOOP_NONE and weave_len > 0.0:
			_weave_elapsed = fposmod(_weave_elapsed + delta, weave_len)
		else:
			_weave_elapsed = minf(_weave_elapsed + delta, weave_len)
			if _upper_one_shot and weave_len > 0.0 and _weave_elapsed >= weave_len:
				_upper_one_shot = false
				_weave_layered = false
				_play(_loco_clip, locomotion_blend, false)
				return
	_weave_blend_elapsed += delta
	_apply_weave_layer_pose()

func _apply_weave_layer_pose() -> void:
	if _anim_player == null or _skeleton == null:
		return
	var upper_poses: Array[Transform3D] = []
	if has_clip(_weave_clip):
		_anim_player.speed_scale = 1.0
		_anim_player.play(_weave_clip, 0.0)
		_anim_player.seek(_weave_elapsed, true)
		for bone_idx: int in _upper_body_bones:
			upper_poses.append(_skeleton.get_bone_pose(bone_idx))
	if has_clip(_loco_clip):
		_anim_player.speed_scale = 1.0
		_anim_player.play(_loco_clip, 0.0)
		_anim_player.seek(_loco_elapsed, true)
	if upper_poses.is_empty():
		return
	var use_blend: bool = _weave_blend_duration > 0.0 and _weave_blend_elapsed < _weave_blend_duration and _weave_blend_from.size() == _upper_body_bones.size()
	var weight: float = smoothstep(0.0, _weave_blend_duration, _weave_blend_elapsed) if use_blend else 1.0
	for i: int in _upper_body_bones.size():
		var bone_idx: int = _upper_body_bones[i]
		var target_pose: Transform3D = upper_poses[i]
		if use_blend:
			target_pose = _weave_blend_from[i].interpolate_with(target_pose, weight)
		_skeleton.set_bone_pose(bone_idx, target_pose)
	if _wire_holding and _wire_steer_smooth.length_squared() > 0.0001:
		_apply_wire_steer_lean()

func _apply_wire_steer_lean() -> void:
	var yaw: float = deg_to_rad(wire_steer_yaw_degrees) * -_wire_steer_smooth.x
	var pitch: float = deg_to_rad(wire_steer_pitch_degrees) * _wire_steer_smooth.y
	if _spine_bone >= 0:
		var spine_pose: Transform3D = _skeleton.get_bone_pose(_spine_bone)
		spine_pose.basis = Basis(Vector3.UP, yaw * 0.35) * Basis(Vector3.RIGHT, pitch * 0.4) * spine_pose.basis
		_skeleton.set_bone_pose(_spine_bone, spine_pose)
	if _chest_bone >= 0:
		var chest_pose: Transform3D = _skeleton.get_bone_pose(_chest_bone)
		chest_pose.basis = Basis(Vector3.UP, yaw * 0.65) * Basis(Vector3.RIGHT, pitch * 0.6) * chest_pose.basis
		_skeleton.set_bone_pose(_chest_bone, chest_pose)
	if _throw_arm_bone >= 0:
		var arm_pose: Transform3D = _skeleton.get_bone_pose(_throw_arm_bone)
		arm_pose.basis = Basis(Vector3.UP, yaw * 0.45) * arm_pose.basis
		_skeleton.set_bone_pose(_throw_arm_bone, arm_pose)

func _collect_upper_body_bones(skeleton: Skeleton3D) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if skeleton == null:
		return out
	var spine_idx: int = skeleton.find_bone(&"Spine")
	if spine_idx < 0:
		return out
	for i: int in skeleton.get_bone_count():
		var cur: int = i
		while cur >= 0:
			if cur == spine_idx:
				out.append(i)
				break
			cur = skeleton.get_bone_parent(cur)
	return out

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


func sync_jump(elapsed: float, profile: PlayerJumpProfile, delta: float) -> void:
	var clip: StringName = &"jump_takeoff"
	var fraction: float = elapsed / maxf(profile.takeoff_duration, 0.001)
	if elapsed >= profile.takeoff_duration + profile.air_duration:
		clip = &"jump_land"
		fraction = (elapsed - profile.takeoff_duration - profile.air_duration) / maxf(profile.landing_duration, 0.001)
	elif elapsed >= profile.takeoff_duration:
		clip = &"jump_air"
		fraction = (elapsed - profile.takeoff_duration) / maxf(profile.air_duration, 0.001)
	if not has_clip(clip):
		return
	if _current_clip != clip:
		_blend_from.clear()
		if _skeleton != null:
			for i: int in range(_skeleton.get_bone_count()):
				_blend_from.append(_skeleton.get_bone_pose(i))
		_blend_elapsed = 0.0
		_play(clip, 0.0, true)
	_combat = true
	_anim_player.seek(clampf(fraction, 0.0, 1.0) * _anim_player.get_animation(clip).length, true)
	_blend_elapsed += delta
	if _skeleton != null and _blend_elapsed < profile.pose_blend:
		var weight: float = smoothstep(0.0, profile.pose_blend, _blend_elapsed)
		for i: int in range(mini(_skeleton.get_bone_count(), _blend_from.size())):
			_skeleton.set_bone_pose(i, _blend_from[i].interpolate_with(_skeleton.get_bone_pose(i), weight))

extends Node3D
## T-031 lab: the Shinobi Mage running a fixed routine (idle, run, dash, the light combo, the
## charged kick, a fast turn, a teleport), with spring-bone cloth on or off.
##
##   godot --path game res://debug/cloth_springs/cloth_springs_lab.tscn
##   ... -- --capture=C:/out [--no-springs]   (scripted run: screenshots + metrics, then quits)
##   ... -- --side                            (close-up camera at his side: poncho vs legs)
##
## Left: close-up camera. Right: the game view (640x360 orthographic, nearest upscale).
## Keys: C toggles springs, F freezes the pose, Space restarts the routine.

const MODEL := preload("res://actors/player/model/shinobi_mage.glb")
const STYLE: VisualStyleProfile = preload("res://render/default_visual_style_profile.tres")
const FIREFLIES: PackedScene = preload("res://render/fireflies/firefly_field.tscn")
const PIXEL_SIZE := Vector2i(640, 360)
const ORTHO_SIZE := 18.0

## The routine: [seconds, animation, speed m/s, turn rate rad/s]. Gameplay moves the root;
## the clips are in place. A speed over 100 is a one-frame teleport of that many cm.
const ROUTINE: Array = [
	[2.0, &"idle", 0.0, 0.0],
	[3.0, &"run", 6.0, 1.5],
	[0.16, &"dash", 25.0, 0.0],
	[0.9, &"idle", 0.0, 0.0],
	[0.45, &"light_1", 1.5, 0.0],
	[0.45, &"light_2", 1.5, 0.0],
	[0.7, &"light_3", 2.5, 0.0],
	[1.0, &"idle", 0.0, 0.0],
	[1.1, &"charged_heavy", 0.0, 0.0],
	[1.5, &"run", 6.0, 0.0],
	[1.5, &"idle", 0.0, 0.0],
	[0.3, &"run", 6.0, 6.0],
	[1.0, &"idle", 0.0, 0.0],
	[0.02, &"idle", 600.0, 0.0],
	[2.0, &"idle", 0.0, 0.0],
]

var springs_enabled: bool = true
var frozen: bool = false

var _model: Node3D
var _anim: AnimationPlayer
var _springs: ClothSprings
var _close_vp: SubViewport
var _pixel_view: PixelRenderController
var _close_cam: Camera3D
var _pixel_cam: PixelCameraController
var _style: VisualStyleProfile
var _fireflies: PixelFireflies
var _label: Label
var _step: int = 0
var _step_time: float = 0.0
var _heading: float = 0.0
var _t: float = 0.0
var _capture_dir: String = ""
var _metrics: Dictionary = {}
## --side puts the close-up camera at the character's side, for checking the poncho against the legs.
var _side_view: bool = false
## Ground speed, eased like PlayerController.acceleration (a dash is instant).
var _speed: float = 0.0
## Per physics tick while the scripted run records: [routine time, panel angles...].
var _trace: Array = []
var _tracing: bool = false
var _trace_start: float = 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			_capture_dir = a.trim_prefix("--capture=")
		elif a == "--side":
			_side_view = true
		elif a == "--no-springs":
			springs_enabled = false
	_style = STYLE.duplicate() as VisualStyleProfile
	_style.internal_resolution = PIXEL_SIZE
	_style.camera_pitch_degrees = 45.0
	_style.ortho_size = ORTHO_SIZE
	_style.indirect_light_enabled = false
	_style.volumetric_fog_enabled = false
	_build_views()
	_model = MODEL.instantiate() as Node3D
	add_child(_model)
	_pixel_cam.camera_rig = _model
	var materials := ShinobiNatureRenderer.new()
	materials.model_root = _model
	materials.style_profile = _style
	add_child(materials)
	materials.set_stylized_enabled(true)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_anim.play(&"idle")
	_springs = ClothSprings.new()
	_springs.enabled = springs_enabled
	add_child(_springs)
	_springs.bind_model(_model)
	if _capture_dir != "":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		_run_capture.call_deferred()


# --- Scene --------------------------------------------------------------------------------

func _build_views() -> void:
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	var layer := CanvasLayer.new()
	layer.add_child(split)
	add_child(layer)

	var close_box := SubViewportContainer.new()
	close_box.stretch = true
	close_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_vp = SubViewport.new()
	_close_vp.size = Vector2i(800, 900)
	_close_vp.world_3d = get_viewport().find_world_3d()
	close_box.add_child(_close_vp)
	split.add_child(close_box)
	_close_cam = Camera3D.new()
	_close_cam.fov = 35.0
	_close_vp.add_child(_close_cam)

	_pixel_view = PixelRenderController.new()
	_pixel_view.style_profile = _style
	_pixel_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_pixel_view)
	var pixel_viewport: SubViewport = _pixel_view.get_world_viewport()
	pixel_viewport.world_3d = get_viewport().find_world_3d()
	_pixel_cam = PixelCameraController.new()
	_pixel_cam.style_profile = _style
	_pixel_cam.follow_offset_distance = 30.0
	pixel_viewport.add_child(_pixel_cam)
	_pixel_cam.make_current()

	_label = Label.new()
	_label.position = Vector2(12, 8)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.08, 0.1, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.66, 0.8)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var fm := StylizedMaterial.new()
	fm.base_color = Color(0.2, 0.24, 0.3)
	plane.material = fm
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var post_material := StylizedMaterial.new()
	post_material.base_color = Color(0.55, 0.57, 0.62)
	# A grid of posts, so motion reads against the floor.
	for x in range(-24, 25, 6):
		for z in range(-24, 25, 6):
			var post := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.3, 0.6, 0.3)
			post.mesh = box
			post.material_override = post_material
			post.position = Vector3(x, 0.3, z)
			add_child(post)
	_fireflies = FIREFLIES.instantiate() as PixelFireflies
	_fireflies.field_size = Vector3(28.0, 1.65, 28.0)
	add_child(_fireflies)
	EnvironmentLightingController.attach_to_stage(self, env, sun, _style, _fireflies)


# --- Routine ------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match (event as InputEventKey).physical_keycode:
		KEY_C:
			springs_enabled = not springs_enabled
			_springs.enabled = springs_enabled
		KEY_F:
			set_frozen(not frozen)
		KEY_SPACE:
			_step = 0
			_step_time = 0.0


func set_frozen(v: bool) -> void:
	frozen = v
	_fireflies.set_process(not frozen)
	if frozen:
		_anim.pause()
	else:
		_anim.play()


func _process(delta: float) -> void:
	_t += delta
	var focus := _model.global_position + Vector3.UP * 1.0
	if _side_view:
		# The skeleton's +X is the body's side, whatever rotation the GLB root carries.
		var sk := _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var side := (sk.global_basis.x * Vector3(1, 0, 1)).normalized()
		_close_cam.global_position = focus + side * 3.2 + Vector3.UP * 0.3
	else:
		_close_cam.global_position = focus + Vector3(0.0, 0.6, 4.2).rotated(Vector3.UP, 0.6)
	_close_cam.look_at(focus)
	var phase: Array = ROUTINE[_step]
	_label.text = "springs %s   %s   %.0f fps   [C] springs  [F] freeze  [Space] restart" % [
		"ON" if springs_enabled else "OFF", phase[1], Engine.get_frames_per_second()]


func _physics_process(delta: float) -> void:
	if not frozen:
		_advance(delta)
	if _tracing:
		var pm := _springs.chain_modifier()
		var row: Array = [_t - _trace_start]
		if pm != null:
			row.append_array(Array(pm.last_deflections))
		_trace.append(row)


func _advance(delta: float) -> void:
	var phase: Array = ROUTINE[_step]
	_step_time += delta
	if _step_time >= phase[0]:
		_step_time = 0.0
		_step = (_step + 1) % ROUTINE.size()
		phase = ROUTINE[_step]
		_anim.play(phase[1], 0.08)
		if float(phase[2]) > 100.0:
			_model.global_position += Vector3(float(phase[2]) / 100.0, 0.0, 0.0)
			_model.global_position.x = wrapf(_model.global_position.x, -12.0, 12.0)
			return
	elif _anim.current_animation != String(phase[1]):
		_anim.play(phase[1], 0.08)
	if float(phase[2]) > 100.0:
		return
	_heading += float(phase[3]) * delta
	var forward := Vector3(sin(_heading), 0.0, cos(_heading))
	var want: float = float(phase[2])
	_speed = want if phase[1] == &"dash" else move_toward(_speed, want, 35.0 * delta)
	_model.global_position += forward * _speed * delta
	if _model.global_position.length() > 18.0:
		_heading += PI
	_model.rotation.y = _heading


# --- Scripted capture ---------------------------------------------------------------------

func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var tag := "springs" if springs_enabled else "nosprings"
	await get_tree().create_timer(1.0).timeout
	_step = 0
	_step_time = 0.0
	var cpu: Array[float] = []
	var shots: Dictionary = {}
	var shot_at: Dictionary = {2.15: "start_a", 2.3: "start_b", 11.5: "stop_a", 11.65: "stop_b", 11.85: "stop_c", 3.6: "run", 3.7: "run_b", 3.8: "run_c", 3.9: "run_d", 4.0: "run_e", 5.1: "dash", 5.4: "after_dash", 6.1: "light_1",
		6.6: "light_2", 7.3: "light_3", 8.9: "charged", 11.7: "stop", 13.25: "turn",
		14.35: "after_teleport"}
	var start := _t
	_trace_start = _t
	_trace.clear()
	_tracing = true
	var last_us := Time.get_ticks_usec()
	var total := 0.0
	for p: Array in ROUTINE:
		total += p[0]
	var panel_min := 0.0
	var panel_max := 0.0
	while _t - start < total:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		cpu.append((now - last_us) / 1000.0)
		last_us = now
		var pm := _springs.chain_modifier()
		if pm != null:
			for a: float in pm.last_deflections:
				panel_min = minf(panel_min, a)
				panel_max = maxf(panel_max, a)
		for at: float in shot_at:
			if not shots.has(at) and _t - start >= at:
				shots[at] = true
				_save("%s_%s" % [tag, shot_at[at]])
	_tracing = false
	_metrics["run_reversals_per_s"] = _reversals(2.6, 4.9)
	_metrics["run_wobble_deg"] = _wobble(2.6, 4.9)
	_metrics["frames"] = cpu.size()
	_metrics["frame_ms_avg"] = _avg(cpu)
	_metrics["frame_ms_p95"] = _pct(cpu, 0.95)
	_metrics["panel_swing_deg_min"] = panel_min
	_metrics["panel_swing_deg_max"] = panel_max
	# Pixel stability: freeze the pose, let the springs settle, then count pixels that change
	# between consecutive frames of the 640x360 game view.
	set_frozen(true)
	await get_tree().create_timer(3.0).timeout
	var prev: Image = null
	var changed: Array[float] = []
	for i in 90:
		await RenderingServer.frame_post_draw
		var img: Image = _pixel_view.capture_world_frame()
		if prev != null:
			changed.append(_diff(prev, img))
		prev = img
	_metrics["frozen_changed_pixels_avg"] = _avg(changed)
	_metrics["frozen_changed_pixels_max"] = changed.max() if not changed.is_empty() else 0.0
	await _save("%s_frozen" % tag)
	print("[springs-metrics] %s %s" % [tag, JSON.stringify(_metrics)])
	get_tree().quit()


func _save(shot: String) -> void:
	await RenderingServer.frame_post_draw
	_pixel_view.capture_world_frame().save_png("%s/%s_pixel.png" % [_capture_dir, shot])
	_close_vp.get_texture().get_image().save_png("%s/%s_close.png" % [_capture_dir, shot])



static func _diff(a: Image, b: Image) -> float:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				n += 1
	return float(n)


static func _avg(v: Array[float]) -> float:
	if v.is_empty():
		return 0.0
	var s := 0.0
	for x in v:
		s += x
	return s / v.size()


static func _pct(v: Array[float], p: float) -> float:
	if v.is_empty():
		return 0.0
	var c := v.duplicate()
	c.sort()
	return c[clampi(int(p * (c.size() - 1)), 0, c.size() - 1)]


## Jitter check: how often each poncho panel's swing reverses direction per second, per
## physics tick, between t0 and t1 of the routine (the steady part of the run). A smooth
## swing reverses a few times a second; jitter reverses nearly every tick.
## Size of frame-to-frame flicker: the mean |second difference| of each swing angle, in degrees.
## Smooth motion is near 0 however fast it is; a panel buzzing against a leg is not.
func _wobble(t0: float, t1: float) -> Dictionary:
	var rows: Array = _trace.filter(func(r: Array) -> bool: return r[0] >= t0 and r[0] <= t1)
	var out: Dictionary = {}
	if rows.size() < 3:
		return out
	for k: int in rows[0].size() - 1:
		var total := 0.0
		for j: int in range(2, rows.size()):
			total += absf(float(rows[j][k + 1]) - 2.0 * float(rows[j - 1][k + 1]) + float(rows[j - 2][k + 1]))
		out["panel_%d" % k] = snappedf(total / (rows.size() - 2), 0.01)
	return out


func _reversals(t0: float, t1: float) -> Dictionary:
	var rows: Array = _trace.filter(func(r: Array) -> bool: return r[0] >= t0 and r[0] <= t1)
	var out: Dictionary = {}
	if rows.size() < 3:
		return out
	var n_angles: int = rows[0].size() - 1
	for k: int in n_angles:
		var flips := 0
		var prev_d := 0.0
		for j: int in range(1, rows.size()):
			var d: float = float(rows[j][k + 1]) - float(rows[j - 1][k + 1])
			if absf(d) < 1e-5:
				continue
			if prev_d != 0.0 and signf(d) != signf(prev_d):
				flips += 1
			prev_d = d
		out["panel_%d" % k] = flips / (t1 - t0)
	return out

class_name EnvironmentTestController
extends Node3D
## Drives the isolated Phase 3 environment lighting & grounding test scene:
## spawns 200 placeholder enemies + cool-tinted contact shadows, bakes VoxelGI for the static
## arena, toggles dynamic ground effects (Ember fire patch + Tide puddle), and profiles real
## per-viewport GPU time for SSAO, Contact Shadows, VoxelGI, and SDFGI.

const CONTACT_SHADOW_SHADER_PATH := "res://render/contact_shadow.gdshader"

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var edge_pass: EdgePass
@export var lighting_controller: EnvironmentLightingController
@export var camera_rig: Node3D
@export var static_arena: Node3D
@export var dynamic_ground_effects: Node3D
@export var contact_shadows_root: Node3D
@export var enemies_multimesh: MultiMeshInstance3D
@export var enemy_contact_shadows: MultiMeshInstance3D
@export var voxel_gi: VoxelGI
@export var hud_label: Label
@export var enemy_material: StylizedMaterial

@export_group("Benchmark")
@export_range(1, 500, 1) var enemy_count: int = 200
@export var auto_pan_enabled: bool = false
@export var pan_speed: float = 0.4
@export var pan_amplitude: Vector2 = Vector2(2.0, 1.4)

var _pan_time: float = 0.0
var _benchmark_dir: String = ""
var _benchmark_started: bool = false
var _voxel_bake_ms: float = 0.0
var _gpu_ms_smooth: float = 0.0
var _cpu_ms_smooth: float = 0.0


func _ready() -> void:
	_parse_cli_args()
	_isolate_profile()
	_populate_enemies()
	_setup_prop_contact_shadows()
	_bake_voxel_gi()

	if render_controller != null and render_controller.get_world_viewport() != null:
		RenderingServer.viewport_set_measure_render_time(
			render_controller.get_world_viewport().get_viewport_rid(),
			true
		)

	if lighting_controller != null:
		lighting_controller.apply_profile()

	_update_hud()
	if not _benchmark_dir.is_empty():
		auto_pan_enabled = false
		call_deferred("_run_benchmark_sequence")


func _process(delta: float) -> void:
	if auto_pan_enabled:
		_pan_time += delta
		if camera_rig != null:
			camera_rig.global_position = Vector3(
				sin(_pan_time * pan_speed) * pan_amplitude.x,
				0.0,
				sin(_pan_time * pan_speed * 0.7) * pan_amplitude.y
			)
	if camera_controller != null:
		camera_controller.update_camera_transform()

	if render_controller != null and render_controller.get_world_viewport() != null:
		var vp_rid: RID = render_controller.get_world_viewport().get_viewport_rid()
		var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		var cpu_ms: float = RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		_gpu_ms_smooth = lerpf(_gpu_ms_smooth, gpu_ms, 0.15) if _gpu_ms_smooth > 0.0 else gpu_ms
		_cpu_ms_smooth = lerpf(_cpu_ms_smooth, cpu_ms, 0.15) if _cpu_ms_smooth > 0.0 else cpu_ms

	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	var profile: VisualStyleProfile = _get_profile()
	if profile == null:
		return

	match key_event.keycode:
		KEY_A:
			profile.ao_enabled = not profile.ao_enabled
		KEY_C:
			profile.contact_shadows_enabled = not profile.contact_shadows_enabled
		KEY_I:
			var next_mode: int = (int(profile.indirect_light_mode) + 1) % 3
			profile.indirect_light_mode = next_mode as VisualStyleProfile.IndirectLightMode
			profile.indirect_light_enabled = (next_mode != VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY)
		KEY_E:
			if enemies_multimesh != null:
				enemies_multimesh.visible = not enemies_multimesh.visible
				if enemy_contact_shadows != null:
					enemy_contact_shadows.visible = enemies_multimesh.visible
		KEY_G:
			if dynamic_ground_effects != null:
				dynamic_ground_effects.visible = not dynamic_ground_effects.visible
		KEY_SPACE:
			auto_pan_enabled = not auto_pan_enabled


func _isolate_profile() -> void:
	var base: VisualStyleProfile = _get_profile()
	if base == null:
		return
	var dup: VisualStyleProfile = base.duplicate() as VisualStyleProfile
	if render_controller != null:
		render_controller.style_profile = dup
	if camera_controller != null:
		camera_controller.style_profile = dup
	if edge_pass != null:
		edge_pass.style_profile = dup
	if lighting_controller != null:
		lighting_controller.style_profile = dup


func _get_profile() -> VisualStyleProfile:
	if lighting_controller != null and lighting_controller.style_profile != null:
		return lighting_controller.style_profile
	if render_controller != null:
		return render_controller.style_profile
	return null


func _populate_enemies() -> void:
	if enemies_multimesh == null or enemy_contact_shadows == null:
		return

	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.28
	body_mesh.height = 1.05
	body_mesh.radial_segments = 10
	body_mesh.rings = 4

	var body_mm := MultiMesh.new()
	body_mm.transform_format = MultiMesh.TRANSFORM_3D
	body_mm.mesh = body_mesh
	body_mm.instance_count = enemy_count

	var shadow_mesh := QuadMesh.new()
	shadow_mesh.size = Vector2(0.92, 0.92)
	shadow_mesh.orientation = PlaneMesh.FACE_Y

	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = load(CONTACT_SHADOW_SHADER_PATH) as Shader
	shadow_mat.set_shader_parameter("shape_boxiness", 0.0)
	shadow_mat.set_shader_parameter("inner_radius", 0.28)
	shadow_mat.set_shader_parameter("outer_radius", 0.92)

	var shadow_mm := MultiMesh.new()
	shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	shadow_mm.mesh = shadow_mesh
	shadow_mm.instance_count = enemy_count

	# Deterministic ring/grid layout around the center showcase so every enemy is clearly visible.
	var placed: int = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260311
	var attempts: int = 0
	var positions: Array[Vector2] = []

	while placed < enemy_count and attempts < enemy_count * 40:
		attempts += 1
		var x: float = rng.randf_range(-13.5, 13.5)
		var z: float = rng.randf_range(-9.5, 9.5)
		var pos2 := Vector2(x, z)

		# Keep hero center and main showcase props unobstructed.
		if pos2.length() < 2.2:
			continue
		if pos2.distance_to(Vector2(-4.6, -3.0)) < 1.8:
			continue
		if pos2.distance_to(Vector2(4.2, -2.6)) < 1.8:
			continue
		if pos2.distance_to(Vector2(-3.9, 2.9)) < 1.6:
			continue
		if pos2.distance_to(Vector2(3.8, 2.5)) < 1.7:
			continue
		if pos2.distance_to(Vector2(0.5, 4.1)) < 1.8:
			continue

		var too_close: bool = false
		for existing: Vector2 in positions:
			if existing.distance_squared_to(pos2) < 0.72 * 0.72:
				too_close = true
				break
		if too_close:
			continue

		positions.append(pos2)
		var yaw: float = rng.randf_range(0.0, TAU)
		var scale_y: float = rng.randf_range(0.92, 1.10)
		var body_basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(1.0, scale_y, 1.0))
		var body_xform := Transform3D(body_basis, Vector3(x, 0.525 * scale_y, z))
		body_mm.set_instance_transform(placed, body_xform)

		var shadow_xform := Transform3D(Basis.IDENTITY, Vector3(x, 0.018, z))
		shadow_mm.set_instance_transform(placed, shadow_xform)
		placed += 1

	body_mm.visible_instance_count = placed
	shadow_mm.visible_instance_count = placed

	enemies_multimesh.multimesh = body_mm
	if enemy_material != null:
		enemies_multimesh.material_override = enemy_material
	enemies_multimesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	enemies_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	enemy_contact_shadows.multimesh = shadow_mm
	enemy_contact_shadows.material_override = shadow_mat
	enemy_contact_shadows.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	enemy_contact_shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _setup_prop_contact_shadows() -> void:
	if contact_shadows_root == null:
		return
	var props: Array[Dictionary] = [
		{"name": "CS_Shinobi", "pos": Vector3(0.0, 0.018, 0.0), "size": Vector2(1.55, 1.55), "box": 0.0, "yaw": 0.0},
		{"name": "CS_PillarNW", "pos": Vector3(-4.6, 0.018, -3.0), "size": Vector2(2.35, 2.35), "box": 0.85, "yaw": 0.0},
		{"name": "CS_TerracottaNE", "pos": Vector3(4.2, 0.018, -2.6), "size": Vector2(2.5, 2.5), "box": 0.85, "yaw": 45.0},
		{"name": "CS_MossSW", "pos": Vector3(-3.9, 0.018, 2.9), "size": Vector2(2.15, 2.15), "box": 0.0, "yaw": 0.0},
		{"name": "CS_BrassOrbSE", "pos": Vector3(3.8, 0.018, 2.5), "size": Vector2(2.05, 2.05), "box": 0.0, "yaw": 0.0},
		{"name": "CS_SteppedStoneS", "pos": Vector3(0.5, 0.018, 4.1), "size": Vector2(2.5, 2.5), "box": 0.85, "yaw": -22.5},
		{"name": "CS_ThinPostA", "pos": Vector3(-1.9, 0.018, -2.1), "size": Vector2(0.55, 0.55), "box": 0.0, "yaw": 0.0},
		{"name": "CS_ThinPostB", "pos": Vector3(2.1, 0.018, -1.6), "size": Vector2(0.55, 0.55), "box": 0.0, "yaw": 0.0},
	]

	var shader: Shader = load(CONTACT_SHADOW_SHADER_PATH) as Shader
	for spec: Dictionary in props:
		var mi := MeshInstance3D.new()
		mi.name = String(spec["name"])
		var quad := QuadMesh.new()
		quad.size = spec["size"] as Vector2
		quad.orientation = PlaneMesh.FACE_Y
		mi.mesh = quad

		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("shape_boxiness", float(spec["box"]))
		mat.set_shader_parameter("inner_radius", 0.38)
		mat.set_shader_parameter("outer_radius", 0.94)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.position = spec["pos"] as Vector3
		mi.rotation_degrees = Vector3(0.0, float(spec["yaw"]), 0.0)
		contact_shadows_root.add_child(mi)


func _bake_voxel_gi() -> void:
	if voxel_gi == null or static_arena == null:
		return
	var start_us: int = Time.get_ticks_usec()
	voxel_gi.bake(static_arena, false)
	_voxel_bake_ms = float(Time.get_ticks_usec() - start_us) / 1000.0
	print("EnvironmentTestController: VoxelGI baked in %.2f ms" % _voxel_bake_ms)


func _mode_label(profile: VisualStyleProfile) -> String:
	if profile == null or not profile.indirect_light_enabled:
		return "OFF (Ambient Only)"
	match profile.indirect_light_mode:
		VisualStyleProfile.IndirectLightMode.VOXEL_GI:
			return "VoxelGI"
		VisualStyleProfile.IndirectLightMode.SDFGI:
			return "SDFGI"
		_:
			return "Ambient Only"


func _update_hud() -> void:
	if hud_label == null:
		return
	var profile: VisualStyleProfile = _get_profile()
	var ao_str: String = "ON" if (profile != null and profile.ao_enabled) else "OFF"
	var cs_str: String = "ON" if (profile != null and profile.contact_shadows_enabled) else "OFF"
	var gi_str: String = _mode_label(profile)
	var enemies_vis: int = enemies_multimesh.multimesh.visible_instance_count if (enemies_multimesh != null and enemies_multimesh.visible and enemies_multimesh.multimesh != null) else 0
	var ground_str: String = "ON" if (dynamic_ground_effects != null and dynamic_ground_effects.visible) else "OFF"

	hud_label.text = (
		"Render Phase 3: Environment Lighting (%d enemies | GPU: %.3f ms | CPU: %.3f ms)\n" % [
			enemies_vis, _gpu_ms_smooth, _cpu_ms_smooth
		]
		+ "SSAO: %s | Contact Shadows: %s | Indirect GI: %s | Dynamic Ground: %s\n" % [
			ao_str, cs_str, gi_str, ground_str
		]
		+ "[A] SSAO  [C] Contact Shadows  [I] Cycle GI (Off/VoxelGI/SDFGI)  [E] Enemies  [G] Ground FX  [Space] Pan"
	)


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--benchmark-dir="):
			_benchmark_dir = arg.trim_prefix("--benchmark-dir=").strip_edges()


func _run_benchmark_sequence() -> void:
	if _benchmark_started or _benchmark_dir.is_empty():
		return
	_benchmark_started = true

	var abs_dir: String = ProjectSettings.globalize_path(_benchmark_dir) if _benchmark_dir.begins_with("res://") else _benchmark_dir
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var profile: VisualStyleProfile = _get_profile()
	if profile == null or render_controller == null:
		push_error("EnvironmentTestController: Missing profile or render_controller.")
		get_tree().quit(1)
		return

	var vp: SubViewport = render_controller.get_world_viewport()
	var vp_rid: RID = vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var cases: Array[Dictionary] = [
		{"id": "01_baseline_off", "ao": false, "cs": false, "gi": false, "mode": VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY},
		{"id": "02_ssao_only", "ao": true, "cs": false, "gi": false, "mode": VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY},
		{"id": "03_contact_only", "ao": false, "cs": true, "gi": false, "mode": VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY},
		{"id": "04_voxelgi_only", "ao": false, "cs": false, "gi": true, "mode": VisualStyleProfile.IndirectLightMode.VOXEL_GI},
		{"id": "05_sdfgi_only", "ao": false, "cs": false, "gi": true, "mode": VisualStyleProfile.IndirectLightMode.SDFGI},
		{"id": "06_all_voxelgi", "ao": true, "cs": true, "gi": true, "mode": VisualStyleProfile.IndirectLightMode.VOXEL_GI},
		{"id": "07_all_sdfgi", "ao": true, "cs": true, "gi": true, "mode": VisualStyleProfile.IndirectLightMode.SDFGI},
	]

	var baseline_gpu: float = -1.0
	print("=== T-011 GPU BENCHMARK (200 enemies, 640x360 Forward+, VoxelGI bake=%.2f ms) ===" % _voxel_bake_ms)

	for entry: Dictionary in cases:
		profile.ao_enabled = bool(entry["ao"])
		profile.contact_shadows_enabled = bool(entry["cs"])
		profile.indirect_light_enabled = bool(entry["gi"])
		profile.indirect_light_mode = int(entry["mode"]) as VisualStyleProfile.IndirectLightMode
		if lighting_controller != null:
			lighting_controller.apply_profile()
		_update_hud()

		# Warm up GI cascades / pipelines for 18 frames before sampling.
		for _w: int in range(18):
			await RenderingServer.frame_post_draw

		var gpu_sum: float = 0.0
		var cpu_sum: float = 0.0
		var sample_count: int = 40
		for _s: int in range(sample_count):
			await RenderingServer.frame_post_draw
			gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)

		var avg_gpu: float = gpu_sum / float(sample_count)
		var avg_cpu: float = cpu_sum / float(sample_count)
		if baseline_gpu < 0.0:
			baseline_gpu = avg_gpu
		var delta_gpu: float = avg_gpu - baseline_gpu

		print("CASE %-18s | GPU: %6.3f ms (delta %+6.3f ms) | CPU: %6.3f ms" % [
			String(entry["id"]), avg_gpu, delta_gpu, avg_cpu
		])

		render_controller.capture_world_frame().save_png(abs_dir.path_join("%s_viewport.png" % String(entry["id"])))

	# Also capture recommended SDFGI + all features full window screenshot.
	profile.ao_enabled = true
	profile.contact_shadows_enabled = true
	profile.indirect_light_enabled = true
	profile.indirect_light_mode = VisualStyleProfile.IndirectLightMode.SDFGI
	if lighting_controller != null:
		lighting_controller.apply_profile()
	_update_hud()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("07_all_sdfgi_window.png"))

	print("EnvironmentTestController: Benchmark complete in ", abs_dir)
	get_tree().quit(0)

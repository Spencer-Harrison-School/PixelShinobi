class_name EdgesTestController
extends Node3D
## Drives the isolated Phase 4 readability test scene (EdgePass, narrow rim lighting,
## quantized specular) with the Shinobi Mage model, a full room of enemies, architectural
## walls against background pixels, and opted-out emissive/ground materials.

const SHINOBI_MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")
const CONTACT_SHADOW_SHADER_PATH := "res://render/contact_shadow.gdshader"
const RAMP_CLOTH_PATH := "res://render/ramps/ramp_cloth_soft.tres"

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var edge_pass: EdgePass
@export var camera_rig: Node3D
@export var shinobi_anchor: Node3D
@export var enemies_root: Node3D
@export var contact_shadows_root: Node3D
@export var hud_label: Label
@export var enemy_grunt_material: StylizedMaterial
@export var enemy_elite_material: StylizedMaterial

@export_group("Readability Setup")
@export_range(4, 120, 1) var enemy_count: int = 36
@export var auto_pan_enabled: bool = false
@export var pan_speed: float = 0.45
@export var pan_amplitude: Vector2 = Vector2(2.2, 1.4)

var _pan_time: float = 0.0
var _capture_dir: String = ""
var _capture_started: bool = false
var _gpu_ms_smooth: float = 0.0


func _ready() -> void:
	_parse_cli_args()
	_isolate_profile()
	_spawn_shinobi()
	_spawn_enemy_room()

	if render_controller != null and render_controller.get_world_viewport() != null:
		RenderingServer.viewport_set_measure_render_time(
			render_controller.get_world_viewport().get_viewport_rid(),
			true
		)

	if lighting_controller != null:
		lighting_controller.apply_profile()
	if edge_pass != null:
		edge_pass.apply_profile()

	_update_hud()
	if not _capture_dir.is_empty():
		auto_pan_enabled = false
		call_deferred("_run_capture_sequence")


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
		_gpu_ms_smooth = lerpf(_gpu_ms_smooth, gpu_ms, 0.15) if _gpu_ms_smooth > 0.0 else gpu_ms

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
		KEY_E:
			profile.edges_enabled = not profile.edges_enabled
		KEY_R:
			profile.rim_enabled = not profile.rim_enabled
		KEY_Q:
			profile.specular_enabled = not profile.specular_enabled
		KEY_D:
			if edge_pass != null:
				edge_pass.debug_visualize_classes = not edge_pass.debug_visualize_classes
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
	if lighting_controller != null:
		lighting_controller.style_profile = dup
	if edge_pass != null:
		edge_pass.style_profile = dup


func _get_profile() -> VisualStyleProfile:
	if lighting_controller != null and lighting_controller.style_profile != null:
		return lighting_controller.style_profile
	if render_controller != null:
		return render_controller.style_profile
	return null


func _spawn_shinobi() -> void:
	if shinobi_anchor == null:
		return
	var model: Node3D = SHINOBI_MODEL.instantiate() as Node3D
	model.name = "ShinobiMage"
	model.rotation_degrees.y = -25.0
	shinobi_anchor.add_child(model)
	_stylize_shinobi_materials(model)


func _stylize_shinobi_materials(node: Node) -> void:
	var cloth_ramp: Texture2D = load(RAMP_CLOTH_PATH) as Texture2D
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for i: int in range(mesh.get_surface_count()):
				var src: Material = mi.get_active_material(i)
				var mat_name: String = src.resource_name if src != null else ""
				var sm := StylizedMaterial.new()
				sm.double_sided = true
				sm.ramp_texture = cloth_ramp
				if src is BaseMaterial3D:
					var base: BaseMaterial3D = src as BaseMaterial3D
					sm.base_color = base.albedo_color
					sm.roughness = maxf(base.roughness, 0.55)
					sm.metallic = base.metallic
				else:
					sm.base_color = Color(0.24, 0.34, 0.62, 1.0)

				if mat_name == "Eyes":
					sm.base_color = Color(0.98, 0.86, 0.38, 1.0)
					sm.emission_color = Color(1.0, 0.84, 0.34, 1.0)
					sm.emission_intensity = 3.2
					# Opt out of EdgePass so small glowing eyes stay crisp and never get outlined over.
					sm.edge_strength = 0.0
					sm.rim_strength = 0.0
				elif mat_name == "Trim":
					sm.emission_color = sm.base_color
					sm.emission_intensity = 0.45
					sm.rim_strength = 0.35
					sm.edge_strength = 1.0
				else:
					sm.rim_strength = 0.38
					sm.rim_power = 3.4
					sm.rim_threshold = 0.38
					sm.edge_strength = 1.0
					sm.specular_intensity = 0.0
				mi.set_surface_override_material(i, sm)

	for child: Node in node.get_children():
		_stylize_shinobi_materials(child)


func _spawn_enemy_room() -> void:
	if enemies_root == null or contact_shadows_root == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260412

	var grunt_mesh := CapsuleMesh.new()
	grunt_mesh.radius = 0.30
	grunt_mesh.height = 1.12
	grunt_mesh.radial_segments = 12
	grunt_mesh.rings = 5

	var elite_mesh := CylinderMesh.new()
	elite_mesh.top_radius = 0.38
	elite_mesh.bottom_radius = 0.48
	elite_mesh.height = 1.55
	elite_mesh.radial_segments = 14

	var shadow_shader: Shader = load(CONTACT_SHADOW_SHADER_PATH) as Shader
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = shadow_shader
	shadow_mat.set_shader_parameter("shape_boxiness", 0.0)
	shadow_mat.set_shader_parameter("inner_radius", 0.30)
	shadow_mat.set_shader_parameter("outer_radius", 0.92)

	var positions: Array[Vector2] = []
	var placed: int = 0
	var attempts: int = 0

	while placed < enemy_count and attempts < enemy_count * 40:
		attempts += 1
		var x: float = rng.randf_range(-8.4, 8.4)
		var z: float = rng.randf_range(-5.4, 5.4)
		var p := Vector2(x, z)

		# Keep clear hero pocket around the Shinobi Mage and central pillars.
		if p.length() < 1.9:
			continue
		if p.distance_to(Vector2(-4.4, -2.5)) < 1.5:
			continue
		if p.distance_to(Vector2(4.2, -2.2)) < 1.5:
			continue
		if p.distance_to(Vector2(-3.8, 2.4)) < 1.5:
			continue
		if p.distance_to(Vector2(3.6, 2.2)) < 1.5:
			continue

		var too_close: bool = false
		for existing: Vector2 in positions:
			if existing.distance_squared_to(p) < 1.15 * 1.15:
				too_close = true
				break
		if too_close:
			continue

		positions.append(p)
		var is_elite: bool = (placed % 6 == 0)

		var enemy := MeshInstance3D.new()
		enemy.name = ("Elite_%02d" if is_elite else "Grunt_%02d") % placed
		enemy.mesh = elite_mesh if is_elite else grunt_mesh
		enemy.material_override = enemy_elite_material if is_elite else enemy_grunt_material
		enemy.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		enemy.position = Vector3(x, 0.775 if is_elite else 0.56, z)
		enemies_root.add_child(enemy)

		var cs := MeshInstance3D.new()
		cs.name = "CS_Enemy_%02d" % placed
		var quad := QuadMesh.new()
		quad.size = Vector2(1.25, 1.25) if is_elite else Vector2(0.95, 0.95)
		quad.orientation = PlaneMesh.FACE_Y
		cs.mesh = quad
		cs.material_override = shadow_mat
		cs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cs.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		cs.position = Vector3(x, 0.018, z)
		contact_shadows_root.add_child(cs)

		placed += 1


func _update_hud() -> void:
	if hud_label == null:
		return
	var profile: VisualStyleProfile = _get_profile()
	var edges_str: String = "ON" if (profile != null and profile.edges_enabled) else "OFF"
	var rim_str: String = "ON" if (profile != null and profile.rim_enabled) else "OFF"
	var spec_str: String = "ON" if (profile != null and profile.specular_enabled) else "OFF"
	var dbg_str: String = "ON" if (edge_pass != null and edge_pass.debug_visualize_classes) else "OFF"

	hud_label.text = (
		"Render Phase 4: Illustrative Edges, Rim & Specular (%d enemies + Shinobi Mage | GPU: %.3f ms)\n" % [
			enemies_root.get_child_count() if enemies_root != null else 0, _gpu_ms_smooth
		]
		+ "EdgePass (1px): %s | Rim: %s | Quantized Specular: %s | Debug Classes: %s\n" % [
			edges_str, rim_str, spec_str, dbg_str
		]
		+ "[E] Edges  [R] Rim  [Q] Specular  [D] Debug Edge Classes  [Space] Pan"
	)


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=").strip_edges()


func _run_capture_sequence() -> void:
	if _capture_started or _capture_dir.is_empty():
		return
	_capture_started = true

	var abs_dir: String = ProjectSettings.globalize_path(_capture_dir) if _capture_dir.begins_with("res://") else _capture_dir
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var profile: VisualStyleProfile = _get_profile()
	if profile == null or render_controller == null or edge_pass == null:
		push_error("EdgesTestController: Missing profile or controllers.")
		get_tree().quit(1)
		return

	var vp: SubViewport = render_controller.get_world_viewport()
	var vp_rid: RID = vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	if lighting_controller != null and lighting_controller.firefly_field != null:
		lighting_controller.firefly_field.set_process(false)

	# 1. Phase 3 baseline (Edges OFF, Rim OFF, Specular OFF)
	profile.edges_enabled = false
	profile.rim_enabled = false
	profile.specular_enabled = false
	edge_pass.debug_visualize_classes = false
	if lighting_controller != null:
		lighting_controller.apply_profile()
	edge_pass.apply_profile()
	_update_hud()
	var gpu_off: float = await _measure_gpu_ms(vp_rid, 12, 30)
	render_controller.capture_world_frame().save_png(abs_dir.path_join("edges_off_viewport.png"))

	# 2. Phase 4 full (Edges ON, Rim ON, Specular ON)
	profile.edges_enabled = true
	profile.rim_enabled = true
	profile.specular_enabled = true
	edge_pass.debug_visualize_classes = false
	if lighting_controller != null:
		lighting_controller.apply_profile()
	edge_pass.apply_profile()
	_update_hud()
	var gpu_on: float = await _measure_gpu_ms(vp_rid, 12, 30)
	render_controller.capture_world_frame().save_png(abs_dir.path_join("edges_on_viewport.png"))
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("edges_on_window.png"))

	# 3. Debug edge classification view (verifies 1px thickness, 0 bg edges, material opt-out)
	edge_pass.debug_visualize_classes = true
	edge_pass.apply_profile()
	_update_hud()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	render_controller.capture_world_frame().save_png(abs_dir.path_join("edges_debug_classes_viewport.png"))

	edge_pass.debug_visualize_classes = false
	print("=== T-012 GPU TIMING (36 enemies + Shinobi Mage, 640x360 Forward+) ===")
	print("Phase 3 baseline (Edges/Rim/Spec OFF): %.3f ms" % gpu_off)
	print("Phase 4 full     (Edges/Rim/Spec ON) : %.3f ms (delta %+.3f ms)" % [gpu_on, gpu_on - gpu_off])
	print("EdgesTestController: Capture complete in ", abs_dir)
	get_tree().quit(0)


func _measure_gpu_ms(vp_rid: RID, warmup: int, samples: int) -> float:
	for _w: int in range(warmup):
		await RenderingServer.frame_post_draw
	var total: float = 0.0
	for _s: int in range(samples):
		await RenderingServer.frame_post_draw
		total += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
	return total / float(samples)

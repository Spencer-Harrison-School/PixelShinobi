class_name ShinobiModelPreview
extends Node3D
## Preview of the Shinobi Mage model under a fixed camera.
## Optional capture (also writes a point-sampled pixelated copy beside it):
##   godot --path game --resolution 960x960 res://actors/player/model/shinobi_preview.tscn -- --capture=C:/out/shot.png --pitch=35 --pixel=5

const MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")
const STYLE: VisualStyleProfile = preload("res://render/default_visual_style_profile.tres")
const FIREFLIES: PackedScene = preload("res://render/fireflies/firefly_field.tscn")

var _preview_camera: PixelCameraController


func _ready() -> void:
	var profile: VisualStyleProfile = STYLE.duplicate() as VisualStyleProfile
	profile.camera_pitch_degrees = _arg_float("--pitch=", 35.0)
	profile.ortho_size = 2.3
	profile.internal_resolution = Vector2i(320, 320)
	profile.indirect_light_enabled = false
	profile.volumetric_fog_enabled = false
	var renderer := PixelRenderController.new()
	renderer.style_profile = profile
	add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var world := Node3D.new()
	renderer.get_world_viewport().add_child(world)
	var model := MODEL.instantiate() as Node3D
	model.rotation_degrees.y = -25.0
	world.add_child(model)
	var materials := ShinobiNatureRenderer.new()
	materials.model_root = model
	materials.style_profile = profile
	world.add_child(materials)
	materials.set_stylized_enabled(true)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("232838")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9aa6c8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff1d6")
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	world.add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	ground.mesh = plane
	var ground_mat := StylizedMaterial.new()
	ground_mat.base_color = Color("3a4152")
	ground.material_override = ground_mat
	world.add_child(ground)

	var fireflies: PixelFireflies = FIREFLIES.instantiate() as PixelFireflies
	fireflies.count = 5
	fireflies.local_light_count = 5
	fireflies.field_size = Vector3(2.0, 1.4, 2.5)
	fireflies.local_light_range = 0.9
	world.add_child(fireflies)
	EnvironmentLightingController.attach_to_stage(world, world_env, sun, profile, fireflies)

	var focus := Node3D.new()
	focus.position.y = 0.9
	world.add_child(focus)
	var cam := PixelCameraController.new()
	cam.style_profile = profile
	cam.camera_rig = focus
	cam.follow_offset_distance = 20.0
	world.add_child(cam)
	cam.make_current()
	_preview_camera = cam

	var capture: String = _arg("--capture=")
	if capture != "":
		for i in 8:
			await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(capture)
		var px: int = int(_arg_float("--pixel=", 0.0))
		if px > 1:
			var w: int = img.get_width()
			var h: int = img.get_height()
			img.resize(w / px, h / px, Image.INTERPOLATE_NEAREST)
			img.resize(w, h, Image.INTERPOLATE_NEAREST)
			img.save_png(capture.get_basename() + "_px.png")
		get_tree().quit()


func frame_death_pose() -> void:
	_preview_camera.camera_rig.position = Vector3(0.0, 0.4, 0.6)
	_preview_camera.style_profile.ortho_size = 2.8


func _arg(prefix: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _arg_float(prefix: String, fallback: float) -> float:
	var v: String = _arg(prefix)
	return v.to_float() if v != "" else fallback

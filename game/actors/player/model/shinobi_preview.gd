extends Node3D
## Preview of the Shinobi Mage model under a fixed camera.
## Optional capture (also writes a point-sampled pixelated copy beside it):
##   godot --path game --resolution 960x960 res://actors/player/model/shinobi_preview.tscn -- --capture=C:/out/shot.png --pitch=35 --pixel=5

const MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")


func _ready() -> void:
	var pitch_deg: float = _arg_float("--pitch=", 35.0)
	var model := MODEL.instantiate() as Node3D
	model.rotation_degrees.y = -25.0
	add_child(model)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("232838")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9aa6c8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff1d6")
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	ground.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color("3a4152")
	ground.material_override = ground_mat
	add_child(ground)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	var pitch: float = deg_to_rad(pitch_deg)
	cam.position = Vector3(0.0, 0.9, 0.0) + Vector3(0.0, sin(pitch), cos(pitch)) * 20.0
	cam.rotation_degrees = Vector3(-pitch_deg, 0.0, 0.0)
	add_child(cam)
	cam.make_current()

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


func _arg(prefix: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _arg_float(prefix: String, fallback: float) -> float:
	var v: String = _arg(prefix)
	return v.to_float() if v != "" else fallback

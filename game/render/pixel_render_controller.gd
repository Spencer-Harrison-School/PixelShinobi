@tool
class_name PixelRenderController
extends Control
## Owns the low-resolution 3D SubViewport, nearest-neighbor integer upscale,
## and native-resolution UI layer overlay.

# Leave a full neighbor texel beyond the half-pixel snap residual for screen-space passes.
const PRESENTATION_PADDING: int = 2
const PRESENTATION_SHADER: Shader = preload("res://render/pixel_presentation.gdshader")
const INK_PRINT_SHADER: Shader = preload("res://render/shaders/ink_print_post.gdshader")
const SCREENTONE_SHADER: Shader = preload("res://render/shaders/manga_screentone_post.gdshader")

signal internal_resolution_changed(new_resolution: Vector2i)
signal display_scale_changed(scale_factor: int, display_size: Vector2)

@export var style_profile: VisualStyleProfile:
	set(value):
		if style_profile == value:
			return
		if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.disconnect(_on_style_profile_changed)
		style_profile = value
		if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.connect(_on_style_profile_changed)
		if is_inside_tree():
			apply_profile()

@export var backdrop_color: Color = Color(0.05, 0.05, 0.07, 1.0):
	set(value):
		backdrop_color = value
		if backdrop_rect != null:
			backdrop_rect.color = backdrop_color

@export var forward_world_input: bool = false
@export var fallback_internal_resolution: Vector2i = Vector2i(960, 540)

@export_group("Scene References")
@export var world_viewport: SubViewport
@export var display_rect: TextureRect
@export var backdrop_rect: ColorRect
@export var ui_layer: CanvasLayer

var current_integer_scale: int = 1
var current_display_size: Vector2 = Vector2(640.0, 360.0)
var _presentation_camera: PixelCameraController
var _presentation_material: ShaderMaterial
var _original_display_material: Material
var _sample_origin: Vector2 = Vector2.ZERO
## T-112: manga screentone pass, a full-rect ColorRect on a CanvasLayer inside the world
## SubViewport, so it tones the 3D render at internal resolution and never the native UI.
var _screentone_layer: CanvasLayer
var _screentone_material: ShaderMaterial


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Read the snap residual after the camera has followed the logical rig.
	process_priority = 110
	_resolve_or_create_nodes()

	if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.connect(_on_style_profile_changed)
	if not resized.is_connected(update_display_layout):
		resized.connect(update_display_layout)

	var root_vp: Viewport = get_viewport()
	if root_vp != null and not root_vp.size_changed.is_connected(update_display_layout):
		root_vp.size_changed.connect(update_display_layout)

	apply_profile()


func _exit_tree() -> void:
	# Presets can create the pass during a frame in which this renderer is removed.
	if _screentone_layer != null and _screentone_layer.get_parent() == null:
		_screentone_layer.free()
		_screentone_layer = null
	if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.disconnect(_on_style_profile_changed)
	if resized.is_connected(update_display_layout):
		resized.disconnect(update_display_layout)
	var root_vp: Viewport = get_viewport()
	if root_vp != null and root_vp.size_changed.is_connected(update_display_layout):
		root_vp.size_changed.disconnect(update_display_layout)


func _process(_delta: float) -> void:
	_update_world_presentation()


func _unhandled_input(event: InputEvent) -> void:
	if forward_world_input:
		push_world_input(event)


func push_world_input(event: InputEvent) -> void:
	if world_viewport == null:
		return
	var forwarded: InputEvent = event.duplicate() as InputEvent
	if forwarded is InputEventMouse:
		var mouse: InputEventMouse = forwarded as InputEventMouse
		mouse.position = screen_to_world_viewport_pos(mouse.position)
		mouse.global_position = mouse.position
		if mouse is InputEventMouseMotion and display_rect != null:
			var motion: InputEventMouseMotion = mouse as InputEventMouseMotion
			var factor: Vector2 = Vector2(get_internal_resolution()) / display_rect.get_global_rect().size.max(Vector2.ONE)
			motion.relative *= factor
	world_viewport.push_input(forwarded, true)


func get_internal_resolution() -> Vector2i:
	if style_profile != null and style_profile.native_resolution_enabled:
		var display_size: Vector2 = size
		if display_size.x < 1.0 or display_size.y < 1.0:
			display_size = get_viewport().get_visible_rect().size
		return Vector2i(maxi(1, roundi(display_size.x)), maxi(1, roundi(display_size.y)))
	if style_profile != null:
		return style_profile.internal_resolution
	return Vector2i(
		maxi(VisualStyleProfile.MIN_RESOLUTION.x, fallback_internal_resolution.x),
		maxi(VisualStyleProfile.MIN_RESOLUTION.y, fallback_internal_resolution.y)
	)


func set_internal_resolution(resolution: Vector2i) -> void:
	if style_profile != null:
		style_profile.internal_resolution = resolution
	else:
		fallback_internal_resolution = Vector2i(
			maxi(VisualStyleProfile.MIN_RESOLUTION.x, resolution.x),
			maxi(VisualStyleProfile.MIN_RESOLUTION.y, resolution.y)
		)
		apply_profile()


func get_world_viewport() -> SubViewport:
	return world_viewport


## Read the centered logical frame for pixel comparisons and screenshot exports.
func capture_world_frame() -> Image:
	var image: Image = world_viewport.get_texture().get_image()
	var ss: int = _get_supersample_factor()
	var frame: Vector2i = get_internal_resolution() * ss
	var size_with_padding: Vector2i = image.get_size()
	if size_with_padding == frame:
		return image
	return image.get_region(Rect2i((size_with_padding - frame) / 2, frame))


func get_ui_layer() -> CanvasLayer:
	return ui_layer


## Converts a root-window screen position (e.g. mouse cursor) into WorldViewport pixel coordinates.
func screen_to_world_viewport_pos(screen_pos: Vector2) -> Vector2:
	if display_rect == null or world_viewport == null:
		return screen_pos
	var rect: Rect2 = display_rect.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return screen_pos
	var norm: Vector2 = (screen_pos - rect.position) / rect.size
	var ss: float = float(_get_supersample_factor())
	return (norm * Vector2(get_internal_resolution()) + _sample_origin) * ss


func _get_supersample_factor() -> int:
	if style_profile != null and not style_profile.native_resolution_enabled and style_profile.supersample_2x_enabled:
		return 2
	return 1


func apply_profile() -> void:
	_resolve_or_create_nodes()
	var target_res: Vector2i = get_internal_resolution()

	if backdrop_rect != null:
		backdrop_rect.color = backdrop_color

	var padding: int = PRESENTATION_PADDING if is_instance_valid(_presentation_camera) else 0
	var ss: int = _get_supersample_factor()
	var res_changed: bool = world_viewport != null and (world_viewport.size / ss) - Vector2i.ONE * (2 * padding) != target_res
	if world_viewport != null:
		world_viewport.msaa_3d = Viewport.MSAA_4X if style_profile != null and style_profile.native_resolution_enabled else Viewport.MSAA_DISABLED
		world_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		world_viewport.use_taa = false
		world_viewport.use_debanding = false
		world_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		world_viewport.scaling_3d_scale = 1.0
		world_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	if display_rect != null and world_viewport != null:
		if not Engine.is_editor_hint() or display_rect.texture == null:
			display_rect.texture = world_viewport.get_texture()
		display_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		display_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		display_rect.stretch_mode = TextureRect.STRETCH_SCALE
		display_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_apply_screentone()
	update_display_layout()
	if res_changed:
		internal_resolution_changed.emit(target_res)


func update_display_layout() -> void:
	if not is_inside_tree():
		return
	var avail: Vector2 = size
	if avail.x <= 0.0 or avail.y <= 0.0:
		var root_vp: Viewport = get_viewport()
		if root_vp != null:
			avail = root_vp.get_visible_rect().size
	if avail.x <= 0.0 or avail.y <= 0.0:
		return

	var internal: Vector2i = get_internal_resolution()
	var sharp_bilinear: bool = style_profile != null and not style_profile.native_resolution_enabled and style_profile.sharp_bilinear_enabled
	var use_integer: bool = (style_profile.integer_scaling if style_profile != null else true) and not sharp_bilinear and not (style_profile != null and style_profile.native_resolution_enabled)

	var new_scale: int = 1
	var target_size: Vector2
	if use_integer and avail.x >= float(internal.x) and avail.y >= float(internal.y):
		var scale_x: int = int(floorf(avail.x / float(internal.x)))
		var scale_y: int = int(floorf(avail.y / float(internal.y)))
		new_scale = maxi(1, mini(scale_x, scale_y))
		target_size = Vector2(internal * new_scale)
	else:
		var fit_scale: float = minf(avail.x / float(internal.x), avail.y / float(internal.y))
		new_scale = maxi(1, int(floorf(fit_scale)))
		target_size = (Vector2(internal) * fit_scale).floor()

	var changed: bool = (new_scale != current_integer_scale) or (target_size != current_display_size)
	current_integer_scale = new_scale
	current_display_size = target_size

	if display_rect != null:
		display_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		display_rect.position = ((avail - target_size) * 0.5).floor()
		display_rect.size = target_size

	_update_world_presentation()
	if changed:
		display_scale_changed.emit(current_integer_scale, current_display_size)


func _update_world_presentation() -> void:
	if display_rect == null or world_viewport == null:
		return
	var frame: Vector2i = get_internal_resolution()
	var ss: int = _get_supersample_factor()
	var sharp_bilinear: bool = style_profile != null and not style_profile.native_resolution_enabled and style_profile.sharp_bilinear_enabled
	var hybrid_bloom: bool = style_profile != null and not style_profile.native_resolution_enabled and style_profile.hybrid_bloom_enabled and style_profile.bloom_enabled
	var camera: PixelCameraController = world_viewport.get_camera_3d() as PixelCameraController
	var profile_subpixel: bool = style_profile == null or (not style_profile.native_resolution_enabled and style_profile.camera_subpixel_enabled)
	var integer_fit: bool = current_integer_scale > 1 and current_display_size == Vector2(frame * current_integer_scale)
	var continuous_fit: bool = sharp_bilinear and current_display_size.y > float(frame.y)
	var subpixel_active: bool = profile_subpixel and (integer_fit or continuous_fit) and camera != null and camera.is_snap_enabled()
	var needs_shader: bool = subpixel_active or sharp_bilinear or ss > 1 or hybrid_bloom

	display_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if hybrid_bloom else CanvasItem.TEXTURE_FILTER_NEAREST

	if not needs_shader:
		if world_viewport.size != frame:
			world_viewport.size = frame
		if is_instance_valid(_presentation_camera):
			_presentation_camera.set_presentation_frame(0, 0)
		_presentation_camera = null
		_sample_origin = Vector2.ZERO
		if _presentation_material != null and display_rect.material == _presentation_material:
			display_rect.material = _original_display_material
		return

	var padding: int = PRESENTATION_PADDING if subpixel_active else 0
	var padded_logical: Vector2i = frame + Vector2i.ONE * (2 * padding)
	var target_vp_size: Vector2i = padded_logical * ss
	if world_viewport.size != target_vp_size:
		world_viewport.size = target_vp_size

	if subpixel_active:
		if _presentation_camera != camera:
			if is_instance_valid(_presentation_camera):
				_presentation_camera.set_presentation_frame(0, 0)
			_presentation_camera = camera
		camera.set_presentation_frame(frame.y, padding)
		var shift: Vector2 = camera.snap_residual_pixels * Vector2(1.0, -1.0)
		var display_scale: float = current_display_size.y / maxf(float(frame.y), 1.0)
		# Half-up rounding keeps the sampling phase consistent across snap boundaries.
		_sample_origin = Vector2.ONE * padding + (shift * display_scale + Vector2.ONE * 0.5).floor() / display_scale
	else:
		if is_instance_valid(_presentation_camera):
			_presentation_camera.set_presentation_frame(0, 0)
		_presentation_camera = null
		_sample_origin = Vector2.ZERO

	if _presentation_material == null:
		_presentation_material = ShaderMaterial.new()
		_presentation_material.shader = PRESENTATION_SHADER
	if display_rect.material != _presentation_material:
		_original_display_material = display_rect.material
		display_rect.material = _presentation_material
	_presentation_material.set_shader_parameter("frame_size", Vector2(frame))
	_presentation_material.set_shader_parameter("sample_origin", _sample_origin)
	_presentation_material.set_shader_parameter("supersample_factor", float(ss))
	_presentation_material.set_shader_parameter("sharp_bilinear_enabled", sharp_bilinear)
	_presentation_material.set_shader_parameter("hybrid_bloom_enabled", hybrid_bloom)
	if style_profile != null:
		_presentation_material.set_shader_parameter("hybrid_bloom_threshold", style_profile.hybrid_bloom_threshold)
		_presentation_material.set_shader_parameter("hybrid_bloom_strength", style_profile.hybrid_bloom_strength)


func _resolve_or_create_nodes() -> void:
	if backdrop_rect == null:
		backdrop_rect = get_node_or_null("Backdrop") as ColorRect
	if backdrop_rect == null:
		backdrop_rect = ColorRect.new()
		backdrop_rect.name = "Backdrop"
		backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop_rect.color = backdrop_color
		add_child(backdrop_rect)
		move_child(backdrop_rect, 0)

	if world_viewport == null:
		world_viewport = get_node_or_null("WorldViewport") as SubViewport
	if world_viewport == null:
		world_viewport = SubViewport.new()
		world_viewport.name = "WorldViewport"
		world_viewport.size = get_internal_resolution()
		add_child(world_viewport)

	if display_rect == null:
		display_rect = get_node_or_null("DisplayRect") as TextureRect
	if display_rect == null:
		display_rect = TextureRect.new()
		display_rect.name = "DisplayRect"
		display_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
		display_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(display_rect)

	if ui_layer == null:
		ui_layer = get_node_or_null("UILayer") as CanvasLayer
	if ui_layer == null:
		ui_layer = CanvasLayer.new()
		ui_layer.name = "UILayer"
		ui_layer.layer = 10
		add_child(ui_layer)


func _on_style_profile_changed() -> void:
	if is_inside_tree():
		apply_profile()


## T-112: the screentone pass's CanvasLayer inside the world viewport (null until first enabled).
func get_screentone_layer() -> CanvasLayer:
	return _screentone_layer


func get_screentone_material() -> ShaderMaterial:
	return _screentone_material


func is_screentone_active() -> bool:
	return _screentone_layer != null and _screentone_layer.visible


func _apply_screentone() -> void:
	if world_viewport == null:
		return
	var enabled: bool = style_profile != null and (style_profile.screentone_enabled or style_profile.ink_print_enabled)
	if _screentone_layer == null:
		if not enabled:
			return
		_screentone_material = ShaderMaterial.new()
		_screentone_material.shader = SCREENTONE_SHADER
		_screentone_layer = CanvasLayer.new()
		_screentone_layer.name = "ScreentoneLayer"
		# Above any 2D drawn into the world viewport.
		_screentone_layer.layer = 100
		var rect := ColorRect.new()
		rect.name = "ScreentoneRect"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.material = _screentone_material
		_screentone_layer.add_child(rect)
		# Deferred: a scene may assign its profile while the viewport is still adding children.
		call_deferred("_attach_screentone_layer")
	_screentone_layer.visible = enabled
	if not enabled:
		return
	var m: ShaderMaterial = _screentone_material
	m.shader = INK_PRINT_SHADER if style_profile.ink_print_enabled else SCREENTONE_SHADER
	if style_profile.ink_print_enabled:
		m.set_shader_parameter("paper_color", style_profile.screentone_paper_color)
		m.set_shader_parameter("ink_color", style_profile.screentone_ink_color)
		m.set_shader_parameter("grain_strength", style_profile.print_grain_strength)
		return
	m.set_shader_parameter("keep_color", style_profile.screentone_keep_color)
	m.set_shader_parameter("paper_color", style_profile.screentone_paper_color)
	m.set_shader_parameter("ink_color", style_profile.screentone_ink_color)
	m.set_shader_parameter("tone_steps", style_profile.screentone_tone_steps)
	m.set_shader_parameter("brightness", style_profile.screentone_brightness)
	m.set_shader_parameter("tone_strength", style_profile.screentone_tone_strength)
	m.set_shader_parameter("pattern", style_profile.screentone_pattern)
	m.set_shader_parameter("pattern_size", style_profile.screentone_pattern_size)
	m.set_shader_parameter("pattern_angle", style_profile.screentone_pattern_angle)
	m.set_shader_parameter("pattern_reach", style_profile.screentone_pattern_reach)
	m.set_shader_parameter("pattern_strength", style_profile.screentone_pattern_strength)
	m.set_shader_parameter("outline_strength", style_profile.screentone_outline_strength)
	m.set_shader_parameter("outline_threshold", style_profile.screentone_outline_threshold)
	m.set_shader_parameter("outline_width", style_profile.screentone_outline_width)
	m.set_shader_parameter("pixel_scale", float(_get_supersample_factor()))


func _attach_screentone_layer() -> void:
	if is_inside_tree() and is_instance_valid(_screentone_layer) and _screentone_layer.get_parent() == null:
		world_viewport.add_child(_screentone_layer)

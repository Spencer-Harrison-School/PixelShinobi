@tool
extends CompositorEffect
class_name CompositorEffectGhostTrail
## T-078: violet afterimages behind the dashing player. Built from the human's ghost-trail
## compositor effect (motion-vector reprojected history), with two changes:
## - Only the player feeds it. The player's model draws a stencil reference (DashVfx's overlay
##   material); a small raster pass turns that stencil into a mask, and only masked pixels are
##   stamped into the history. Enemies, jutsu and the room never ghost.
## - The history is ping-ponged between two textures, so reprojection never reads a pixel
##   another workgroup is writing.
## Runs at the world viewport's internal resolution, so the trail is pixelated like the model.
## Needs RenderingDevice (Forward+ / Mobile); without it, it does nothing.

const SHADER_PATH := "res://render/compositor/ghost_trail.glsl"
const MASK_SHADER_PATH := "res://render/compositor/ghost_trail_mask.glsl"
const CONTEXT := &"ghost_trail"
## Stencil value the player's overlay writes; must match DashVfx.STENCIL_REFERENCE.
const STENCIL_REFERENCE := 0x5A

@export_range(0.0, 100.0, 0.1) var gain: float = 1.0
@export_range(0.01, 0.99, 0.01) var length: float = 0.6
@export var glow_color: Color = Color(0.355, 0.143, 0.9, 1.0)
## 0..1: whether the player is leaving afterimages right now (DashVfx drives it).
@export_range(0.0, 1.0, 0.01) var feed: float = 0.0
## Fade the trail in hard steps (pixel-art look). 0 is smooth.
@export_range(0, 16, 1) var alpha_bands: int = 4

var rd: RenderingDevice
var shader: RID
var pipeline: RID
var mask_shader: RID
var mask_pipeline: RID
var _mask_fb_format: int = -1
var _parity: int = 0
var _reset: bool = true
var _last_usec: int = 0
var _warned: bool = false


func _make_image_uniform(binding: int, image: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform.binding = binding
	uniform.add_id(image)
	return uniform


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	rd = RenderingServer.get_rendering_device()


## Clear the history next frame (e.g. after the trail was switched back on).
func reset_history() -> void:
	_reset = true


func _ensure_compute() -> bool:
	if pipeline.is_valid():
		return true
	if rd == null:
		return false
	var source := load(SHADER_PATH) as RDShaderFile
	if source == null:
		push_error("Could not load %s as RDShaderFile." % SHADER_PATH)
		return false
	shader = rd.shader_create_from_spirv(source.get_spirv())
	if not shader.is_valid():
		push_error("Error compiling shader: %s." % SHADER_PATH)
		return false
	pipeline = rd.compute_pipeline_create(shader)
	return pipeline.is_valid()


func _ensure_mask_pipeline(framebuffer: RID) -> bool:
	var fb_format: int = rd.framebuffer_get_format(framebuffer)
	if mask_pipeline.is_valid() and fb_format == _mask_fb_format:
		return true
	if mask_pipeline.is_valid():
		rd.free_rid(mask_pipeline)
	if not mask_shader.is_valid():
		var source := load(MASK_SHADER_PATH) as RDShaderFile
		if source == null:
			push_error("Could not load %s as RDShaderFile." % MASK_SHADER_PATH)
			return false
		mask_shader = rd.shader_create_from_spirv(source.get_spirv())
		if not mask_shader.is_valid():
			return false
	var stencil := RDPipelineDepthStencilState.new()
	stencil.enable_depth_test = false
	stencil.enable_depth_write = false
	stencil.enable_stencil = true
	for face: String in ["front", "back"]:
		stencil.set("%s_op_compare" % face, RenderingDevice.COMPARE_OP_EQUAL)
		stencil.set("%s_op_compare_mask" % face, 0xFF)
		stencil.set("%s_op_write_mask" % face, 0)
		stencil.set("%s_op_reference" % face, STENCIL_REFERENCE)
		stencil.set("%s_op_fail" % face, RenderingDevice.STENCIL_OP_KEEP)
		stencil.set("%s_op_pass" % face, RenderingDevice.STENCIL_OP_KEEP)
		stencil.set("%s_op_depth_fail" % face, RenderingDevice.STENCIL_OP_KEEP)
	var blend := RDPipelineColorBlendState.new()
	blend.attachments.append(RDPipelineColorBlendStateAttachment.new())
	var raster := RDPipelineRasterizationState.new()
	raster.cull_mode = RenderingDevice.POLYGON_CULL_DISABLED
	mask_pipeline = rd.render_pipeline_create(mask_shader, fb_format, RenderingDevice.INVALID_FORMAT_ID,
		RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, raster, RDPipelineMultisampleState.new(), stencil, blend)
	_mask_fb_format = fb_format
	return mask_pipeline.is_valid()


static func _has_stencil(format: int) -> bool:
	return format in [RenderingDevice.DATA_FORMAT_D24_UNORM_S8_UINT, RenderingDevice.DATA_FORMAT_D32_SFLOAT_S8_UINT,
		RenderingDevice.DATA_FORMAT_D16_UNORM_S8_UINT]


func _render_callback(_callback_type: int, render_data: RenderData) -> void:
	if rd == null or not _ensure_compute():
		return
	var scene_buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if scene_buffers == null:
		return
	var size: Vector2i = scene_buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return

	# Frame-rate independent decay: `length` is per 60 fps frame.
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf(float(now - _last_usec) / 1000000.0, 0.0, 0.1) if _last_usec > 0 else 1.0 / 60.0
	_last_usec = now
	var decay: float = pow(length, dt * 60.0)

	var history_usage := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if not scene_buffers.has_texture(CONTEXT, &"history_a"):
		_reset = true
	for tex_name: StringName in [&"history_a", &"history_b"]:
		scene_buffers.create_texture(CONTEXT, tex_name, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, history_usage,
			RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, false, false)
	var mask_usage := RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	scene_buffers.create_texture(CONTEXT, &"mask", RenderingDevice.DATA_FORMAT_R8_UNORM, mask_usage,
		RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, false, false)

	var read_name: StringName = &"history_a" if _parity == 0 else &"history_b"
	var write_name: StringName = &"history_b" if _parity == 0 else &"history_a"
	_parity = 1 - _parity

	for view: int in scene_buffers.get_view_count():
		var color_image: RID = scene_buffers.get_color_layer(view)
		var velocity_image: RID = scene_buffers.get_velocity_layer(view)
		var depth_image: RID = scene_buffers.get_depth_layer(view)
		var history_in: RID = scene_buffers.get_texture_slice(CONTEXT, read_name, view, 0, 1, 1)
		var history_out: RID = scene_buffers.get_texture_slice(CONTEXT, write_name, view, 0, 1, 1)
		var mask_image: RID = scene_buffers.get_texture_slice(CONTEXT, &"mask", view, 0, 1, 1)
		if not (color_image.is_valid() and velocity_image.is_valid() and depth_image.is_valid()
				and history_in.is_valid() and history_out.is_valid() and mask_image.is_valid()):
			continue

		# 1. Player stencil -> mask texture.
		var mask_ok: bool = _has_stencil(rd.texture_get_format(depth_image).format)
		if mask_ok:
			var fb: RID = FramebufferCacheRD.get_cache_multipass([mask_image, depth_image], [], 1)
			mask_ok = fb.is_valid() and _ensure_mask_pipeline(fb)
			if mask_ok:
				var list: int = rd.draw_list_begin(fb, RenderingDevice.DRAW_CLEAR_COLOR_0, PackedColorArray([Color(0, 0, 0, 0)]))
				rd.draw_list_bind_render_pipeline(list, mask_pipeline)
				rd.draw_list_draw(list, false, 1, 3)
				rd.draw_list_end()
		if not mask_ok:
			if not _warned:
				push_warning("Ghost trail: the depth buffer has no stencil; the trail is off.")
				_warned = true
			return

		# 2. Reproject, stamp the player, composite.
		var uniform_set: RID = UniformSetCacheRD.get_cache(shader, 0, [
			_make_image_uniform(0, color_image),
			_make_image_uniform(1, history_in),
			_make_image_uniform(2, history_out),
			_make_image_uniform(3, velocity_image),
			_make_image_uniform(4, mask_image),
		])
		var push := PackedFloat32Array([
			float(size.x), float(size.y), gain, decay,
			glow_color.r, glow_color.g, glow_color.b, feed,
			1.0 if _reset else 0.0, float(alpha_bands), 0.0, 0.0,
		])
		var compute_list: int = rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(compute_list, pipeline)
		rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)
		rd.compute_list_set_push_constant(compute_list, push.to_byte_array(), push.size() * 4)
		rd.compute_list_dispatch(compute_list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
		rd.compute_list_end()
	_reset = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		for rid: RID in [mask_pipeline, mask_shader, pipeline, shader]:
			if rid.is_valid():
				rd.free_rid(rid)

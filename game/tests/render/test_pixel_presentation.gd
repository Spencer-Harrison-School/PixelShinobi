extends GutTest

var _host: Control
var _renderer: PixelRenderController
var _camera: PixelCameraController
var _rig: Node3D
var _profile: VisualStyleProfile


func before_each() -> void:
	_host = Control.new()
	add_child_autofree(_host)
	_host.size = Vector2(1280, 720)
	_profile = VisualStyleProfile.new()
	# The overscan and scaling expectations below are worked out at 640x360 (the default is 960x540 since T-114).
	_profile.internal_resolution = Vector2i(640, 360)
	_renderer = PixelRenderController.new()
	_renderer.style_profile = _profile
	_host.add_child(_renderer)
	_renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport: SubViewport = _renderer.get_world_viewport()
	_rig = Node3D.new()
	viewport.add_child(_rig)
	_camera = PixelCameraController.new()
	_camera.style_profile = _profile
	_camera.camera_rig = _rig
	viewport.add_child(_camera)
	_camera.make_current()
	_renderer.update_display_layout()


func test_overscan_keeps_camera_pixel_size_and_aim_aligned() -> void:
	var unit: float = _profile.ortho_size / 360.0
	assert_eq(_renderer.get_world_viewport().size, Vector2i(644, 364))
	assert_almost_eq(_camera.size, unit * 364.0, 0.0001)
	var start: Vector3 = _rig.position
	var basis: Basis = _camera.global_basis
	_rig.position = start + (basis.x + basis.y) * (0.35 * unit)
	_camera.update_camera_transform()
	_renderer.update_display_layout()

	var screen_center := Vector2(640.0, 360.0)
	var source_center: Vector2 = _renderer.screen_to_world_viewport_pos(screen_center)
	assert_almost_eq(source_center, Vector2(322.5, 181.5), Vector2(0.001, 0.001))
	assert_almost_eq(_rig.position, start + (basis.x + basis.y) * (0.35 * unit), Vector3.ONE * 0.0001)


func test_subpixel_camera_handles_toggle_and_fractional_resize() -> void:
	_profile.camera_subpixel_enabled = false
	assert_eq(_renderer.get_world_viewport().size, Vector2i(640, 360))
	assert_almost_eq(_camera.size, _profile.ortho_size, 0.0001)
	_profile.camera_subpixel_enabled = true
	assert_eq(_renderer.get_world_viewport().size, Vector2i(644, 364))
	_profile.camera_snap_enabled = false
	assert_eq(_renderer.get_world_viewport().size, Vector2i(640, 360))
	_profile.camera_snap_enabled = true

	_host.size = Vector2(560.0, 320.0)
	_renderer.update_display_layout()
	assert_eq(_renderer.get_world_viewport().size, Vector2i(640, 360))
	assert_eq(_renderer.current_display_size, Vector2(560.0, 315.0))
	assert_almost_eq(_camera.size, _profile.ortho_size, 0.0001)

	_host.size = Vector2(1920.0, 1080.0)
	_renderer.update_display_layout()
	assert_eq(_renderer.get_world_viewport().size, Vector2i(644, 364))
	assert_eq(_renderer.current_integer_scale, 3)

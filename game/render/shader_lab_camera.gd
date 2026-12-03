@tool
class_name ShaderLabCamera
extends ThirdPersonCamera
## Third-person follow for gameplay, plus the existing orthographic model-review orbit.
@export var preview_yaw: float = 0.0

func update_camera_transform() -> void:
	super.update_camera_transform()
	if is_third_person_active() or is_zero_approx(preview_yaw):
		return
	var rig: Node3D = get_logical_rig()
	if rig == null:
		return
	global_basis = Basis(Vector3.UP, preview_yaw) * global_basis
	var base: Vector3 = rig.global_position + global_basis.z * follow_offset_distance
	var pixel: float = get_pixel_size()
	if not is_snap_enabled() or pixel <= 0.0:
		global_position = base
		return
	var projected := Vector2(base.dot(global_basis.x), base.dot(global_basis.y))
	var snapped: Vector2 = (projected / pixel).round() * pixel
	var residual: Vector2 = projected - snapped
	global_position = base - global_basis.x * residual.x - global_basis.y * residual.y
	snap_residual_world = residual
	snap_residual_pixels = residual / pixel

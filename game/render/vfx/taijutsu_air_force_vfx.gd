class_name TaijutsuAirForceVfx
extends MeshInstance3D
## T-110: the air a taijutsu strike pushes from its striking limb out to the strike's reach.
## Presentation only. Its length and width come from the same authored move data and the same
## wall-capped reach the player's hit volume uses; it never owns damage or targeting.
## Clock: move seconds since contact. Front travels over air_force_travel, the spent air lingers
## for air_force_linger, and a cancelled strike fades out over cancel_fade.

const ROWS: int = 10

@export var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")

## Seconds (move time) a cancelled strike's air takes to vanish.
@export var cancel_fade: float = 0.05
## Width of the fan at the limb, as a fraction of the move's pressure_width.
@export_range(0.1, 1.0, 0.05) var near_width_fraction: float = 0.45
## Height band (meters above the strike origin) the air plane is clamped to.
@export var height_band: Vector2 = Vector2(0.45, 1.35)
## How many alpha steps the fade-out uses (stepped, never a smooth ramp).
@export_range(1, 8) var fade_steps: int = 4

var move: TaijutsuMove
## World-space start (at the limb) and end (on the strike axis, at the reach) of the lane.
var limb_origin: Vector3 = Vector3.ZERO
var reach_endpoint: Vector3 = Vector3.ZERO
var lane_width: float = 0.0
var _time: float = -1.0
## Distance (meters, along the strike) from the strike origin to the lane's start, and the reach.
var _limb_along: float = 0.0
var _reach: float = 0.0
var _cancel_left: float = -1.0
var _material: ShaderMaterial
var _mesh: ArrayMesh = ArrayMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	_material = ShaderMaterial.new()
	_material.shader = preload("res://render/shaders/taijutsu_air_force.gdshader")
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.06
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	texture.width = 64
	texture.height = 64
	_material.set_shader_parameter("noise_texture", texture)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visible = false


## Launch the air for `p_move` from `limb` along `aim` to `reach` meters ahead of
## `strike_origin` (the feet where the strike started).
func trigger(p_move: TaijutsuMove, limb: Vector3, strike_origin: Vector3, aim: Vector3, reach: float,
		tint: Color = Color(0.95, 0.96, 0.93), tint_amount: float = 0.0) -> void:
	if p_move == null or not p_move.has_pressure() or reach <= 0.0:
		stop()
		return
	var dir: Vector3 = Vector3(aim.x, 0.0, aim.z)
	dir = dir.normalized() if not dir.is_zero_approx() else Vector3.FORWARD
	var right: Vector3 = dir.cross(Vector3.UP).normalized()
	var height: float = strike_origin.y + clampf(limb.y - strike_origin.y, height_band.x, height_band.y)
	var start: Vector3 = Vector3(limb.x, height, limb.z)
	var end: Vector3 = strike_origin + dir * reach
	end.y = height
	# The lane starts at the limb, but never past its own end.
	var length: float = (end - start).dot(dir)
	if length < 0.25:
		start = end - dir * 0.25
		length = 0.25
	move = p_move
	_limb_along = (start - strike_origin).dot(dir)
	_reach = reach
	limb_origin = start
	reach_endpoint = end
	lane_width = p_move.pressure_width
	var near_width: float = lane_width * near_width_fraction
	_build_fan(start, end, right, near_width, lane_width)
	feedback_profile.apply_ink_style(_material)
	_material.set_shader_parameter("length_m", length)
	_material.set_shader_parameter("width_m", lane_width)
	_material.set_shader_parameter("near_width_m", near_width)
	_material.set_shader_parameter("burst", float(p_move.air_force_shape))
	_material.set_shader_parameter("sweep", p_move.air_force_sweep)
	_material.set_shader_parameter("tint_color", tint)
	_material.set_shader_parameter("tint_amount", clampf(tint_amount, 0.0, 1.0))
	_time = 0.0
	_cancel_left = -1.0
	visible = true
	_apply()


## Advance by `delta` move seconds (the strike's own clock, so attack speed scales it too).
func advance(delta: float) -> void:
	if not is_playing():
		return
	if _cancel_left >= 0.0:
		_cancel_left -= delta
		if _cancel_left <= 0.0:
			stop()
			return
	else:
		_time += maxf(delta, 0.0)
	_apply()


## The strike was cancelled (dash, hit, weave): fade out quickly instead of lingering.
func cancel() -> void:
	if is_playing() and _cancel_left < 0.0:
		_cancel_left = maxf(cancel_fade, 0.0001)


func stop() -> void:
	_time = -1.0
	_cancel_left = -1.0
	visible = false
	move = null


func is_playing() -> bool:
	return _time >= 0.0 and move != null


## Follow the strike clock exactly (move seconds since contact) while the strike is current.
func set_time(t: float) -> void:
	if is_playing() and _cancel_left < 0.0:
		_time = maxf(t, 0.0)
		_apply()


## 0..1 along the drawn lane (limb .. reach): where the gameplay air front is. It reads the move's
## own pressure_extent, so the white front crosses an enemy on the frame the hit lands.
func front_progress() -> float:
	if not is_playing():
		return 0.0
	var extent: float = minf(move.pressure_extent(_time), _reach)
	return clampf((extent - _limb_along) / maxf(_reach - _limb_along, 0.001), 0.0, 1.0)


## 1 while the front travels, then stepped down to 0 over the linger (and on cancel).
func fade_level() -> float:
	if not is_playing():
		return 0.0
	var level: float = 1.0
	var linger_t: float = _time - move.air_force_travel
	if linger_t > 0.0:
		level = 1.0 - linger_t / maxf(move.air_force_linger, 0.001)
	if _cancel_left >= 0.0:
		level = minf(level, _cancel_left / maxf(cancel_fade, 0.0001))
	var steps: float = float(maxi(fade_steps, 1))
	return clampf(ceilf(level * steps) / steps, 0.0, 1.0)


func _apply() -> void:
	if _time - move.air_force_travel >= move.air_force_linger:
		stop()
		return
	var progress: float = front_progress()
	_material.set_shader_parameter("front", progress)
	_material.set_shader_parameter("fade", fade_level())
	_material.set_shader_parameter("cap", smoothstep(0.7, 1.0, progress))


func _build_fan(start: Vector3, end: Vector3, right: Vector3, near_width: float, far_width: float) -> void:
	# A hollow cone around the committed strike axis. The shader reveals only the moving
	# explosion shell, so no static filled triangle or reach marker remains behind it.
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var segments: int = 24
	for row: int in ROWS + 1:
		var v: float = float(row) / float(ROWS)
		var center: Vector3 = start.lerp(end, v)
		var radius: float = 0.5 * lerpf(near_width, far_width, sqrt(v))
		for side: int in segments + 1:
			var u: float = float(side) / float(segments)
			var angle: float = u * TAU
			vertices.append(center + right * cos(angle) * radius + Vector3.UP * sin(angle) * radius * 0.65)
			normals.append((right * cos(angle) + Vector3.UP * sin(angle) / 0.65).normalized())
			uvs.append(Vector2(u, v))
			if row > 0 and side > 0:
				var a: int = (row - 1) * (segments + 1) + side - 1
				var b: int = a + segments + 1
				indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

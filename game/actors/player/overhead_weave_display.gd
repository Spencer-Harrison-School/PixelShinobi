class_name OverheadWeaveDisplay
extends Node3D
## Floating 3D weave halo and animated sign-glyph trail rendered directly above the
## Shinobi Mage's head while weaving. Driven by signals (weave_started, sign_added,
## cast_succeeded, fizzled, cancelled).

const SIGN_GLYPHS: PackedStringArray = ["↑", "→", "↓", "←"]

@export var height_offset: float = 2.42
@export var glyph_spacing: float = 0.58
@export var halo_spin_speed: float = 2.6
@export var glyph_pixel_size: float = 0.0115
@export var glyph_font_size: int = 56
@export var fizzle_duration: float = 0.34
@export var cast_flash_duration: float = 0.28

var _effect_color: Color = Color(1.0, 0.48, 0.24, 1.0)
var _active: bool = false
var _is_twin: bool = false
var _pulse_time: float = 0.0
var _flash_mode: int = 0 # 0 = none, 1 = cast, 2 = fizzle
var _flash_timer: float = 0.0

var _halo_root: Node3D
var _outer_ring: MeshInstance3D
var _inner_ring: MeshInstance3D
var _outer_mat: StylizedMaterial
var _inner_mat: StylizedMaterial
var _glyphs_root: Node3D
var _glyph_nodes: Array[Label3D] = []
var _glyph_pop_timers: Array[float] = []


func _ready() -> void:
	position = Vector3(0.0, height_offset, 0.0)
	_build_visuals()
	set_effect_color(_effect_color)
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return

	_pulse_time += delta
	if _halo_root != null:
		_halo_root.rotation.y += halo_spin_speed * (1.8 if _is_twin else 1.0) * delta
		var pulse: float = 1.0 + sin(_pulse_time * 8.0) * 0.07
		_halo_root.scale = Vector3.ONE * pulse
		if _inner_ring != null and _inner_ring.visible:
			_inner_ring.rotation.y -= halo_spin_speed * 2.2 * delta

	for i: int in range(_glyph_nodes.size()):
		if i < _glyph_pop_timers.size() and _glyph_pop_timers[i] < 1.0:
			_glyph_pop_timers[i] = minf(1.0, _glyph_pop_timers[i] + delta * 7.5)
			var t: float = _glyph_pop_timers[i]
			# Snappy pop-in overshoot curve (0.2 -> 1.28 -> 1.0).
			var s: float = lerpf(0.2, 1.28, minf(t * 1.4, 1.0)) if t < 0.65 else lerpf(1.28, 1.0, (t - 0.65) / 0.35)
			_glyph_nodes[i].scale = Vector3.ONE * s

	if _flash_mode == 1:
		_flash_timer -= delta
		var frac: float = clampf(_flash_timer / maxf(cast_flash_duration, 0.01), 0.0, 1.0)
		var grow: float = lerpf(1.65, 1.0, frac)
		scale = Vector3.ONE * grow
		_set_alpha(frac)
		if _flash_timer <= 0.0:
			_reset_hidden()
	elif _flash_mode == 2:
		_flash_timer -= delta
		var frac: float = clampf(_flash_timer / maxf(fizzle_duration, 0.01), 0.0, 1.0)
		position = Vector3(sin(_pulse_time * 58.0) * 0.16 * frac, height_offset, 0.0)
		_set_alpha(frac)
		if _flash_timer <= 0.0:
			_reset_hidden()


func set_effect_color(color: Color) -> void:
	_effect_color = color
	if _outer_mat != null:
		_outer_mat.base_color = color
		_outer_mat.emission_color = color
	if _inner_mat != null:
		_inner_mat.base_color = color.lightened(0.25)
		_inner_mat.emission_color = color.lightened(0.25)
	for lbl: Label3D in _glyph_nodes:
		lbl.modulate = _effect_color.lightened(0.18)


func begin_weave(mode: int) -> void:
	_clear_glyphs()
	_active = true
	_is_twin = (mode == WeaveResult.Mode.TWIN)
	_flash_mode = 0
	_flash_timer = 0.0
	_pulse_time = 0.0
	position = Vector3(0.0, height_offset, 0.0)
	scale = Vector3.ONE
	visible = true
	if _inner_ring != null:
		_inner_ring.visible = _is_twin
	_set_alpha(1.0)
	if _outer_mat != null:
		_outer_mat.emission_intensity = 2.2
	if _inner_mat != null:
		_inner_mat.emission_intensity = 2.6


func add_sign(hand: int, sign_dir: int) -> void:
	if not _active:
		begin_weave(WeaveResult.Mode.SINGLE)
	var lbl := Label3D.new()
	lbl.text = SIGN_GLYPHS[sign_dir] if sign_dir >= 0 and sign_dir < SIGN_GLYPHS.size() else "?"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.shaded = false
	lbl.pixel_size = glyph_pixel_size
	lbl.font_size = glyph_font_size
	lbl.outline_size = 12
	lbl.outline_modulate = Color(0.06, 0.08, 0.14, 0.95)
	var tint: Color = _effect_color.lightened(0.2) if hand == WeaveInput.Hand.RIGHT else Color(0.98, 0.88, 0.52, 1.0)
	lbl.modulate = tint
	lbl.scale = Vector3.ONE * 0.2
	_glyphs_root.add_child(lbl)
	_glyph_nodes.append(lbl)
	_glyph_pop_timers.append(0.0)
	_layout_glyphs()
	# Brief halo flare on each flick.
	if _halo_root != null:
		_halo_root.scale = Vector3.ONE * 1.25


func flash_cast() -> void:
	if not visible:
		return
	_active = false
	_flash_mode = 1
	_flash_timer = cast_flash_duration
	if _outer_mat != null:
		_outer_mat.emission_intensity = 4.2
	for lbl: Label3D in _glyph_nodes:
		lbl.modulate = Color.WHITE


func flash_fizzle() -> void:
	if not visible:
		return
	_active = false
	_flash_mode = 2
	_flash_timer = fizzle_duration
	var smoke := Color(0.62, 0.60, 0.66, 1.0)
	if _outer_mat != null:
		_outer_mat.base_color = smoke
		_outer_mat.emission_color = smoke
		_outer_mat.emission_intensity = 0.8
	for lbl: Label3D in _glyph_nodes:
		lbl.modulate = Color(0.85, 0.42, 0.40, 1.0)


func cancel_weave() -> void:
	_reset_hidden()


func glyph_count() -> int:
	return _glyph_nodes.size()


func _build_visuals() -> void:
	_halo_root = Node3D.new()
	_halo_root.name = "HaloRoot"
	_halo_root.position = Vector3(0.0, -0.22, 0.0)
	add_child(_halo_root)

	var outer_mesh := TorusMesh.new()
	outer_mesh.inner_radius = 0.42
	outer_mesh.outer_radius = 0.48
	outer_mesh.rings = 20
	outer_mesh.ring_segments = 8
	_outer_mat = StylizedMaterial.new()
	_outer_mat.edge_strength = 0.0
	_outer_mat.rim_strength = 0.0
	_outer_mat.quantize_shadow_penumbra = false
	_outer_mat.emission_intensity = 2.2
	_outer_ring = MeshInstance3D.new()
	_outer_ring.name = "OuterRing"
	_outer_ring.mesh = outer_mesh
	_outer_ring.material_override = _outer_mat
	_outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outer_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_halo_root.add_child(_outer_ring)

	var inner_mesh := TorusMesh.new()
	inner_mesh.inner_radius = 0.27
	inner_mesh.outer_radius = 0.32
	inner_mesh.rings = 16
	inner_mesh.ring_segments = 8
	_inner_mat = StylizedMaterial.new()
	_inner_mat.edge_strength = 0.0
	_inner_mat.rim_strength = 0.0
	_inner_mat.quantize_shadow_penumbra = false
	_inner_mat.emission_intensity = 2.6
	_inner_ring = MeshInstance3D.new()
	_inner_ring.name = "InnerRing"
	_inner_ring.mesh = inner_mesh
	_inner_ring.material_override = _inner_mat
	_inner_ring.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	_inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inner_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_inner_ring.visible = false
	_halo_root.add_child(_inner_ring)

	_glyphs_root = Node3D.new()
	_glyphs_root.name = "GlyphsRoot"
	_glyphs_root.position = Vector3(0.0, 0.46, 0.0)
	add_child(_glyphs_root)


func _layout_glyphs() -> void:
	var count: int = _glyph_nodes.size()
	if count == 0:
		return
	var total_w: float = float(count - 1) * glyph_spacing
	for i: int in range(count):
		var x: float = -total_w * 0.5 + float(i) * glyph_spacing
		_glyph_nodes[i].position = Vector3(x, 0.0, 0.0)


func _set_alpha(alpha: float) -> void:
	for lbl: Label3D in _glyph_nodes:
		var c: Color = lbl.modulate
		c.a = alpha
		lbl.modulate = c
		var oc: Color = lbl.outline_modulate
		oc.a = alpha * 0.95
		lbl.outline_modulate = oc


func _clear_glyphs() -> void:
	for lbl: Label3D in _glyph_nodes:
		if is_instance_valid(lbl):
			lbl.queue_free()
	_glyph_nodes.clear()
	_glyph_pop_timers.clear()


func _reset_hidden() -> void:
	_active = false
	_is_twin = false
	_flash_mode = 0
	_flash_timer = 0.0
	position = Vector3(0.0, height_offset, 0.0)
	scale = Vector3.ONE
	_clear_glyphs()
	set_effect_color(_effect_color)
	visible = false

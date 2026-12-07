@tool
class_name ShinobiNatureRenderer
extends Node
## Applies stylized per-slot materials to a shinobi_mage.glb instance and recolors every
## material slot at runtime from a Nature resource (including glowing Eyes and subtle Trim glow).
## Exposes the active nature's effect_color for jutsu VFX.

const RAMP_CLOTH_PATH := "res://render/ramps/ramp_cloth_soft.tres"
const RAMP_DEFAULT_PATH := "res://render/ramps/ramp_default_warm_cool.tres"
const RAMP_METAL_PATH := "res://render/ramps/ramp_warm_metal.tres"

signal nature_applied(new_nature: Nature, effect_color: Color)

@export var model_root: Node3D
@export var style_profile: VisualStyleProfile:
	set(value):
		if style_profile == value:
			return
		if style_profile != null and style_profile.changed.is_connected(_on_profile_changed):
			style_profile.changed.disconnect(_on_profile_changed)
		style_profile = value
		if style_profile != null and not style_profile.changed.is_connected(_on_profile_changed):
			style_profile.changed.connect(_on_profile_changed)
		_sync_profile_to_slots()
		if is_inside_tree():
			_apply_current_nature()

@export var nature: Nature:
	set(value):
		if nature == value:
			return
		nature = value
		if is_inside_tree():
			_apply_current_nature()

@export_group("Glow Tuning")
@export_range(0.0, 8.0, 0.1) var eye_glow_intensity: float = 2.8:
	set(value):
		eye_glow_intensity = maxf(0.0, value)
		if is_inside_tree() and nature != null:
			apply_nature(nature)

@export_range(0.0, 3.0, 0.05) var trim_glow_intensity: float = 0.65:
	set(value):
		trim_glow_intensity = maxf(0.0, value)
		if is_inside_tree() and nature != null:
			apply_nature(nature)

## T-053: the Ronin's shared markings slot (coat hem scrollwork, armour engraving, hood marks)
## glows in the nature's markings colour at this strength.
@export_range(0.0, 8.0, 0.1) var markings_glow_intensity: float = 1.4:
	set(value):
		markings_glow_intensity = maxf(0.0, value)
		if is_inside_tree() and nature != null:
			apply_nature(nature)

@export_range(0.0, 1.0, 0.05) var eye_effect_tint_mix: float = 0.35:
	set(value):
		eye_effect_tint_mix = clampf(value, 0.0, 1.0)
		if is_inside_tree() and nature != null:
			apply_nature(nature)

@export_range(0.0, 1.0, 0.05) var trim_effect_tint_mix: float = 0.72:
	set(value):
		trim_effect_tint_mix = clampf(value, 0.0, 1.0)
		if is_inside_tree() and nature != null:
			apply_nature(nature)

var _slot_materials: Dictionary[String, StylizedMaterial] = {}
var _original_slot_colors: Dictionary[String, Color] = {}
var _textured_slots: Dictionary[String, bool] = {}
var _slot_bindings: Array[Dictionary] = []
var _original_materials: Array[Dictionary] = []
var _bound_root: Node3D = null
var _stylized_active: bool = true


func _ready() -> void:
	if style_profile != null and not style_profile.changed.is_connected(_on_profile_changed):
		style_profile.changed.connect(_on_profile_changed)
	if model_root != null:
		bind_model(model_root)
		if nature != null:
			apply_nature(nature)


func _exit_tree() -> void:
	if style_profile != null and style_profile.changed.is_connected(_on_profile_changed):
		style_profile.changed.disconnect(_on_profile_changed)


func bind_model(root: Node3D) -> void:
	var was_stylized: bool = _stylized_active
	# Restore original materials before re-binding so stylized overrides aren't captured as originals.
	if _bound_root != null and not _original_materials.is_empty():
		set_stylized_enabled(false)
	model_root = root
	_bound_root = root
	_slot_materials.clear()
	_original_slot_colors.clear()
	_textured_slots.clear()
	_slot_bindings.clear()
	_original_materials.clear()
	if root == null:
		return
	_discover_slots_recursive(root)
	_sync_profile_to_slots()
	set_stylized_enabled(was_stylized)


func apply_nature(target_nature: Nature) -> void:
	if nature != target_nature:
		nature = target_nature
		# Setter already calls _apply_current_nature() when inside tree.
		if is_inside_tree():
			return
	_apply_current_nature()


func _apply_current_nature() -> void:
	if model_root == null:
		return
	if _bound_root != model_root or _slot_bindings.is_empty():
		bind_model(model_root)
	if nature == null:
		return

	var eff_color: Color = nature.effect_color
	for slot_name: String in _slot_materials.keys():
		var mat: StylizedMaterial = _slot_materials[slot_name]
		var slot_col_variant: Variant = _resolve_nature_color(slot_name, nature)
		if slot_col_variant is Color:
			var target_col: Color = slot_col_variant as Color
			if style_profile != null and style_profile.costume_colors.has(slot_name):
				# The profile mutes the costume toward its pigments, but the nature's own palette
				# shows through, so each nature still looks different in every rendering style.
				var pigment: Color = style_profile.costume_colors[slot_name]
				target_col = pigment.lerp(target_col, style_profile.costume_nature_strength)
			if _textured_slots.get(slot_name, false):
				# Textured slots (e.g. wave brocade on pattern/armour) multiply base_color * texture;
				# keep base_color bright enough that the woven motif stays legible while taking nature hue.
				var bright: Color = Color(
					clampf(target_col.r * 1.65 + 0.25, 0.0, 1.0),
					clampf(target_col.g * 1.65 + 0.25, 0.0, 1.0),
					clampf(target_col.b * 1.65 + 0.25, 0.0, 1.0),
					1.0
				)
				mat.base_color = Color.WHITE.lerp(bright, 0.6)
			else:
				mat.base_color = target_col
		elif _textured_slots.get(slot_name, false):
			mat.base_color = Color.WHITE
		elif _original_slot_colors.has(slot_name):
			mat.base_color = _original_slot_colors[slot_name]

		if slot_name == "Eyes":
			var eye_base: Color = mat.base_color
			mat.emission_color = eye_base.lerp(eff_color, eye_effect_tint_mix)
			mat.emission_intensity = eye_glow_intensity
		elif slot_name == "markings":
			mat.emission_color = mat.base_color
			mat.emission_intensity = markings_glow_intensity
		elif slot_name == "Trim" or slot_name == "gold":
			var trim_base: Color = mat.base_color
			mat.emission_color = trim_base.lerp(eff_color, trim_effect_tint_mix)
			mat.emission_intensity = trim_glow_intensity * (0.45 if slot_name == "gold" else 1.0)
		else:
			mat.emission_color = Color(0.0, 0.0, 0.0, 1.0)
			mat.emission_intensity = 0.0

		if style_profile != null:
			mat.emission_intensity *= style_profile.costume_glow_scale

	if _stylized_active:
		set_stylized_enabled(true)

	nature_applied.emit(nature, eff_color)


func set_stylized_enabled(enabled: bool) -> void:
	_stylized_active = enabled
	if enabled:
		for binding: Dictionary in _slot_bindings:
			if not is_instance_valid(binding["mesh_instance"]):
				continue
			var mi: MeshInstance3D = binding["mesh_instance"] as MeshInstance3D
			var surf_idx: int = int(binding["surface"])
			var slot_name: String = String(binding["slot"])
			if is_instance_valid(mi) and _slot_materials.has(slot_name):
				mi.set_surface_override_material(surf_idx, _slot_materials[slot_name])
	else:
		for orig: Dictionary in _original_materials:
			if not is_instance_valid(orig["mesh_instance"]):
				continue
			var mi: MeshInstance3D = orig["mesh_instance"] as MeshInstance3D
			var surf_idx: int = int(orig["surface"])
			var mat: Material = orig["material"] as Material
			if is_instance_valid(mi):
				mi.set_surface_override_material(surf_idx, mat)


func get_effect_color() -> Color:
	if nature != null:
		return nature.effect_color
	return Color.WHITE


func get_slot_material(slot_name: String) -> StylizedMaterial:
	return _slot_materials.get(slot_name, null)


func get_bound_slot_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for key: String in _slot_materials.keys():
		names.append(key)
	names.sort()
	return names


func _discover_slots_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for i: int in range(mesh.get_surface_count()):
				var orig_override: Material = mi.get_surface_override_material(i)
				var base_mat: Material = orig_override if orig_override != null else mesh.surface_get_material(i)
				var slot_name: String = _resolve_slot_name(base_mat, mesh, i)
				_original_materials.append({
					"mesh_instance": mi,
					"surface": i,
					"material": orig_override,
				})
				if not _slot_materials.has(slot_name):
					_slot_materials[slot_name] = _build_slot_material(slot_name, base_mat)
				_slot_bindings.append({
					"mesh_instance": mi,
					"surface": i,
					"slot": slot_name,
				})
	for child: Node in node.get_children():
		_discover_slots_recursive(child)


func _resolve_slot_name(mat: Material, mesh: Mesh, surface_index: int) -> String:
	if mat != null and not mat.resource_name.is_empty():
		return mat.resource_name
	var surf_name: String = mesh.surface_get_name(surface_index)
	if not surf_name.is_empty():
		return surf_name
	return "Slot_%d" % surface_index


func _resolve_nature_color(slot_name: String, target_nature: Nature) -> Variant:
	var direct: Variant = target_nature.slot_color(slot_name)
	if direct is Color:
		return direct
	# Map Ronin Shinobi material slots onto the Nature resource's palette keys while keeping
	# skin and hair natural across every chakra nature.
	match slot_name:
		"outer_robe", "pattern":
			return target_nature.slot_color("Cloak")
		"mid_robe":
			return target_nature.slot_color("Hood")
		"scarf":
			return target_nature.slot_color("Scarf")
		"rope":
			var cloak_v: Variant = target_nature.slot_color("Cloak")
			var base_col: Color = cloak_v as Color if cloak_v is Color else target_nature.effect_color
			var accent: Color = target_nature.effect_color.lerp(base_col, 0.42)
			return Color(accent.r * 0.72, accent.g * 0.72, accent.b * 0.72, 1.0)
		"gold":
			return target_nature.slot_color("Trim")
		"linen":
			return target_nature.slot_color("Wraps")
		"leather":
			return target_nature.slot_color("Leather")
		"armour":
			return target_nature.slot_color("Hood")
		"mask":
			return target_nature.slot_color("Ink")
		"inner":
			return target_nature.slot_color("Trousers")
		"collar":
			var wraps_v: Variant = target_nature.slot_color("Wraps")
			var hood_v: Variant = target_nature.slot_color("Hood")
			if wraps_v is Color and hood_v is Color:
				return (wraps_v as Color).lerp(hood_v as Color, 0.35)
			return wraps_v
		"markings":
			# Natures without their own markings colour glow in their jutsu colour.
			return target_nature.effect_color
		"skin", "hair":
			return null
	return null


func _build_slot_material(slot_name: String, source_mat: Material) -> StylizedMaterial:
	var sm := StylizedMaterial.new()
	# shinobi_mage.glb has thin double-sided scarf ribbons and filigree trim; opt into cull_disabled per model.
	sm.double_sided = true
	if source_mat is BaseMaterial3D:
		var base: BaseMaterial3D = source_mat as BaseMaterial3D
		sm.base_color = base.albedo_color
		_original_slot_colors[slot_name] = base.albedo_color
		if base.albedo_texture != null:
			sm.albedo_texture = base.albedo_texture
			_textured_slots[slot_name] = true
		sm.roughness = clampf(base.roughness, 0.15, 0.95)
		sm.metallic = base.metallic
	else:
		_original_slot_colors[slot_name] = sm.base_color

	var cloth_ramp: Texture2D = load(RAMP_CLOTH_PATH) as Texture2D
	var default_ramp: Texture2D = load(RAMP_DEFAULT_PATH) as Texture2D
	var metal_ramp: Texture2D = load(RAMP_METAL_PATH) as Texture2D

	match slot_name:
		"markings":
			# Thin glowing lines: keep them flat, bright and sharp at pixel scale, like the eyes.
			sm.ramp_texture = default_ramp
			sm.shadow_floor_strength = 0.6
			sm.shadow_tint_strength = 0.1
			sm.highlight_tint_strength = 0.15
			sm.quantize_shadow_penumbra = false
			sm.roughness = 0.35
			sm.metallic = 0.0
			sm.specular_intensity = 0.0
			sm.edge_strength = 0.0
			sm.rim_strength = 0.0
	match slot_name:
		"Eyes":
			sm.ramp_texture = default_ramp
			sm.shadow_tint = Color(0.82, 0.9, 1.0, 1.0)
			sm.shadow_tint_strength = 0.12
			sm.highlight_tint_strength = 0.2
			sm.shadow_floor_strength = 0.55
			sm.quantize_shadow_penumbra = false
			sm.roughness = 0.25
			sm.metallic = 0.0
			sm.specular_intensity = 0.0
			# Opt out of EdgePass so small glowing eyes remain sharp at 320x180 & 640x360.
			sm.edge_strength = 0.0
			sm.rim_strength = 0.0
		"Trim", "gold":
			sm.ramp_texture = metal_ramp
			sm.band_thresholds = Vector4(0.16, 0.38, 0.62, 0.85)
			sm.shadow_tint = Color(0.58, 0.66, 0.90, 1.0)
			sm.shadow_tint_strength = 0.45
			sm.highlight_tint = Color(1.12, 1.04, 0.88, 1.0)
			sm.highlight_tint_strength = 0.52
			sm.shadow_floor_strength = 0.36
			sm.roughness = 0.42
			sm.metallic = 0.32
			sm.specular_band_count = 2
			sm.specular_intensity = 0.32
			sm.edge_strength = 1.0
			sm.rim_strength = 0.35
			sm.rim_power = 3.4
			sm.rim_threshold = 0.40
		"armour":
			sm.ramp_texture = metal_ramp
			sm.band_thresholds = Vector4(0.16, 0.38, 0.62, 0.86)
			sm.shadow_tint = Color(0.54, 0.64, 0.92, 1.0)
			sm.shadow_tint_strength = 0.52
			sm.highlight_tint = Color(1.08, 1.02, 0.92, 1.0)
			sm.highlight_tint_strength = 0.48
			sm.shadow_floor_strength = 0.32
			sm.roughness = 0.44
			sm.metallic = 0.36
			sm.specular_band_count = 2
			sm.specular_intensity = 0.28
			sm.edge_strength = 1.0
			sm.rim_strength = 0.34
			sm.rim_power = 3.4
			sm.rim_threshold = 0.40
		"Leather", "leather":
			sm.ramp_texture = default_ramp
			sm.band_thresholds = Vector4(0.16, 0.38, 0.62, 0.86)
			sm.shadow_tint = Color(0.56, 0.64, 0.90, 1.0)
			sm.shadow_tint_strength = 0.55
			sm.highlight_tint_strength = 0.44
			sm.shadow_floor_strength = 0.32
			sm.roughness = 0.58
			sm.metallic = 0.08
			sm.specular_band_count = 1
			sm.specular_intensity = 0.14
			sm.edge_strength = 1.0
			sm.rim_strength = 0.24
		"Ink", "mask":
			sm.ramp_texture = default_ramp
			sm.shadow_tint = Color(0.48, 0.54, 0.78, 1.0)
			sm.shadow_tint_strength = 0.65
			sm.highlight_tint_strength = 0.2
			sm.shadow_floor_strength = 0.22
			sm.roughness = 0.92
			sm.metallic = 0.0
			sm.specular_intensity = 0.0
			sm.edge_strength = 0.6
			sm.rim_strength = 0.10 if slot_name == "mask" else 0.0
		"skin", "hair":
			sm.ramp_texture = cloth_ramp
			sm.band_thresholds = Vector4(0.15, 0.36, 0.60, 0.85)
			sm.shadow_tint = Color(0.66, 0.64, 0.82, 1.0)
			sm.shadow_tint_strength = 0.40
			sm.highlight_tint = Color(1.06, 0.99, 0.92, 1.0)
			sm.highlight_tint_strength = 0.35
			sm.shadow_floor_strength = 0.42
			sm.roughness = 0.82
			sm.metallic = 0.0
			sm.specular_intensity = 0.0
			sm.edge_strength = 0.55
			sm.rim_strength = 0.14
		_:
			# Cloth slots: outer_robe, mid_robe, scarf, pattern, rope, linen, inner, collar,
			# plus legacy Cloak, Hood, Scarf, ScarfShadeA/B/C, Trousers, Wraps.
			sm.ramp_texture = cloth_ramp
			sm.band_thresholds = Vector4(0.14, 0.34, 0.58, 0.84)
			sm.shadow_tint = Color(0.56, 0.66, 0.92, 1.0)
			sm.shadow_tint_strength = 0.58
			sm.highlight_tint = Color(1.08, 0.99, 0.88, 1.0)
			sm.highlight_tint_strength = 0.45
			sm.shadow_floor_strength = 0.36
			sm.roughness = 0.86
			sm.metallic = 0.0
			sm.specular_intensity = 0.0
			sm.edge_strength = 1.0
			sm.rim_strength = 0.38 if slot_name in [
				"outer_robe", "scarf", "pattern", "rope",
				"Cloak", "Hood", "Scarf", "ScarfShadeA", "ScarfShadeB", "ScarfShadeC",
			] else 0.24
			sm.rim_power = 3.4
			sm.rim_threshold = 0.40

	if style_profile != null:
		sm.apply_profile(style_profile)
	return sm


func _sync_profile_to_slots() -> void:
	if style_profile == null:
		return
	for mat: StylizedMaterial in _slot_materials.values():
		mat.apply_profile(style_profile)


func _on_profile_changed() -> void:
	if is_inside_tree():
		_sync_profile_to_slots()
		_apply_current_nature()

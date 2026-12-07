@tool
class_name VisualStyleProfile
extends Resource
## Central runtime-configurable profile for the 3D pixel-art rendering pipeline.
## Every major lighting, geometry, reflection, fog, and post-processing feature can be
## toggled independently at runtime without recompiling shaders.

const MIN_RESOLUTION := Vector2i(64, 36)

enum IndirectLightMode {
	AMBIENT_ONLY = 0,
	VOXEL_GI = 1,
	SDFGI = 2,
}

@export_group("Viewport & Scaling")
## Render at the actual display size with MSAA, independent of pixel presentation experiments.
@export var native_resolution_enabled: bool = false:
	set(value):
		if native_resolution_enabled == value:
			return
		native_resolution_enabled = value
		emit_changed()

## Width of each cel-band transition in N dot L space. Zero retains hard steps.
@export_range(0.0, 0.15, 0.005) var light_band_softness: float = 0.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 0.15)
		if is_equal_approx(light_band_softness, clamped):
			return
		light_band_softness = clamped
		emit_changed()

## Optional costume pigment overrides. Empty preserves each nature's authored palette.
@export var costume_colors: Dictionary[String, Color] = {}:
	set(value):
		costume_colors = value
		emit_changed()

## How much of a nature's own palette shows through the costume pigments above, on slots the
## nature colours. 0 keeps the pigments whatever the nature (every nature looks the same); 1 is
## the nature's palette as authored. Slots a nature leaves alone (all of them, for the plain look)
## keep the model's own colours either way.
@export_range(0.0, 1.0, 0.01) var costume_nature_strength: float = 1.0:
	set(value):
		costume_nature_strength = clampf(value, 0.0, 1.0)
		emit_changed()

@export_range(0.0, 1.0, 0.01) var costume_glow_scale: float = 1.0:
	set(value):
		costume_glow_scale = clampf(value, 0.0, 1.0)
		emit_changed()

@export_range(0.0, 1.0, 0.01) var surface_texture_strength: float = 1.0:
	set(value):
		surface_texture_strength = clampf(value, 0.0, 1.0)
		emit_changed()

@export var third_person_enabled: bool = false:
	set(value):
		if third_person_enabled == value:
			return
		third_person_enabled = value
		emit_changed()

@export var ink_print_enabled: bool = false:
	set(value):
		if ink_print_enabled == value:
			return
		ink_print_enabled = value
		emit_changed()

@export_range(0.0, 0.08, 0.001) var print_grain_strength: float = 0.018:
	set(value):
		print_grain_strength = clampf(value, 0.0, 0.08)
		emit_changed()

@export var internal_resolution: Vector2i = Vector2i(960, 540):
	set(value):
		var clamped := Vector2i(
			maxi(MIN_RESOLUTION.x, value.x),
			maxi(MIN_RESOLUTION.y, value.y)
		)
		if internal_resolution == clamped:
			return
		internal_resolution = clamped
		emit_changed()

@export var integer_scaling: bool = true:
	set(value):
		if integer_scaling == value:
			return
		integer_scaling = value
		emit_changed()

@export_group("Pixel-Art Experiments (T-087)")
## Area-sampled sharp-bilinear upscale: fills non-integer display sizes cleanly with crisp texel edges.
@export var sharp_bilinear_enabled: bool = false:
	set(value):
		if sharp_bilinear_enabled == value:
			return
		sharp_bilinear_enabled = value
		emit_changed()

## Render the 3D SubViewport at 2x logical resolution and downsample with an edge-preserving medoid filter.
@export var supersample_2x_enabled: bool = false:
	set(value):
		if supersample_2x_enabled == value:
			return
		supersample_2x_enabled = value
		emit_changed()

## Snap object-space lighting normals and procedural wetness to a discrete texel grid to stop shading crawl.
@export var texel_snapping_enabled: bool = false:
	set(value):
		if texel_snapping_enabled == value:
			return
		texel_snapping_enabled = value
		emit_changed()

@export_range(4.0, 64.0, 1.0, "suffix:tex/m") var texel_snap_density: float = 16.0:
	set(value):
		var clamped := clampf(value, 4.0, 64.0)
		if is_equal_approx(texel_snap_density, clamped):
			return
		texel_snap_density = clamped
		emit_changed()

## Keep the 3D pixel grid sharp and render selective HDR bloom at full native display resolution.
@export var hybrid_bloom_enabled: bool = false:
	set(value):
		if hybrid_bloom_enabled == value:
			return
		hybrid_bloom_enabled = value
		emit_changed()

@export_range(0.2, 1.5, 0.02) var hybrid_bloom_threshold: float = 0.72:
	set(value):
		var clamped := clampf(value, 0.2, 1.5)
		if is_equal_approx(hybrid_bloom_threshold, clamped):
			return
		hybrid_bloom_threshold = clamped
		emit_changed()

@export_range(0.0, 1.5, 0.02) var hybrid_bloom_strength: float = 0.42:
	set(value):
		var clamped := clampf(value, 0.0, 1.5)
		if is_equal_approx(hybrid_bloom_strength, clamped):
			return
		hybrid_bloom_strength = clamped
		emit_changed()

@export_group("Camera")
@export var camera_snap_enabled: bool = true:
	set(value):
		if camera_snap_enabled == value:
			return
		camera_snap_enabled = value
		emit_changed()

## Shift the snapped image at window-pixel precision during integer upscale.
@export var camera_subpixel_enabled: bool = true:
	set(value):
		if camera_subpixel_enabled == value:
			return
		camera_subpixel_enabled = value
		emit_changed()

@export_range(30.0, 45.0, 0.5, "suffix:deg") var camera_pitch_degrees: float = 40.0:
	set(value):
		var clamped := clampf(value, 30.0, 45.0)
		if is_equal_approx(camera_pitch_degrees, clamped):
			return
		camera_pitch_degrees = clamped
		emit_changed()

@export_range(2.0, 100.0, 0.5) var ortho_size: float = 11.0:
	set(value):
		var clamped := maxf(2.0, value)
		if is_equal_approx(ortho_size, clamped):
			return
		ortho_size = clamped
		emit_changed()

@export var ortho_zoom_steps: Array[float] = [11.0, 12.0, 18.0, 24.0]:
	set(value):
		ortho_zoom_steps = value
		emit_changed()

@export_group("Lighting")
@export var hue_shift_enabled: bool = true:
	set(value):
		if hue_shift_enabled == value:
			return
		hue_shift_enabled = value
		emit_changed()

@export var quantized_lighting_enabled: bool = true:
	set(value):
		if quantized_lighting_enabled == value:
			return
		quantized_lighting_enabled = value
		emit_changed()

@export var dynamic_shadows_enabled: bool = true:
	set(value):
		if dynamic_shadows_enabled == value:
			return
		dynamic_shadows_enabled = value
		emit_changed()

@export var local_lights_enabled: bool = true:
	set(value):
		if local_lights_enabled == value:
			return
		local_lights_enabled = value
		emit_changed()

@export var baked_lighting_enabled: bool = true:
	set(value):
		if baked_lighting_enabled == value:
			return
		baked_lighting_enabled = value
		emit_changed()

@export_range(1, 8, 1) var direct_light_bands: int = 4:
	set(value):
		var clamped := clampi(value, 1, 8)
		if direct_light_bands == clamped:
			return
		direct_light_bands = clamped
		emit_changed()

## Distance falloff steps for local lights on stylized materials. Zero uses smooth falloff.
@export_range(0, 8, 1) var local_light_falloff_bands: int = 0:
	set(value):
		var clamped: int = clampi(value, 0, 8)
		if local_light_falloff_bands == clamped:
			return
		local_light_falloff_bands = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var ambient_strength: float = 0.30:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(ambient_strength, clamped):
			return
		ambient_strength = clamped
		emit_changed()

@export var key_light_color: Color = Color(1.0, 0.92, 0.78, 1.0):
	set(value):
		if key_light_color == value:
			return
		key_light_color = value
		emit_changed()

@export_range(0.0, 4.0, 0.05) var key_light_energy: float = 1.55:
	set(value):
		var clamped := clampf(value, 0.0, 4.0)
		if is_equal_approx(key_light_energy, clamped):
			return
		key_light_energy = clamped
		emit_changed()

@export var ambient_sky_color: Color = Color(0.42, 0.56, 0.84, 1.0):
	set(value):
		if ambient_sky_color == value:
			return
		ambient_sky_color = value
		emit_changed()

@export var ambient_ground_color: Color = Color(0.32, 0.27, 0.25, 1.0):
	set(value):
		if ambient_ground_color == value:
			return
		ambient_ground_color = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var ground_bounce_strength: float = 0.22:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(ground_bounce_strength, clamped):
			return
		ground_bounce_strength = clamped
		emit_changed()

@export var quantize_shadow_penumbra: bool = true:
	set(value):
		if quantize_shadow_penumbra == value:
			return
		quantize_shadow_penumbra = value
		emit_changed()

@export_range(1, 4, 1) var shadow_penumbra_bands: int = 3:
	set(value):
		var clamped := clampi(value, 1, 4)
		if shadow_penumbra_bands == clamped:
			return
		shadow_penumbra_bands = clamped
		emit_changed()

@export_group("Environment")
@export var ao_enabled: bool = true:
	set(value):
		if ao_enabled == value:
			return
		ao_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var ao_strength: float = 0.34:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(ao_strength, clamped):
			return
		ao_strength = clamped
		emit_changed()

@export_range(0.1, 3.0, 0.05) var ao_radius: float = 1.05:
	set(value):
		var clamped := clampf(value, 0.1, 3.0)
		if is_equal_approx(ao_radius, clamped):
			return
		ao_radius = clamped
		emit_changed()

## Cool tint applied to contact shadows (Forward+ SSAO pulls crevices toward cool ambient/ramp shadows).
@export var ao_tint: Color = Color(0.22, 0.29, 0.50, 1.0):
	set(value):
		if ao_tint == value:
			return
		ao_tint = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var ao_light_affect: float = 0.28:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(ao_light_affect, clamped):
			return
		ao_light_affect = clamped
		emit_changed()

@export_range(0.5, 4.0, 0.05) var ssao_power: float = 1.65:
	set(value):
		var clamped := clampf(value, 0.5, 4.0)
		if is_equal_approx(ssao_power, clamped):
			return
		ssao_power = clamped
		emit_changed()

@export_range(0.0, 2.0, 0.05) var ssao_detail: float = 0.45:
	set(value):
		var clamped := clampf(value, 0.0, 2.0)
		if is_equal_approx(ssao_detail, clamped):
			return
		ssao_detail = clamped
		emit_changed()

@export_range(0.0, 0.5, 0.01) var ssao_horizon: float = 0.06:
	set(value):
		var clamped := clampf(value, 0.0, 0.5)
		if is_equal_approx(ssao_horizon, clamped):
			return
		ssao_horizon = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.02) var ssao_sharpness: float = 0.92:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(ssao_sharpness, clamped):
			return
		ssao_sharpness = clamped
		emit_changed()

@export var contact_shadows_enabled: bool = true:
	set(value):
		if contact_shadows_enabled == value:
			return
		contact_shadows_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var contact_shadow_strength: float = 0.48:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(contact_shadow_strength, clamped):
			return
		contact_shadow_strength = clamped
		emit_changed()

@export_range(1, 4, 1) var contact_shadow_bands: int = 2:
	set(value):
		var clamped := clampi(value, 1, 4)
		if contact_shadow_bands == clamped:
			return
		contact_shadow_bands = clamped
		emit_changed()

@export var indirect_light_enabled: bool = true:
	set(value):
		if indirect_light_enabled == value:
			return
		indirect_light_enabled = value
		emit_changed()

@export var indirect_light_mode: IndirectLightMode = IndirectLightMode.SDFGI:
	set(value):
		if indirect_light_mode == value:
			return
		indirect_light_mode = value
		emit_changed()

@export_range(0.0, 3.0, 0.05) var indirect_light_energy: float = 0.95:
	set(value):
		var clamped := clampf(value, 0.0, 3.0)
		if is_equal_approx(indirect_light_energy, clamped):
			return
		indirect_light_energy = clamped
		emit_changed()

@export_range(0.1, 2.0, 0.05) var sdfgi_min_cell_size: float = 0.50:
	set(value):
		var clamped := clampf(value, 0.1, 2.0)
		if is_equal_approx(sdfgi_min_cell_size, clamped):
			return
		sdfgi_min_cell_size = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.05) var sdfgi_bounce_feedback: float = 0.50:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(sdfgi_bounce_feedback, clamped):
			return
		sdfgi_bounce_feedback = clamped
		emit_changed()

@export var ssil_enabled: bool = true:
	set(value):
		if ssil_enabled == value:
			return
		ssil_enabled = value
		emit_changed()

@export_group("Reflections & Wetness")
@export var ssr_enabled: bool = true:
	set(value):
		if ssr_enabled == value:
			return
		ssr_enabled = value
		emit_changed()

@export_range(8, 128, 4) var ssr_max_steps: int = 48:
	set(value):
		var clamped := clampi(value, 8, 128)
		if ssr_max_steps == clamped:
			return
		ssr_max_steps = clamped
		emit_changed()

@export var wet_surfaces_enabled: bool = true:
	set(value):
		if wet_surfaces_enabled == value:
			return
		wet_surfaces_enabled = value
		emit_changed()

@export var water_enabled: bool = true:
	set(value):
		if water_enabled == value:
			return
		water_enabled = value
		emit_changed()

@export_group("Edges & Rim")
@export var edges_enabled: bool = true:
	set(value):
		if edges_enabled == value:
			return
		edges_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var edge_highlight_strength: float = 0.45:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(edge_highlight_strength, clamped):
			return
		edge_highlight_strength = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var edge_silhouette_strength: float = 0.52:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(edge_silhouette_strength, clamped):
			return
		edge_silhouette_strength = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var edge_concave_strength: float = 0.36:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(edge_concave_strength, clamped):
			return
		edge_concave_strength = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var edge_convex_dark_strength: float = 0.22:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(edge_convex_dark_strength, clamped):
			return
		edge_convex_dark_strength = clamped
		emit_changed()

@export var edge_shadow_tint: Color = Color(0.36, 0.42, 0.62, 1.0):
	set(value):
		if edge_shadow_tint == value:
			return
		edge_shadow_tint = value
		emit_changed()

@export var edge_highlight_tint: Color = Color(1.18, 1.12, 0.96, 1.0):
	set(value):
		if edge_highlight_tint == value:
			return
		edge_highlight_tint = value
		emit_changed()

@export var edge_min_outline_color: Color = Color(0.08, 0.09, 0.16, 1.0):
	set(value):
		if edge_min_outline_color == value:
			return
		edge_min_outline_color = value
		emit_changed()

@export var rim_enabled: bool = true:
	set(value):
		if rim_enabled == value:
			return
		rim_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var rim_strength: float = 0.15:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(rim_strength, clamped):
			return
		rim_strength = clamped
		emit_changed()

@export var specular_enabled: bool = true:
	set(value):
		if specular_enabled == value:
			return
		specular_enabled = value
		emit_changed()

@export_group("Atmosphere & Post")
@export var fog_enabled: bool = true:
	set(value):
		if fog_enabled == value:
			return
		fog_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var fog_strength: float = 0.14:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(fog_strength, clamped):
			return
		fog_strength = clamped
		emit_changed()

@export var fog_color: Color = Color(0.11, 0.15, 0.25, 1.0):
	set(value):
		if fog_color == value:
			return
		fog_color = value
		emit_changed()

@export var volumetric_fog_enabled: bool = true:
	set(value):
		if volumetric_fog_enabled == value:
			return
		volumetric_fog_enabled = value
		emit_changed()

@export_range(0.0, 0.15, 0.002) var volumetric_fog_density: float = 0.018:
	set(value):
		var clamped := clampf(value, 0.0, 0.15)
		if is_equal_approx(volumetric_fog_density, clamped):
			return
		volumetric_fog_density = clamped
		emit_changed()

@export var volumetric_fog_albedo: Color = Color(0.28, 0.42, 0.62, 1.0):
	set(value):
		if volumetric_fog_albedo == value:
			return
		volumetric_fog_albedo = value
		emit_changed()

@export var volumetric_fog_emission: Color = Color(0.03, 0.06, 0.12, 1.0):
	set(value):
		if volumetric_fog_emission == value:
			return
		volumetric_fog_emission = value
		emit_changed()

@export var screen_space_distortion_enabled: bool = true:
	set(value):
		if screen_space_distortion_enabled == value:
			return
		screen_space_distortion_enabled = value
		emit_changed()

@export var emissions_enabled: bool = true:
	set(value):
		if emissions_enabled == value:
			return
		emissions_enabled = value
		emit_changed()

@export var bloom_enabled: bool = true:
	set(value):
		if bloom_enabled == value:
			return
		bloom_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var bloom_strength: float = 0.18:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(bloom_strength, clamped):
			return
		bloom_strength = clamped
		emit_changed()

@export_range(0.5, 4.0, 0.05) var bloom_hdr_threshold: float = 1.12:
	set(value):
		var clamped := clampf(value, 0.5, 4.0)
		if is_equal_approx(bloom_hdr_threshold, clamped):
			return
		bloom_hdr_threshold = clamped
		emit_changed()

@export var dither_enabled: bool = true:
	set(value):
		if dither_enabled == value:
			return
		dither_enabled = value
		emit_changed()

@export_range(0.0, 1.0, 0.01) var dither_strength: float = 0.10:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(dither_strength, clamped):
			return
		dither_strength = clamped
		emit_changed()

@export_group("Manga Screentone (T-112)")
## Printed-comic post-process on the world render (render/shaders/manga_screentone_post.gdshader):
## flat tone bands, screentone dots in dark areas and ink outlines. It runs at internal
## resolution, so the UI is never toned.
## Defaults are a subtle pass tuned for our dark scenes (human request). The shader's stock
## printed-page look is tone_strength 1, keep_color 0.35, tone_steps 3, pattern_size 6,
## pattern_reach 0.5, pattern_strength 0.9, outline_strength 0.8, outline_threshold 0.18.
@export var screentone_enabled: bool = true:
	set(value):
		if screentone_enabled == value:
			return
		screentone_enabled = value
		emit_changed()

## How much the flat paper toning replaces the scene: 0 keeps the original image (only dots and
## outlines on top), 1 is the full printed-page look.
@export_range(0.0, 1.0, 0.01) var screentone_tone_strength: float = 0.25:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(screentone_tone_strength, clamped):
			return
		screentone_tone_strength = clamped
		emit_changed()

## 0 = black ink on paper, 1 = keep the scene colours under the pattern.
@export_range(0.0, 1.0, 0.01) var screentone_keep_color: float = 0.8:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(screentone_keep_color, clamped):
			return
		screentone_keep_color = clamped
		emit_changed()

@export var screentone_paper_color: Color = Color(0.97, 0.96, 0.92, 1.0):
	set(value):
		if screentone_paper_color == value:
			return
		screentone_paper_color = value
		emit_changed()

@export var screentone_ink_color: Color = Color(0.06, 0.06, 0.08, 1.0):
	set(value):
		if screentone_ink_color == value:
			return
		screentone_ink_color = value
		emit_changed()

## Flat tone steps the picture is cut into.
@export_range(2, 6, 1) var screentone_tone_steps: int = 4:
	set(value):
		var clamped := clampi(value, 2, 6)
		if screentone_tone_steps == clamped:
			return
		screentone_tone_steps = clamped
		emit_changed()

@export_range(0.5, 1.5, 0.01) var screentone_brightness: float = 1.0:
	set(value):
		var clamped := clampf(value, 0.5, 1.5)
		if is_equal_approx(screentone_brightness, clamped):
			return
		screentone_brightness = clamped
		emit_changed()

## 0 none, 1 dots, 2 lines, 3 crosshatch.
@export_enum("None", "Dots", "Lines", "Crosshatch") var screentone_pattern: int = 1:
	set(value):
		var clamped := clampi(value, 0, 3)
		if screentone_pattern == clamped:
			return
		screentone_pattern = clamped
		emit_changed()

## Internal-resolution pixels per pattern cell.
@export_range(3.0, 24.0, 0.5) var screentone_pattern_size: float = 3.0:
	set(value):
		var clamped := clampf(value, 3.0, 24.0)
		if is_equal_approx(screentone_pattern_size, clamped):
			return
		screentone_pattern_size = clamped
		emit_changed()

@export_range(0.0, 180.0, 1.0, "suffix:deg") var screentone_pattern_angle: float = 45.0:
	set(value):
		var clamped := clampf(value, 0.0, 180.0)
		if is_equal_approx(screentone_pattern_angle, clamped):
			return
		screentone_pattern_angle = clamped
		emit_changed()

## How bright an area can be and still get the pattern.
@export_range(0.05, 1.0, 0.01) var screentone_pattern_reach: float = 0.18:
	set(value):
		var clamped := clampf(value, 0.05, 1.0)
		if is_equal_approx(screentone_pattern_reach, clamped):
			return
		screentone_pattern_reach = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var screentone_pattern_strength: float = 0.35:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(screentone_pattern_strength, clamped):
			return
		screentone_pattern_strength = clamped
		emit_changed()

@export_range(0.0, 1.0, 0.01) var screentone_outline_strength: float = 0.35:
	set(value):
		var clamped := clampf(value, 0.0, 1.0)
		if is_equal_approx(screentone_outline_strength, clamped):
			return
		screentone_outline_strength = clamped
		emit_changed()

## Lower draws more lines.
@export_range(0.01, 1.0, 0.01) var screentone_outline_threshold: float = 0.3:
	set(value):
		var clamped := clampf(value, 0.01, 1.0)
		if is_equal_approx(screentone_outline_threshold, clamped):
			return
		screentone_outline_threshold = clamped
		emit_changed()

## Internal-resolution pixels.
@export_range(0.5, 3.0, 0.1) var screentone_outline_width: float = 1.0:
	set(value):
		var clamped := clampf(value, 0.5, 3.0)
		if is_equal_approx(screentone_outline_width, clamped):
			return
		screentone_outline_width = clamped
		emit_changed()


## Change only rendering settings, retaining the scene's camera angle and gameplay framing.
func apply_render_preset(soft_cel: bool) -> void:
	var path: String = "res://render/soft_cel_visual_style_profile.tres" if soft_cel else "res://render/default_visual_style_profile.tres"
	apply_render_profile(load(path) as VisualStyleProfile)


func apply_render_profile(preset: VisualStyleProfile) -> void:
	set_block_signals(true)
	for property: Dictionary in preset.get_property_list():
		var key: String = property["name"]
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		if key in ["camera_pitch_degrees", "ortho_size", "ortho_zoom_steps", "third_person_enabled"]:
			continue
		set(key, preset.get(key))
	set_block_signals(false)
	emit_changed()

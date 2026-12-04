shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Pure Physical Martial-Arts Sakuga Motion Smear & Directional Speed Lines Shader:
// No magical chakra glow — crisp hand-drawn cel wind-shear streaks, white highlight core,
// ink-slate outer edges, and razor-sharp 2-frame impact burst synced to Mae Geri extension
// (attack_progress 0.45 -> 0.62).
// UV.x = linear distance along kick thrust (0 at knee/hip -> 1 past foot impact tip)
// UV.y = radial/ribbon width across the smear cone (0..1)

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 highlight_color : source_color = vec4(0.96, 0.95, 0.92, 1.0);
uniform vec4 midtone_color : source_color = vec4(0.74, 0.78, 0.84, 1.0);
uniform vec4 ink_color : source_color = vec4(0.14, 0.16, 0.22, 1.0);

uniform float attack_progress : hint_range(0.0, 1.0) = 0.52;
uniform float impact_start : hint_range(0.0, 0.9) = 0.45;
uniform float impact_end : hint_range(0.1, 1.0) = 0.64;
uniform float line_density : hint_range(4.0, 32.0) = 16.0;
uniform float line_sharpness : hint_range(0.1, 0.95) = 0.62;
uniform float smear_opacity : hint_range(0.0, 1.0) = 0.92;
uniform float ink_border_strength : hint_range(0.0, 1.0) = 0.65;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	// Active ONLY during the explosive 2-frame snap & brief impact hold of the Mae Geri.
	float span = max(impact_end - impact_start, 0.02);
	float local_t = (attack_progress - impact_start) / span;
	if (local_t <= 0.0 || local_t >= 1.0) {
		discard;
	}

	// Ultra-sharp sakuga attack envelope: instant snap-in (2 frames), brisk crisp fade-out.
	float env = smoothstep(0.0, 0.14, local_t) * smoothstep(1.0, 0.42, local_t);

	// Thrust head shoots rapidly forward from 0 -> 1 along UV.x.
	float head = smoothstep(0.0, 0.35, local_t) * 1.05;
	float tail = smoothstep(0.28, 1.0, local_t) * 0.72;
	float along = smoothstep(tail, tail + 0.12, UV.x) * smoothstep(head + 0.06, head - 0.08, UV.x);

	// Tapered physical air-displacement cone across UV.y (crisp edge, hollow center wind streaks).
	float center_dist = abs(UV.y - 0.5) * 2.0;
	float cone_taper = mix(0.28, 0.98, pow(UV.x, 0.65));
	float shape = smoothstep(cone_taper, cone_taper - 0.14, center_dist);

	// Hand-drawn parallel directional speed lines quantized in discrete strips.
	float strip_id = floor(UV.y * line_density);
	float strip_rnd = hash11(strip_id);
	float strip_local = fract(UV.y * line_density);
	float line_width = mix(0.18, 0.52, strip_rnd);
	float speed_line = step(abs(strip_local - 0.5), line_width * 0.5) * step(1.0 - line_sharpness, strip_rnd);

	// Crisp solid motion smear core near the kicking foot + outer speed lines.
	float smear_core = smoothstep(0.32, 0.78, UV.x) * smoothstep(0.62, 0.22, center_dist) * (1.0 - local_t * 0.65);
	float mask = clamp((speed_line * 0.85 + smear_core * 1.1) * along * shape * env, 0.0, 1.0);

	// Hard cel-shaded alpha cutout (no soft blurry glow — authentic 2D sakuga linework).
	if (mask < 0.22) {
		discard;
	}

	// 3-tone hand-drawn cel palette: dark ink outer edge, cool grey midtone, crisp off-white core.
	vec3 col = highlight_color.rgb;
	if (mask < 0.40 && ink_border_strength > 0.05) {
		col = mix(midtone_color.rgb, ink_color.rgb, ink_border_strength);
	} else if (mask < 0.68) {
		col = midtone_color.rgb;
	}

	if (ink_style_enabled) { col = mask < 0.42 ? vfx_ink.rgb : (mask < 0.72 ? vfx_midtone.rgb : vfx_paper.rgb); }
	ALBEDO = col;
	ALPHA = smear_opacity;
}

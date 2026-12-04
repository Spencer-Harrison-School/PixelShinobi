shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Pure Physical Hand-Drawn Sakuga Curved Motion Smear & Circular Speed Lines Shader:
// Used for Wind Step Mawashi Geri (R / L) and 360-degree Ushiro Mawashi Geri.
// Crisp 3-tone cel shading (off-white highlight, cool slate midtone, dark ink linework) —
// zero magical glow or chakra neon.
// UV.x = progress along the circular arc (0 -> 1), UV.y = inner radius (0) -> outer foot tip (1).

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 highlight_color : source_color = vec4(0.96, 0.95, 0.91, 1.0);
uniform vec4 midtone_color : source_color = vec4(0.72, 0.77, 0.85, 1.0);
uniform vec4 ink_color : source_color = vec4(0.13, 0.15, 0.22, 1.0);

uniform float attack_progress : hint_range(0.0, 1.0) = 0.50;
uniform float sweep_direction : hint_range(-1.0, 1.0) = 1.0;
uniform float impact_start : hint_range(0.0, 0.9) = 0.38;
uniform float impact_end : hint_range(0.1, 1.0) = 0.58;
uniform float trail_arc : hint_range(0.15, 1.0) = 0.64;
uniform float line_density : hint_range(4.0, 28.0) = 14.0;
uniform float smear_opacity : hint_range(0.0, 1.0) = 0.92;
uniform float ink_border_strength : hint_range(0.0, 1.0) = 0.72;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	float span = max(impact_end - impact_start, 0.02);
	float local_t = (attack_progress - impact_start) / span;
	if (local_t <= 0.0 || local_t >= 1.0) {
		discard;
	}

	float u_arc = (sweep_direction >= 0.0) ? UV.x : (1.0 - UV.x);
	// Rapid sakuga whip head sweeps across the crescent arc.
	float head = mix(0.08, 1.12, pow(clamp(local_t * 1.35, 0.0, 1.0), 0.52));
	float behind = head - u_arc;
	if (behind < 0.0 || behind > trail_arc) {
		discard;
	}

	float trail_t = 1.0 - (behind / max(trail_arc, 0.01)); // 1 at kicking foot, 0 at fading tail
	float env = smoothstep(0.0, 0.12, local_t) * smoothstep(1.0, 0.36, local_t);

	// Bold tapered crescent silhouette: wide near impact tip, razor-thin curved tail.
	float inner_cut = mix(0.90, 0.18, pow(trail_t, 0.58));
	float radial = smoothstep(inner_cut, inner_cut + 0.14, UV.y) * smoothstep(1.0, 0.88, UV.y);

	// Concentric hand-drawn curved speed lines following the leg's circular trajectory.
	float track_id = floor(UV.y * line_density);
	float track_rnd = hash11(track_id);
	float track_local = fract(UV.y * line_density);
	float line_w = mix(0.18, 0.55, track_rnd);
	float speed_line = step(abs(track_local - 0.5), line_w * 0.5) * step(0.32, track_rnd);

	// Solid bold smear crescent near the sweeping foot + crisp trailing speed lines.
	float smear_body = smoothstep(0.36, 0.88, trail_t) * smoothstep(0.32, 0.72, UV.y);
	float mask = clamp((smear_body * 1.15 + speed_line * 0.82 * trail_t) * radial * env, 0.0, 1.0);

	if (mask < 0.22) {
		discard;
	}

	// Hard 3-tone hand-drawn anime cel palette (dark ink outer edge, slate mid, off-white leading edge).
	vec3 col = highlight_color.rgb;
	if (mask < 0.42 && ink_border_strength > 0.05) {
		col = mix(midtone_color.rgb, ink_color.rgb, ink_border_strength);
	} else if (mask < 0.72) {
		col = midtone_color.rgb;
	}

	if (ink_style_enabled) { col = mask < 0.42 ? vfx_ink.rgb : (mask < 0.72 ? vfx_midtone.rgb : vfx_paper.rgb); }
	ALBEDO = col;
	ALPHA = smear_opacity;
}

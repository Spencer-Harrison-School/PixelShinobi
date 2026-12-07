shader_type spatial;
// T-126 nature material on a ribbon: smears, slash arcs, trails, beams.
// UV.x runs along the stroke (0 where it starts, 1 at the leading end), UV.y across it.
// `progress` draws the stroke from start to head, then lifts it off the page from the start.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/vfx/nature_material.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 0.5;
// Share of the lifetime spent drawing the stroke; the rest erases it.
uniform float draw_time : hint_range(0.05, 0.95) = 0.4;
// 0: even width. 1: needle tail, full-width head.
uniform float taper : hint_range(0.0, 1.0) = 0.8;
// Stroke length divided by its width, so the noise is not stretched.
uniform float aspect = 4.0;
// Seconds of noise travel over the whole stroke.
uniform float duration = 0.3;

void fragment() {
	float head = smoothstep(0.0, draw_time, progress);
	float lift = smoothstep(draw_time, 1.0, progress);
	float tail = lift * head;
	float span = max(head - tail, 0.0001);
	float s = (UV.x - tail) / span;
	if (s < 0.0 || s > 1.0) {
		discard;
	}
	float across = abs(UV.y * 2.0 - 1.0);
	// Brush profile: thin tail, belly near the head, rounded tip.
	float width = mix(1.0, pow(s, 0.7), taper) * (1.0 - pow(s, 9.0)) * (1.0 - lift * 0.45);
	float edge = width - across;
	float tone = clamp(edge, 0.0, 1.0) * mix(0.55, 1.15, s);
	vec2 stroke_uv = vec2(UV.y, UV.x * aspect);
	float thinning = clamp((1.0 - s) * 0.9 + lift * 0.8, 0.0, 1.0);
	vec4 shade = nature_shade(edge, tone, stroke_uv, stroke_uv, thinning, progress * duration);
	if (shade.a < 0.01) {
		discard;
	}
	ALBEDO = shade.rgb;
	ALPHA = shade.a;
}

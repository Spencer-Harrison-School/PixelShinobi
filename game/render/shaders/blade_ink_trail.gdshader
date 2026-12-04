shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://render/shaders/ink_brush.gdshaderinc"
uniform float seed = 0.0;

void fragment() {
	float life = COLOR.r;
	float coverage = ink_coverage(abs(UV.x - 0.5) - 0.49);
	if (ink_style_enabled) { coverage *= ink_drybrush(UV, 1.0 - life, seed); }
	if (coverage < 0.01) { discard; }
	float leading_edge = ink_coverage(UV.x - 0.14);
	ALBEDO = ink_style_enabled ? mix(vfx_ink.rgb, vfx_paper.rgb, leading_edge) : mix(vec3(0.005), vec3(1.0), leading_edge);
	ALPHA = coverage;
}

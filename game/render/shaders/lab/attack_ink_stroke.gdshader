shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://render/shaders/ink_brush.gdshaderinc"
uniform float attack_progress : hint_range(0.0, 1.0) = 0.0;
uniform float impact_start : hint_range(0.0, 1.0) = 0.38;
uniform float impact_end : hint_range(0.0, 1.0) = 0.65;
uniform float sweep_direction = 1.0;

void fragment() {
	if (!ink_style_enabled) { discard; }
	float age = (attack_progress - impact_start) / max(impact_end - impact_start, 0.01);
	if (age < 0.0 || age > 1.0) { discard; }
	float u = sweep_direction >= 0.0 ? UV.x : 1.0 - UV.x;
	float head = min(age * 3.5, 1.0);
	float tail = max(0.0, age * 1.25 - 0.3);
	float coverage = ink_coverage(u - head) * ink_coverage(tail - u);
	float thickness = sin(clamp((u - tail) / max(head - tail, 0.01), 0.0, 1.0) * PI);
	coverage *= ink_coverage(abs(UV.y - 0.5) - thickness * 0.42);
	coverage *= ink_drybrush(vec2(UV.y, u), age, 0.0);
	if (coverage < 0.01) { discard; }
	float edge = ink_coverage(abs(UV.y - 0.5) - thickness * 0.3);
	ALBEDO = mix(vfx_ink.rgb, vfx_paper.rgb, edge);
	ALPHA = coverage;
}

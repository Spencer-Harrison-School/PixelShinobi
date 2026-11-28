shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 impact_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float radius = length(p);
    float ring = step(abs(radius - mix(0.15, 0.9, progress)), 0.13);
    float cross_shape = max(step(abs(p.x), 0.09), step(abs(p.y), 0.09)) * step(radius, 0.85);
    float alpha = max(ring, cross_shape * (1.0 - progress)) * (1.0 - progress);
    if (alpha < 0.2) { discard; }
    ALBEDO = impact_color.rgb;
    EMISSION = impact_color.rgb * 1.6;
    ALPHA = floor(alpha * 3.0) / 3.0;
}

shader_type spatial;
// T-064 style- and nature-matched impact shapes. Camera-facing, hard edged so they survive the
// low-resolution pixel pass, and kept thin so they frame the struck pose instead of covering it.
//   style_mode  -1 none, 0 compact chakra pulse (Gentle Palm), 1 directional wind arc (Wind Step)
//   nature_mode  Element.Kind: 0 none, 1 fire embers, 2 water splash, 3 lightning violet discharge
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform int style_mode : hint_range(-1, 1) = 0;
uniform int nature_mode : hint_range(0, 3) = 0;
uniform vec4 style_color : source_color = vec4(0.7, 0.9, 1.0, 1.0);
uniform vec4 nature_color : source_color = vec4(1.0, 0.5, 0.25, 1.0);
uniform vec4 ink_color : source_color = vec4(0.035, 0.03, 0.045, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
// World-space direction the strike travelled. The wind arc bows and sweeps along it.
uniform vec3 hit_direction = vec3(0.0, 0.0, -1.0);
// Dark edge around the bright strokes so they read over pale cloth and floors. 0 disables.
uniform float outline : hint_range(0.0, 0.08) = 0.035;

varying vec2 screen_bias;

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

void vertex() {
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_x,
		INV_VIEW_MATRIX[1] * scale_y,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
	vec3 view_dir = (VIEW_MATRIX * vec4(hit_direction, 0.0)).xyz;
	screen_bias = length(view_dir.xy) > 0.001 ? normalize(view_dir.xy) : vec2(1.0, 0.0);
}

// Distance-band helper: 1 when |d| < half_width.
float band(float d, float half_width) {
	return ink_coverage(abs(d) - max(half_width, 0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float grow = 1.0 - (1.0 - progress) * (1.0 - progress);
	float fade = clamp((progress - 0.35) / 0.65, 0.0, 1.0);

	float shape = 0.0;
	float edge = 0.0;
	float core = 0.0;
	vec3 shape_color = vec3(1.0);

	if (style_mode == 0) {
		// Compact chakra pulse: a bright core, then one ring that snaps out and thins, and a
		// second, later ring inside it. Stays within ~0.7 of the quad.
		float radius = mix(0.16, 0.7, grow);
		float width = mix(0.16, 0.03, progress);
		shape = max(shape, band(r - radius, width * 0.5));
		edge = max(edge, band(r - radius, width * 0.5 + outline));
		float late = clamp((progress - 0.18) / 0.82, 0.0, 1.0);
		float radius2 = mix(0.08, 0.42, 1.0 - (1.0 - late) * (1.0 - late));
		float ring2 = band(r - radius2, mix(0.05, 0.012, late) * 0.5) * step(0.18, progress);
		shape = max(shape, ring2);
		core = step(r, 0.24 * (1.0 - progress * 4.0)) * step(progress, 0.22);
		shape_color = mix(style_color.rgb, vec3(1.0), 0.15);
	} else if (style_mode == 1) {
		// Directional wind arc: a tapered crescent ahead of the contact, bowing along the strike
		// and sweeping from one side to the other, plus three thin speed lines behind it.
		vec2 b = screen_bias;
		vec2 n = vec2(-b.y, b.x);
		vec2 c = -b * 0.5;
		vec2 q = p - c;
		float rq = length(q);
		float arc_radius = mix(0.5, 0.92, grow);
		float span = mix(0.6, 1.05, grow);
		float signed_angle = atan(dot(q, n), dot(q, b));
		float t = abs(signed_angle) / span;
		float sweep = step(signed_angle, mix(-span, span, min(grow * 1.7, 1.0)));
		float taper = (1.0 - t) * (1.0 - fade * 0.8);
		float width = 0.15 * taper;
		float inside = step(t, 1.0) * sweep * step(0.0, rq);
		shape = max(shape, band(rq - arc_radius, width * 0.5) * inside);
		edge = max(edge, band(rq - arc_radius, width * 0.5 + outline) * inside);
		float along = dot(p, b);
		float across = dot(p, n);
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float offset = (fi - 1.0) * 0.32 + (hash(fi + 3.0) - 0.5) * 0.1;
			float head = mix(-0.55, 0.32, grow) - abs(fi - 1.0) * 0.12;
			float length_ = 0.4 * (1.0 - fade);
			float line = band(across - offset, 0.016) * step(head - length_, along) * step(along, head);
			shape = max(shape, line);
		}
		shape_color = mix(style_color.rgb, vec3(1.0), 0.12);
	}

	float spark = 0.0;
	vec3 spark_color = nature_color.rgb;
	if (nature_mode == 1) {
		// Embers: small square cinders kicked out and drifting up, shrinking as they cool.
		for (int i = 0; i < 7; i++) {
			float fi = float(i) + 20.0;
			float a = hash(fi) * TAU;
			float start = hash(fi + 1.0) * 0.15;
			float life = clamp((progress - start) / (1.0 - start), 0.0, 1.0);
			vec2 dir = vec2(cos(a), sin(a) * 0.6 + 0.35);
			vec2 at = dir * mix(0.12, 0.62, (1.0 - (1.0 - life) * (1.0 - life))) * mix(0.7, 1.1, hash(fi + 2.0));
			at += vec2(sin(life * 9.0 + fi) * 0.04, life * 0.3);
			float size = 0.055 * (1.0 - life) * step(start, progress);
			vec2 d = abs(p - at);
			spark = max(spark, step(max(d.x, d.y), size));
		}
		spark_color = progress < 0.3 ? mix(vec3(1.0, 0.92, 0.55), nature_color.rgb, 0.3) : nature_color.rgb;
	} else if (nature_mode == 2) {
		// Splash: droplets thrown up and out in an arc then falling, over a flat splash ring.
		for (int i = 0; i < 8; i++) {
			float fi = float(i) + 50.0;
			float a = mix(0.15, PI - 0.15, hash(fi));
			vec2 v = vec2(cos(a), sin(a) * 0.9 + 0.3) * mix(1.0, 1.5, hash(fi + 1.0));
			float t = progress * 0.62;
			vec2 at = v * t + vec2(0.0, -1.9 * t * t);
			float radius_ = mix(0.06, 0.022, progress);
			spark = max(spark, step(length(p - at), radius_));
		}
		float ring = band(length(p * vec2(1.0, 2.6)) - mix(0.1, 0.62, grow), 0.03) * step(progress, 0.55);
		spark = max(spark, ring);
		spark_color = mix(nature_color.rgb, vec3(1.0), 0.3);
	} else if (nature_mode == 3) {
		// Violet discharge: four jagged bolts that flicker and re-route a few times.
		float epoch = ink_style_enabled ? 0.0 : floor(progress * 5.0);
		for (int i = 0; i < 4; i++) {
			float fi = float(i) * 13.0 + 90.0;
			float a = (float(i) + hash(fi + epoch) * 0.6) / 4.0 * TAU;
			vec2 dir = vec2(cos(a), sin(a));
			vec2 perp = vec2(-dir.y, dir.x);
			float u = dot(p, dir);
			float v = dot(p, perp);
			float x = u * 7.0;
			float k = floor(x);
			float zig = mix(hash(k + fi + epoch * 7.0), hash(k + 1.0 + fi + epoch * 7.0), fract(x)) - 0.5;
			zig *= 0.16 * smoothstep(0.0, 0.2, u);
			float reach = mix(0.35, 0.88, hash(fi + 4.0)) * grow;
			float lit = step(0.3, fract(progress * 7.0 + hash(fi + 5.0)));
			spark = max(spark, band(v - zig, 0.032) * step(0.1, u) * step(u, reach) * lit * (1.0 - step(0.85, progress)));
		}
		spark_color = mix(vec3(1.0), nature_color.rgb, 0.75);
	}

	if (shape < 0.01 && edge < 0.01 && spark < 0.01 && core < 0.01) {
		discard;
	}
	vec3 color = ink_color.rgb;
	if (shape > 0.5) {
		color = shape_color;
	}
	if (core > 0.5) {
		color = vec3(1.0);
	}
	if (spark > 0.5) {
		color = spark_color;
	}
	if (ink_style_enabled) {
		color = vfx_ink.rgb;
		color = mix(color, mix(vfx_paper.rgb, style_color.rgb, nature_accent), shape);
		color = mix(color, vfx_paper.rgb, core);
		color = mix(color, spark_color, spark);
	}
	ALBEDO = color;
	ALPHA = max(max(shape, edge), max(spark, core));
}

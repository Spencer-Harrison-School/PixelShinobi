shader_type spatial;
// T-126 nature material as a hit burst. One camera-facing quad plays a short layered animation:
//   1. impact glint: a hot disc and a four-point flare for the first frames;
//   2. body: a lobed shape that snaps out with squash-and-stretch along the strike, overshoots,
//      settles, hollows, then is torn apart by the nature's noise while its colour drifts;
//   3. shock ring: a thin ring that outruns the body and thins to nothing;
//   4. streaks: thin lines (speed lines, spray jets, jagged bolts) that detach and fly out;
//   5. flecks: a few dots flung past the rim, for when real particles are off.
// The parameters decide the nature's motif: a fan of round lobes is a thrown splash, tall rising
// lobes that cool to ink are a blast of flame, a small core with jagged flickering streaks is a
// lightning crackle.
// Uses the same `progress`, `seed` and `hit_direction` uniforms as the older impact shaders, so
// ImpactFeedback drives it the same way.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/vfx/nature_material.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 0.0;
// World-space direction the strike travelled.
uniform vec3 hit_direction = vec3(0.0, 0.0, -1.0);
// How far the burst is pushed and reaches along the strike.
uniform float direction_bias : hint_range(0.0, 2.0) = 0.6;

group_uniforms body;
uniform float body_scale : hint_range(0.2, 1.2) = 1.0;
uniform int lobes : hint_range(1, 24) = 7;
uniform float lobe_depth : hint_range(0.0, 0.5) = 0.3;
// 0 round petals, 1 needle spikes.
uniform float lobe_sharpness : hint_range(0.0, 1.0) = 0.2;
// Uneven lobe lengths and a jagged outline.
uniform float jag : hint_range(0.0, 1.0) = 0.0;
// 0 a full circle, 1 only thrown along the strike (a fan).
uniform float fan : hint_range(0.0, 1.0) = 0.0;
// Squares the lobes off into flat-ended blocks and turns the flecks into angular chunks.
uniform float blocky : hint_range(0.0, 1.0) = 0.0;
// Squash and stretch along the strike in the first frames.
uniform float stretch : hint_range(0.0, 1.0) = 0.4;
// The body grows past its size and settles back.
uniform float overshoot : hint_range(0.0, 1.0) = 0.3;
// How far the burst drifts up (or down) over its life, in quad units.
uniform float rise : hint_range(-1.0, 1.0) = 0.0;
// Lobes pointing up grow and lobes pointing down shrink: a flame shape. Negative drips.
uniform float lift : hint_range(-1.0, 1.0) = 0.0;
// Above 1 widens the bright heart of the body.
uniform float heat : hint_range(0.5, 2.5) = 1.0;
// 0: the body only tears away. 1: it opens into a thin ring first.
uniform float ring : hint_range(0.0, 1.0) = 0.6;
// How hard the nature's noise tears holes in the body as it fades.
uniform float erode : hint_range(0.0, 2.0) = 0.6;
// Winds the lobes and the streaks into a pinwheel of curved flow lines. The sign picks the turn.
uniform float swirl : hint_range(-1.0, 1.0) = 0.0;
// Colour drift over the life: above 0 cools down the ramp toward the deep band, below 0 whitens.
uniform float cooling : hint_range(-1.0, 1.0) = 0.0;

group_uniforms shock_ring;
// Ring thickness. 0 turns the ring off.
uniform float shock : hint_range(0.0, 1.0) = 0.7;
// How many times faster than the burst's life the ring reaches the quad edge.
uniform float shock_speed : hint_range(0.5, 4.0) = 1.8;
// Squashes the ring into a flat ellipse, like a ripple on the ground.
uniform float shock_flatten : hint_range(0.0, 1.0) = 0.0;

group_uniforms streaks;
uniform int streaks : hint_range(0, 16) = 6;
uniform float streak_length : hint_range(0.2, 1.0) = 0.9;
uniform float streak_width : hint_range(0.005, 0.08) = 0.022;
// 0 straight lines, 1 jagged bolts.
uniform float streak_jag : hint_range(0.0, 1.0) = 0.0;
// Streaks blink on and off (lightning re-routing).
uniform float flicker : hint_range(0.0, 1.0) = 0.0;

group_uniforms flash;
uniform float flash_time : hint_range(0.0, 0.5) = 0.12;
uniform float flash_radius : hint_range(0.0, 0.6) = 0.24;
// Size of the four-point flare over the flash disc. 0 is a plain disc.
uniform float glint : hint_range(0.0, 1.0) = 0.6;

group_uniforms flecks;
uniform int flecks : hint_range(0, 12) = 5;
uniform float fleck_gravity : hint_range(-2.0, 2.0) = 0.6;
uniform float fleck_size : hint_range(0.5, 3.0) = 1.0;
// Flecks melt into the body and each other like drops of liquid instead of sitting apart.
uniform float blob : hint_range(0.0, 1.0) = 0.0;

group_uniforms timing;
uniform float expand_time : hint_range(0.05, 0.8) = 0.28;
// Burst length in seconds, for the noise travel.
uniform float duration = 0.3;
// The noise re-draws this many times a second, like hand-drawn frames. 0 is smooth.
uniform float boil_fps : hint_range(0.0, 30.0) = 12.0;

varying vec2 screen_bias;

void vertex() {
	// Billboard while keeping the node's scale.
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_x,
		INV_VIEW_MATRIX[1] * scale_y,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
	vec3 view_dir = (VIEW_MATRIX * vec4(hit_direction, 0.0)).xyz;
	screen_bias = length(view_dir.xy) > 0.001 ? normalize(view_dir.xy) : vec2(0.0);
}

void fragment() {
	float clock = progress * duration;
	if (boil_fps > 0.0) {
		clock = floor(clock * boil_fps) / boil_fps;
	}
	float x = min(progress / expand_time, 1.0);
	float ease = 1.0 - pow(1.0 - x, 3.0);
	// Back-out: passes 1, then settles.
	float back_c = overshoot * 2.2;
	// (pow() of a negative base is undefined, so the powers are written out.)
	float back_x = x - 1.0;
	float grow = 1.0 + (back_c + 1.0) * back_x * back_x * back_x + back_c * back_x * back_x;
	float fade = clamp((progress - expand_time) / max(1.0 - expand_time, 0.001), 0.0, 1.0);

	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	bool aimed = dot(screen_bias, screen_bias) > 0.25;
	vec2 along_axis = aimed ? screen_bias : vec2(1.0, 0.0);
	vec2 across_axis = vec2(-along_axis.y, along_axis.x);
	vec2 centre = vec2(0.0, rise * progress * 0.3) + screen_bias * direction_bias * 0.1 * ease;

	// --- Body ---------------------------------------------------------------------------------
	vec2 q = p - centre;
	// Squash and stretch: long and thin along the strike at first, then round.
	float squash = 1.0 + (aimed ? stretch : 0.0) * (1.0 - ease) * 1.3;
	q = along_axis * (dot(q, along_axis) / squash) + across_axis * (dot(q, across_axis) * mix(1.0, squash, 0.6));
	float r = length(q);
	float angle = atan(q.y, q.x);
	vec2 dir = r > 0.0001 ? q / r : vec2(1.0, 0.0);
	float toward = dot(dir, screen_bias);

	// The slow wobble keeps the lobes from sitting at perfectly even angles.
	float wound = angle - swirl * r * 3.2;
	float a = wound / TAU * float(lobes) + seed + sin(wound * 2.0 + seed * 4.0) * (0.15 + jag * 0.4);
	float round_lobe = 0.5 + 0.5 * sin(a * TAU);
	float sharp_lobe = pow(1.0 - abs(fract(a) * 2.0 - 1.0), 3.0);
	float lobe = mix(round_lobe, sharp_lobe, lobe_sharpness);
	lobe = mix(lobe, smoothstep(0.42, 0.58, round_lobe), blocky);
	float uneven = mix(1.0, 0.35 + vfx_hash11(floor(a) + seed * 13.0) * 0.9, jag);
	float base_radius = mix(0.14, 0.5, grow) * body_scale;
	float radius = base_radius * (1.0 + lobe_depth * (lobe * 2.0 * uneven - 1.0));
	radius *= 1.0 + max(toward, 0.0) * direction_bias * 0.3;
	radius *= mix(1.0, 0.3 + 0.7 * smoothstep(-0.4, 0.7, toward), fan);
	radius *= 1.0 + lift * dir.y * 0.55 * mix(0.4, 1.0, ease);
	radius += vfx_zigzag(wound * 9.0, seed) * jag * 0.1 * grow * body_scale;
	radius = min(radius, 0.97);
	float unit = max(base_radius, 0.05);

	float edge = (radius - r) / unit;
	if (ring * fade > 0.001) {
		float hollow = radius * ring * smoothstep(0.0, 0.7, fade) * 0.9;
		edge = min(edge, (r - hollow) / unit * 2.0);
	}
	float tear = nature_noise(q * 2.3 + vec2(4.0, 9.0), clock);
	if (noise_kind == 3) {
		// Chunks: the gaps between stones go first, so it crumbles into pieces, not a crack web.
		tear = 1.0 - tear;
	}
	// Slow to start, so the body holds its shape before it goes.
	edge -= fade * fade * fade * 0.75 + fade * fade * erode * tear * 1.2;
	// Below 1 so only the heart of the burst reaches the foam band, even on big heavy hits.
	float tone = clamp(edge * 0.75 * heat, 0.0, 1.0) - cooling * fade * 0.7;

	// --- Shock ring ---------------------------------------------------------------------------
	if (shock > 0.001) {
		float travel = clamp(progress * shock_speed, 0.0, 1.0);
		vec2 sq = p - screen_bias * direction_bias * 0.04;
		sq.y *= 1.0 + shock_flatten * 2.2;
		float ring_radius = mix(0.12, 0.94, 1.0 - pow(1.0 - travel, 2.5));
		float ring_width = shock * 0.055 * (1.0 - travel) * (1.0 - travel);
		float ring_edge = (ring_width - abs(length(sq) - ring_radius)) / unit * 3.0;
		if (travel < 1.0 && ring_edge > edge) {
			edge = ring_edge;
			tone = 0.7;
		}
	}

	// --- Streaks ------------------------------------------------------------------------------
	float bias_angle = atan(screen_bias.y, screen_bias.x);
	float reach = 1.0 - pow(1.0 - min(progress * 2.4, 1.0), 2.0);
	float let_go = smoothstep(0.12, 0.95, progress);
	// Unwinding the sample point bends every straight streak into a spiral arm.
	vec2 sp = p - centre;
	float unwind = swirl * length(sp) * 2.4;
	sp = vec2(sp.x * cos(unwind) + sp.y * sin(unwind), sp.y * cos(unwind) - sp.x * sin(unwind));
	for (int i = 0; i < 16; i++) {
		if (i >= streaks) { break; }
		float fi = float(i) * 7.0 + 30.0;
		float streak_angle = (float(i) + vfx_hash11(fi + seed) * 0.8) / float(streaks) * TAU + seed;
		if (aimed) {
			// A fan pulls the streaks toward the strike.
			float delta = mod(streak_angle - bias_angle + PI, TAU) - PI;
			streak_angle = bias_angle + delta * mix(1.0, 0.45, fan);
		}
		if (vfx_hash11(fi + 3.0 + floor(progress * 9.0) + seed) < flicker * 0.55) { continue; }
		vec2 sd = vec2(cos(streak_angle), sin(streak_angle));
		float u = dot(sp, sd);
		float v = dot(sp, vec2(-sd.y, sd.x));
		v -= vfx_zigzag(u * 11.0 + fi, seed + floor(clock * 30.0) * flicker) * streak_jag * 0.13 * smoothstep(0.0, 0.25, u);
		float full = mix(0.55, 0.98, vfx_hash11(fi + 5.0 + seed)) * streak_length;
		float head = mix(0.16 * body_scale, full, reach);
		float tail = mix(0.1 * body_scale, head, let_go);
		float span = max(head - tail, 0.0001);
		float s = (u - tail) / span;
		if (s <= 0.0 || s >= 1.0) { continue; }
		float width = streak_width * sin(s * PI) * mix(0.6, 1.3, vfx_hash11(fi + 8.0 + seed));
		float streak_edge = (width - abs(v)) / unit * 3.0;
		if (streak_edge > edge) {
			edge = streak_edge;
			tone = mix(0.6, 0.95, s);
		}
	}

	// --- Flecks -------------------------------------------------------------------------------
	for (int i = 0; i < 12; i++) {
		if (i >= flecks) { break; }
		float fi = float(i) + 60.0;
		float fa = vfx_hash11(fi + seed * 5.0) * TAU;
		vec2 fd = vec2(cos(fa), sin(fa));
		float throw_to = mix(0.5, 0.92, vfx_hash11(fi + 1.0 + seed)) * ease * (1.0 + max(dot(fd, screen_bias), 0.0) * direction_bias * 0.25);
		vec2 c = fd * throw_to + vec2(0.0, rise * progress * 0.3 - fleck_gravity * progress * progress * 0.35);
		float size = mix(0.03, 0.06, vfx_hash11(fi + 2.0 + seed)) * fleck_size * (1.0 - fade * 0.9) * step(0.12, progress);
		vec2 fp = p - c;
		float fleck_dist = length(fp);
		if (blocky > 0.001) {
			// A tumbling, lopsided box with one corner knocked off.
			float spin = vfx_hash11(fi + 4.0 + seed) * TAU + progress * (vfx_hash11(fi + 6.0 + seed) - 0.5) * 9.0;
			vec2 rp = vec2(fp.x * cos(spin) + fp.y * sin(spin), fp.y * cos(spin) - fp.x * sin(spin));
			float box = max(max(abs(rp.x), abs(rp.y) * mix(1.0, 1.6, vfx_hash11(fi + 9.0 + seed))), (rp.x + rp.y) * 0.85);
			fleck_dist = mix(fleck_dist, box, blocky);
		}
		float fleck_edge = (size - fleck_dist) / unit * mix(3.0, 1.6, blob);
		if (blob > 0.001) {
			// Smooth union: where a drop nears the body the two bridge and pull into one shape.
			float k = blob * 0.55;
			float h = clamp(0.5 + 0.5 * (fleck_edge - edge) / k, 0.0, 1.0);
			tone = mix(tone, 0.55, h);
			edge = mix(edge, fleck_edge, h) + k * h * (1.0 - h);
		} else if (fleck_edge > edge) {
			edge = fleck_edge;
			tone = 0.5;
		}
	}

	vec2 brush_uv = vec2(angle / TAU * 1.5, r * 2.0);
	vec4 shade = nature_shade(edge, tone, q * (1.6 - 0.5 * ease), brush_uv, fade, clock);

	// --- Impact glint -------------------------------------------------------------------------
	// One hot, flat shape for the first frames: a disc with a four-point flare, shrinking fast.
	float flash_life = clamp(progress / max(flash_time, 0.001), 0.0, 1.0);
	float flash_size = flash_radius * (1.0 - flash_life * 0.6);
	float disc = ink_coverage(length(p) - flash_size * 0.8);
	float flare_reach = max(flash_size * (1.0 + glint * 2.4), 0.001);
	float flare = ink_coverage(sqrt(abs(p.x)) + sqrt(abs(p.y)) - sqrt(flare_reach)) * step(0.001, glint);
	float flash = max(disc, flare) * step(progress, flash_time) * step(0.001, flash_time);

	vec3 color = mix(shade.rgb, band_foam.rgb * emission_boost * 1.25, flash);
	float alpha = max(shade.a, flash);
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = color;
	ALPHA = alpha;
}

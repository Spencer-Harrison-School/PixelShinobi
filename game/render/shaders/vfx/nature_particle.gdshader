shader_type spatial;
// T-126 nature material on GPUParticles3D quads: droplets, embers, shards.
// Each particle is a tiny banded, ink-edged shape. It pops in, shrinks, and cools down the band
// ramp over its life. With align_velocity the quad's long axis follows the particle's travel
// (turn on "align Y" in the process material), so fast particles read as streaks that shorten as
// they slow.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/vfx/nature_material.gdshaderinc"

// 0 droplet (round head, thin tail), 1 ember (diamond), 2 shard (jagged sliver),
// 3 chunk (a tumbling faceted rock), 4 puff (a lumpy cloud that swells as it thins).
uniform int particle_shape : hint_range(0, 4) = 0;
uniform bool align_velocity = true;
// Length of the quad relative to its width at birth, when aligned to velocity.
uniform float stretch : hint_range(1.0, 6.0) = 2.0;
// How far down the band ramp a particle cools over its life.
uniform float cooling : hint_range(0.0, 1.0) = 0.5;
// Share of the life spent growing from nothing to full size.
uniform float pop_in : hint_range(0.0, 0.5) = 0.1;
// Particles blink on and off (embers guttering, static crackling).
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
// Shifts every particle up or down the band ramp.
uniform float tone_bias : hint_range(-0.5, 0.5) = 0.0;

varying float life;
varying float particle_seed;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	particle_seed = float(INSTANCE_ID) * 0.618;
	float size = length(MODEL_MATRIX[0].xyz) * smoothstep(0.0, max(pop_in, 0.0001), life);
	if (particle_shape == 4) {
		size *= mix(0.55, 1.5, 1.0 - (1.0 - life) * (1.0 - life));
	}
	vec3 to_camera = INV_VIEW_MATRIX[2].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	float length_scale = 1.0;
	if (align_velocity) {
		vec3 travel = MODEL_MATRIX[1].xyz;
		vec3 across = cross(travel, to_camera);
		if (dot(travel, travel) > 0.000001 && dot(across, across) > 0.000001) {
			up = normalize(travel);
			side = normalize(across);
			length_scale = 1.0 + (stretch - 1.0) * (1.0 - life * 0.75);
		}
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(side * size, 0.0),
		vec4(up * size * length_scale, 0.0),
		vec4(cross(side, up), 0.0),
		MODEL_MATRIX[3]);
}

void fragment() {
	if (flicker > 0.0 && vfx_hash11(particle_seed + floor(life * 14.0)) < flicker * 0.55) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float edge;
	float facet = 0.0;
	if (particle_shape == 3) {
		float spin = particle_seed * 5.0 + life * (vfx_hash11(particle_seed) - 0.5) * 14.0;
		vec2 rp = vec2(p.x * cos(spin) + p.y * sin(spin), p.y * cos(spin) - p.x * sin(spin));
		float tall = mix(1.0, 1.5, vfx_hash11(particle_seed + 2.0));
		edge = 1.0 - max(max(abs(rp.x) * 1.15, abs(rp.y) * tall * 1.15), max((rp.x + rp.y) * 0.95, (rp.x * 0.4 - rp.y) * 1.05));
		// One lit face and one in shade, split along a fixed ridge.
		facet = step(rp.x * 0.5 + rp.y * 0.2, 0.05) * 0.3 - 0.12;
	} else if (particle_shape == 4) {
		float lump = 0.7 - length(p);
		lump = max(lump, 0.5 - length(p - vec2(-0.42, -0.14)));
		lump = max(lump, 0.46 - length(p - vec2(0.42, -0.1)));
		lump = max(lump, 0.42 - length(p - vec2(0.08, 0.36)));
		edge = lump * 1.6 - nature_noise(p * 0.8 + vec2(particle_seed), 0.0) * life * 0.9;
	} else if (particle_shape == 1) {
		edge = 1.0 - (abs(p.x) + abs(p.y));
	} else if (particle_shape == 2) {
		float bend = vfx_zigzag(p.y * 2.5 + 3.0, particle_seed) * 0.55;
		edge = 1.0 - (abs(p.x + bend) * 2.6 + abs(p.y));
	} else {
		float width = mix(0.3, 1.0, smoothstep(-1.0, 0.35, p.y));
		edge = 1.0 - length(vec2(p.x / width, p.y));
	}
	edge -= life * life;
	// Hot at birth, then down the ramp: the centre keeps the brightest band the longest.
	float heat = mix(0.35, -0.25, life) * (0.4 + cooling);
	float tone = clamp(edge, 0.0, 1.0) * 0.75 + heat + tone_bias + facet;
	vec4 shade = nature_shade(edge, tone, p * 0.5 + vec2(particle_seed), UV, life, life);
	if (shade.a < 0.01) {
		discard;
	}
	ALBEDO = shade.rgb;
	ALPHA = shade.a;
}

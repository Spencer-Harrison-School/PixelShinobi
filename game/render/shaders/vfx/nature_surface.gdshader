shader_type spatial;
// T-126 nature material on a mesh: projectiles, orbs, shells, weapon coats. The silhouette gets
// the ink line and the bands follow how much the surface faces the camera, as the Water Prison
// sphere does. The noise also lifts the surface, so the outline is alive.
// The noise is projected from object space, so it has no UV seam and works on any mesh.
render_mode unshaded, blend_mix, cull_back, shadows_disabled;

#include "res://render/shaders/vfx/nature_material.gdshaderinc"

// The effect's own clock, so Shader Lab pause and speed apply.
uniform float time_sec = 0.0;
// 0: bright toward the silhouette (water, fresnel foam). 1: bright toward the centre (a hot core).
uniform float surface_core : hint_range(0.0, 1.0) = 0.0;
// How much the noise churns the bands across the surface.
uniform float surface_churn : hint_range(0.0, 1.0) = 0.35;
// Noise repeats per metre of mesh.
uniform float surface_tiling = 2.4;
// Facing below this is cut away. Negative keeps the whole mesh.
uniform float rim_cut : hint_range(-0.2, 0.8) = 0.0;
// Surface lift from the noise, in metres at scale 1.
uniform float wave_height = 0.05;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;

varying vec2 noise_uv;

void vertex() {
	// A skewed planar projection: seamless, and different on every side of the mesh.
	noise_uv = (VERTEX.xy + VERTEX.z * vec2(0.37, 0.19)) * surface_tiling;
	VERTEX += NORMAL * wave_height * (nature_noise(noise_uv, time_sec) - 0.5) * 2.0;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = facing - rim_cut;
	// facing^2 is linear in screen area on a sphere, so the bands get even widths.
	float area = facing * facing;
	float tone = mix(1.0 - area, pow(area, 1.5), surface_core);
	tone += (nature_noise(noise_uv + vec2(11.0, 5.0), time_sec * 0.7) - 0.5) * surface_churn;
	vec4 shade = nature_shade(edge, tone, noise_uv, noise_uv * 0.35, 0.0, time_sec);
	ALBEDO = shade.rgb;
	ALPHA = shade.a * alpha_scale;
}

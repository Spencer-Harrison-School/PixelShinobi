#[compute]
#version 450
// T-078: ghost trail. Keeps a history of the player's silhouette, reprojected every frame with
// the motion vectors so old afterimages stay where they were in the world (the background's
// motion is the camera's, so pixel snapping moves them exactly with the room). Only pixels in
// the player mask (the stencil pass) ever feed the history, so enemies, jutsu and the room never
// ghost. The history is ping-ponged (read one, write the other) so neighbours never race.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(rgba16f, set = 0, binding = 1) uniform readonly image2D history_in;
layout(rgba16f, set = 0, binding = 2) uniform writeonly image2D history_out;
layout(rg16f, set = 0, binding = 3) uniform readonly image2D velocity_image;
layout(r8, set = 0, binding = 4) uniform readonly image2D mask_image;

layout(push_constant, std430) uniform Params {
	vec2 size;
	float gain;      // HDR brightness of the afterimages
	float decay;     // share of the trail kept this frame (already scaled for frame time)
	vec4 glow;       // rgb tint, a = feed (0..1: is the player leaving afterimages now?)
	float reset;     // 1 clears the history (first frame, or after being switched back on)
	float bands;     // alpha steps, so the trail fades in hard pixel-art steps
	vec2 pad;
} params;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(params.size);
	if (p.x >= size.x || p.y >= size.y) {
		return;
	}
	vec4 color = imageLoad(color_image, p);
	float mask = imageLoad(mask_image, p).r;
	if (params.reset > 0.5) {
		imageStore(history_out, p, vec4(0.0));
		return;
	}

	// Where was this pixel last frame? Godot's velocity buffer holds (previous - current) in
	// screen UV (checked in the lab: with the other sign the trail runs ahead of the player).
	vec2 uv = (vec2(p) + 0.5) / params.size;
	vec2 prev_uv = uv + imageLoad(velocity_image, p).xy;
	ivec2 prev = ivec2(floor(prev_uv * params.size));
	vec4 history = vec4(0.0);
	if (all(greaterThanEqual(prev, ivec2(0))) && all(lessThan(prev, size))) {
		history = imageLoad(history_in, prev) * params.decay;
	}

	// The player stamps its current brightness into the history while the trail is feeding.
	float lum = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	vec4 stamp = vec4(lum, lum, lum, 1.0) * mask * params.glow.a;
	imageStore(history_out, p, max(history, stamp));

	// Draw the afterimages behind the player (never over the player itself).
	float a = clamp(history.a, 0.0, 1.0) * (1.0 - mask);
	if (params.bands > 0.5) {
		a = floor(a * params.bands + 0.5) / params.bands;
	}
	if (a <= 0.0) {
		return;
	}
	vec3 ghost = params.glow.rgb * (0.35 + 0.65 * clamp(history.r, 0.0, 1.0)) * params.gain;
	color.rgb = mix(color.rgb, max(color.rgb, ghost), a);
	imageStore(color_image, p, color);
}

// T-126 shared procedural noise for attack effects. Everything is a pure function of its inputs:
// no TIME, so the effect's own clock (and Shader Lab pause and speed) decides the motion.
// All results are in 0..1 unless noted.

float vfx_hash11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float vfx_hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 vfx_hash22(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Smooth value noise.
float vfx_value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = vfx_hash21(i);
	float b = vfx_hash21(i + vec2(1.0, 0.0));
	float c = vfx_hash21(i + vec2(0.0, 1.0));
	float d = vfx_hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Three octaves: large, medium and small detail (rendering spec: separate the scales).
float vfx_fbm(vec2 p) {
	float sum = vfx_value(p) * 0.57;
	sum += vfx_value(p * 2.03 + vec2(17.3, 9.1)) * 0.29;
	sum += vfx_value(p * 4.01 + vec2(3.7, 41.9)) * 0.14;
	return sum;
}

// Cellular noise. x = distance to the nearest cell point, y = distance to the second nearest.
// (y - x) is 0 on cell borders: cracks, caustic lines, lightning veins.
vec2 vfx_cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vfx_hash22(i + g) - f);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec2(f1, f2);
}

// Domain warp: pushes p around by a low-frequency field so straight scrolls curl.
vec2 vfx_warp(vec2 p, float amount) {
	return p + (vec2(vfx_value(p * 0.7 + vec2(5.2, 1.3)), vfx_value(p * 0.7 + vec2(1.7, 9.2))) - 0.5) * amount;
}

// Jagged 1D line: straight segments between hashed points. -0.5..0.5. Lightning and torn edges.
float vfx_zigzag(float x, float seed) {
	float k = floor(x);
	return mix(vfx_hash11(k + seed), vfx_hash11(k + 1.0 + seed), fract(x)) - 0.5;
}

// Ordered 4x4 Bayer threshold for stable dithered fades (never re-randomized per frame).
float vfx_bayer4(vec2 pixel) {
	ivec2 q = ivec2(mod(floor(pixel), 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[q.x + q.y * 4] + 0.5) / 16.0;
}

// Small value-noise helpers shared by the island's stylized shaders. No
// textures: everything is computed from world position.

// Integer hash of a lattice point. The input is always a whole number, so it
// is rounded to an int first: a float hash (fract(p * k) ...) gives slightly
// different results for the same corner seen from two neighbouring cells once
// the GPU reorders the arithmetic, which shows up as hard straight seams.
float sn_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)));
	uint h = q.x * 1597334673u ^ q.y * 3812015801u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return float(h) * (1.0 / 4294967295.0);
}

float sn_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = sn_hash(i);
	float b = sn_hash(i + vec2(1.0, 0.0));
	float c = sn_hash(i + vec2(0.0, 1.0));
	float d = sn_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float sn_fbm(vec2 p) {
	float total = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		total += sn_noise(p) * amplitude;
		p = p * 2.07 + vec2(13.7, 7.3);
		amplitude *= 0.5;
	}
	return total;
}

vec3 sn_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

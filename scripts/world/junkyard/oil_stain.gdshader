shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// A dark, slightly glossy oil stain on a flat quad. The shape varies with the
// instance position.

varying vec2 stain_seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	stain_seed = MODEL_MATRIX[3].xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float wobble = noise(p * 2.6 + stain_seed) * 0.55 + noise(p * 6.0 - stain_seed) * 0.2;
	float r = length(p) + wobble - 0.35;
	float core = 1.0 - smoothstep(0.35, 0.75, r);
	ALBEDO = vec3(0.06, 0.05, 0.04);
	ROUGHNESS = 0.3;
	SPECULAR = 0.55;
	ALPHA = core * 0.78;
}

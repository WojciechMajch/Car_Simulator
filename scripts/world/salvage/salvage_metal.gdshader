shader_type spatial;
render_mode cull_disabled;

varying vec3 local_point;
instance uniform float corrosion_seed = 0.0;

float hash_noise(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise_at(vec3 p) {
	vec3 i = floor(p);
	vec3 t = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	float a = mix(hash_noise(i), hash_noise(i + vec3(1, 0, 0)), t.x);
	float b = mix(hash_noise(i + vec3(0, 1, 0)), hash_noise(i + vec3(1, 1, 0)), t.x);
	float c = mix(hash_noise(i + vec3(0, 0, 1)), hash_noise(i + vec3(1, 0, 1)), t.x);
	float d = mix(hash_noise(i + vec3(0, 1, 1)), hash_noise(i + vec3(1, 1, 1)), t.x);
	return mix(mix(a, b, t.y), mix(c, d, t.y), t.z);
}

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 p = local_point + vec3(corrosion_seed, corrosion_seed * 0.47, 0.0);
	float coarse = noise_at(p * 2.8);
	float chips = noise_at(p * 14.0 + vec3(2.4));
	float grain = noise_at(p * 57.0);
	float scratch = smoothstep(0.75, 0.88, noise_at(p * vec3(51.0, 37.0, 3.0)));
	float mask = clamp(COLOR.a, 0.0, 1.0);
	float edge = coarse * 0.72 + chips * 0.22 + scratch * 0.06 + mask * 0.32;
	float eaten = smoothstep(0.53, 0.60, edge);
	vec3 paint = COLOR.rgb * mix(0.50, 0.72, grain);
	vec3 corrosion = mix(vec3(0.077, 0.025, 0.013), vec3(0.40, 0.125, 0.038),
		smoothstep(0.26, 0.78, chips * 0.77 + grain * 0.23));
	ALBEDO = mix(paint, corrosion, eaten * smoothstep(0.0, 0.14, mask));
	ROUGHNESS = 0.96;
	SPECULAR = 0.16;
	METALLIC = 0.015;
}

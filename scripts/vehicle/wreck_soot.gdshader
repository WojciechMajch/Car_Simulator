shader_type spatial;

varying vec3 model_point;

float hash_point(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float soot_noise(vec3 p) {
	vec3 base = floor(p);
	vec3 t = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	float a = mix(hash_point(base), hash_point(base + vec3(1, 0, 0)), t.x);
	float b = mix(hash_point(base + vec3(0, 1, 0)), hash_point(base + vec3(1, 1, 0)), t.x);
	float c = mix(hash_point(base + vec3(0, 0, 1)), hash_point(base + vec3(1, 0, 1)), t.x);
	float d = mix(hash_point(base + vec3(0, 1, 1)), hash_point(base + vec3(1, 1, 1)), t.x);
	return mix(mix(a, b, t.y), mix(c, d, t.y), t.z);
}

void vertex() {
	model_point = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	float blister = soot_noise(model_point * 9.0);
	float mottling = soot_noise(model_point * 2.7 + vec3(0.0, 0.0, 2.0));
	float oxidized = smoothstep(0.52, 0.86, 0.58 * mottling + 0.42 * blister);
	ALBEDO = mix(vec3(0.033, 0.030, 0.028), vec3(0.145, 0.077, 0.039), oxidized * 0.72);
	ROUGHNESS = mix(0.94, 0.68, oxidized);
	METALLIC = oxidized * 0.25;
}

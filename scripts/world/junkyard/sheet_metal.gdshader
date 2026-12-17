shader_type spatial;
render_mode cull_disabled;
// Painted sheet metal for the junkyard dressing: vertex colour is the paint,
// its alpha how rusty it is. Rust runs down in streaks and gathers near the
// ground.

uniform vec3 rust_light : source_color = vec3(0.55, 0.27, 0.13);
uniform vec3 rust_dark : source_color = vec3(0.24, 0.11, 0.06);

varying vec3 local_point;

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
	local_point = VERTEX;
}

void fragment() {
	vec3 p = local_point;
	float across = p.x + p.z;
	float streaks = noise(vec2(across * 4.5, p.y * 0.6)) * 0.65 + noise(vec2(across * 11.0, p.y * 1.6)) * 0.35;
	float low = 1.0 - smoothstep(0.2, 2.6, p.y);
	float amount = clamp(COLOR.a, 0.0, 1.0);
	float rust = smoothstep(0.62, 0.8, streaks * 0.75 + amount * 0.45 + low * amount * 0.35);
	float grain = noise(vec2(across * 19.0, p.y * 19.0));
	vec3 paint = COLOR.rgb * mix(0.62, 0.72, grain);
	vec3 corrosion = mix(rust_dark, rust_light, noise(vec2(across * 4.0, p.y * 4.0)));
	ALBEDO = mix(paint, corrosion, rust);
	ROUGHNESS = mix(0.62, 0.95, rust);
	METALLIC = mix(0.25, 0.0, rust);
	SPECULAR = 0.35;
}

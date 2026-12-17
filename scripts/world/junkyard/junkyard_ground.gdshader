shader_type spatial;
// Junkyard floor: the model's dark asphalt becomes packed dirt with gravel,
// painted lines and the red zone keep their colour (worn a little).

uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 dirt_light : source_color = vec3(0.72, 0.55, 0.39);
uniform vec3 dirt_dark : source_color = vec3(0.55, 0.4, 0.27);
uniform vec3 gravel : source_color = vec3(0.78, 0.7, 0.58);
uniform vec3 paint : source_color = vec3(0.9, 0.85, 0.74);
uniform float seed = 0.0;

varying vec3 local_point;
varying float facing_up;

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
	facing_up = NORMAL.y;
}

void fragment() {
	vec3 base = texture(base_texture, UV).rgb;
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	float red = base.r - max(base.g, base.b);
	float floor_face = step(0.6, facing_up);
	vec2 p = local_point.xz + vec2(seed * 13.1, seed * 7.7);
	float patches = noise(p * 0.07) * 0.6 + noise(p * 0.29) * 0.4;
	float grain = noise(p * 23.0) * 0.5 + noise(p * 2.1) * 0.5;
	float pebbles = smoothstep(0.72, 0.86, noise(p * 11.0 + 3.1)) * 0.6;
	float tracks = smoothstep(0.62, 0.9, noise(vec2(p.x * 0.9, p.y * 0.08)));
	vec3 dirt = mix(dirt_dark, dirt_light, smoothstep(0.2, 0.8, patches));
	dirt *= mix(0.92, 1.04, grain) * mix(1.0, 0.86, tracks);
	dirt = mix(dirt, gravel * mix(0.85, 1.0, grain), pebbles * 0.5);
	float asphalt = floor_face * (1.0 - smoothstep(0.1, 0.2, lum)) * (1.0 - step(0.12, red));
	float lines = floor_face * smoothstep(0.25, 0.35, lum) * (1.0 - step(0.12, red));
	vec3 color = mix(base, dirt, asphalt);
	color = mix(color, mix(paint, dirt, 0.4 * noise(p * 1.6) + 0.2 * pebbles), lines);
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.04;
}

shader_type spatial;
// Junkyard floor in the low-poly look (docs/ART_STYLE.md): the model's layout
// texture only says where the paint (red zone, bay lines) is; the dirt is
// drawn as 3 m triangles of palette sand tones, and the paint is snapped to
// the nearest palette colour. No grain, no photo detail.

uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D palette : source_color, filter_nearest;
uniform float seed = 0.0;
uniform float cell = 3.0;

varying vec3 local_point;
varying float facing_up;

const int SAND = 1;
const int SAND_WARM = 2;
const int SAND_SHADOW = 3;

vec3 pal(int index) {
	return texelFetch(palette, ivec2((index % 8) * 16 + 8, (index / 8) * 16 + 8), 0).rgb;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 nearest_palette(vec3 color) {
	vec3 best_color = color;
	float best = 1e9;
	for (int i = 0; i < 32; i++) {
		vec3 d = pal(i) - color;
		float distance = dot(d, d);
		if (distance < best) {
			best = distance;
			best_color = pal(i);
		}
	}
	return best_color;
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
	// Which triangle of a cell x cell grid (split on the diagonal) this is.
	vec2 p = local_point.xz / cell + vec2(seed * 13.1, seed * 7.7);
	vec2 square = floor(p);
	float upper = step(1.0, fract(p.x) + fract(p.y));
	float pick = hash(square * 1.7 + upper * 0.37);
	vec3 dirt = pal(pick < 0.7 ? SAND_WARM : (pick < 0.9 ? SAND : SAND_SHADOW));
	dirt *= 1.0 + (hash(square + upper + 9.0) - 0.5) * 0.06;
	float asphalt = floor_face * (1.0 - smoothstep(0.1, 0.2, lum)) * (1.0 - step(0.12, red));
	ALBEDO = mix(nearest_palette(base), dirt, step(0.5, asphalt));
	ROUGHNESS = 0.95;
	SPECULAR = 0.04;
}

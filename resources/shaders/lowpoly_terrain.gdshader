shader_type spatial;
render_mode cull_disabled;
// Low-poly terrain (docs/ART_STYLE.md): every triangle is flat-shaded and gets
// one palette colour. The vertex colour from IslandHeightfield (zone, rock,
// salt) picks the nearest ground colour of the palette; steep faces become
// rock in horizontal bands by the face's height; a few faces step one tone
// lighter or darker so the ground reads as facets. Dry lakes (vertex alpha
// below 1) are pale salt and wet sand.

uniform sampler2D palette : source_color, filter_nearest;
uniform float face_variation : hint_range(0.0, 0.2) = 0.04;
uniform float alt_tone_share : hint_range(0.0, 1.0) = 0.22;
uniform float rock_slope : hint_range(0.0, 1.0) = 0.3;
uniform float cliff_slope : hint_range(0.0, 1.0) = 0.62;
uniform float band_height = 14.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform float specular_value : hint_range(0.0, 1.0) = 0.12;

varying vec3 world_pos;
varying flat vec3 face_seed;
varying flat vec4 face_color;
// Ground normal at the provoking vertex: one value per face, so colour
// choices never flicker between pixels.
varying flat vec3 face_normal;

// ArtPalette indices.
const int SAND_LIGHT = 0;
const int SAND = 1;
const int SAND_WARM = 2;
const int SAND_SHADOW = 3;
const int MESA_LIGHT = 4;
const int MESA = 5;
const int ROCK_RED = 6;
const int ROCK_DARK = 7;
const int BEACH_WET = 15;
const int DRY_GRASS = 16;

vec3 pal(int index) {
	return texelFetch(palette, ivec2((index % 8) * 16 + 8, (index / 8) * 16 + 8), 0).rgb;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Nearest ground colour of the palette, and the tone a few faces swap to.
void ground_tone(vec3 color, out int nearest, out int alternative) {
	int ground[8] = int[](SAND_LIGHT, SAND, SAND_WARM, SAND_SHADOW, MESA_LIGHT, MESA, BEACH_WET, DRY_GRASS);
	int swap[8] = int[](SAND, SAND_LIGHT, SAND, SAND_WARM, MESA_LIGHT, MESA_LIGHT, SAND_LIGHT, SAND);
	float best = 1e9;
	nearest = SAND;
	alternative = SAND_LIGHT;
	for (int i = 0; i < 8; i++) {
		vec3 d = pal(ground[i]) - color;
		float distance = dot(d, d);
		if (distance < best) {
			best = distance;
			nearest = ground[i];
			alternative = swap[i];
		}
	}
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face_seed = world_pos;
	face_color = COLOR;
	face_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// View-space derivatives: small numbers, so no speckle on far faces.
	vec3 view_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(view_normal, 0.0)).xyz);
	if (n.y < 0.0) {
		n = -n;
		view_normal = -view_normal;
	}
	NORMAL = view_normal;
	float slope = 1.0 - face_normal.y;
	float h = hash13(floor(face_seed * 2.0));

	int nearest;
	int alternative;
	ground_tone(srgb_to_linear(face_color.rgb), nearest, alternative);
	vec3 albedo = pal(h < alt_tone_share ? alternative : nearest);

	if (slope > rock_slope) {
		// Rock bands: one colour per band of face height.
		float band = floor(face_seed.y / band_height);
		float pick = hash13(vec3(band, 7.0, 3.0));
		int rock = pick < 0.5 ? MESA : (pick < 0.8 ? MESA_LIGHT : (pick < 0.92 ? SAND_WARM : ROCK_RED));
		if (slope > cliff_slope && h < 0.3) {
			rock = ROCK_DARK;
		}
		albedo = pal(rock);
	}

	float pan = 1.0 - face_color.a;
	if (pan > 0.3) {
		albedo = pal(h < 0.35 ? BEACH_WET : SAND_LIGHT);
	}

	ALBEDO = albedo * (1.0 + (h - 0.5) * 2.0 * face_variation);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

shader_type spatial;
render_mode cull_disabled;
// Low-poly terrain (docs/ART_STYLE.md): every triangle is flat-shaded and gets
// one palette colour. The vertex colour from IslandHeightfield (zone, rock,
// salt) picks the nearest ground colour of the palette; a few faces step one
// tone lighter or darker so the ground reads as facets. Steep ground is rock:
// one tone per mountain facet (IslandHeightfield.facet_stride cells), so the
// big planes read whole. Dry lakes (vertex alpha below 1) are salt and wet sand.
//
// The triangle a pixel lies in is found from its position on the height-field
// grid (same diagonal as the meshes), not from a flat varying: indexed meshes
// share the provoking vertex between the two triangles of a quad, which drew
// squares instead of triangles.

uniform sampler2D palette : source_color, filter_nearest;
uniform float face_variation : hint_range(0.0, 0.2) = 0.04;
uniform float alt_tone_share : hint_range(0.0, 1.0) = 0.22;
uniform float rock_slope : hint_range(0.0, 1.0) = 0.3;
uniform float cliff_slope : hint_range(0.0, 1.0) = 0.75;
// Height-field grid: corner of the map, cell size, mountain facet size in cells.
uniform vec2 grid_origin = vec2(-4000.0, -2500.0);
uniform float cell_size = 12.5;
uniform float facet_cells = 3.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform float specular_value : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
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
	// Few ground tones, so the floor reads as one clean surface.
	int ground[8] = int[](SAND_LIGHT, SAND, SAND_WARM, SAND_WARM, SAND_WARM, SAND_WARM, SAND_LIGHT, SAND);
	int swap[8] = int[](SAND, SAND_LIGHT, SAND, SAND, SAND, SAND, SAND, SAND_LIGHT);
	float best = 1e9;
	nearest = SAND;
	alternative = SAND_LIGHT;
	int match_by[8] = int[](SAND_LIGHT, SAND, SAND_WARM, SAND_SHADOW, MESA_LIGHT, MESA, BEACH_WET, DRY_GRASS);
	for (int i = 0; i < 8; i++) {
		vec3 d = pal(match_by[i]) - color;
		float distance = dot(d, d);
		if (distance < best) {
			best = distance;
			nearest = ground[i];
			alternative = swap[i];
		}
	}
}

void vertex() {
	// Match the streamer's horizontal distance to the chunk centre. Only
	// streamed terrain carries a parent height delta and switch distance.
	if (UV.y > 0.0) {
		float range_m = distance(CAMERA_POSITION_WORLD.xz, MODEL_MATRIX[3].xz);
		VERTEX.y += UV.x * smoothstep(UV.y - 180.0, UV.y, range_m);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	// The drawn face's own slope: the same for every pixel of a facet plane.
	float slope = 1.0 - n.y;
	// Fine triangle and mountain facet under this pixel: (cell, upper half).
	vec2 grid = (world_pos.xz - grid_origin) / cell_size;
	vec2 cell = floor(grid);
	vec3 face_id = vec3(cell, step(1.0, fract(grid.x) + fract(grid.y)));
	vec2 coarse = grid / facet_cells;
	vec3 facet_id = vec3(floor(coarse), step(1.0, fract(coarse.x) + fract(coarse.y)));
	float h = hash13(face_id + 0.37);
	float facet = hash13(facet_id + 11.3);

	int nearest;
	int alternative;
	ground_tone(srgb_to_linear(face_color.rgb), nearest, alternative);
	vec3 albedo = pal(h < alt_tone_share ? alternative : nearest);

	// Rock is one colour; the facets read through the light alone, as in the
	// references. Only cliffs are a step darker.
	if (slope > rock_slope + (facet - 0.5) * 0.12) {
		albedo = pal(slope > cliff_slope ? ROCK_RED : MESA);
		h = facet;
	}

	float pan = 1.0 - face_color.a;
	if (pan > 0.3) {
		albedo = pal(h < 0.35 ? BEACH_WET : SAND_LIGHT);
	}

	ALBEDO = albedo * (1.0 + (h - 0.5) * 2.0 * face_variation);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

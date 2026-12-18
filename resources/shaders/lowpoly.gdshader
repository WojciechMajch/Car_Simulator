shader_type spatial;
render_mode cull_disabled;
// The shared low-poly look (docs/ART_STYLE.md): one flat normal per triangle,
// the colour from the vertex colour or from the palette texture by UV, and a
// small brightness change per face so large flat areas still read as facets.
//
// snap_to_palette moves every vertex colour (times tint) to the nearest of the
// 32 palette colours, so older procedural meshes with free colours land on
// the palette too. Rust is never a texture: with rust_from_alpha, vertex alpha
// is the share of faces painted in rust colours. Vegetation can sway in the
// wind (sway_strength > 0).

uniform sampler2D palette : source_color, filter_nearest;
// Off: vertex colour (procedural meshes). On: palette cell under UV (Blender
// models UV-mapped onto resources/art/palette.png).
uniform bool use_palette = false;
uniform bool snap_to_palette = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float face_variation : hint_range(0.0, 0.2) = 0.05;
uniform bool rust_from_alpha = false;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.2;
// Wind sway for vegetation, growing with height above the instance origin.
uniform float sway_strength : hint_range(0.0, 0.2) = 0.0;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.1;
uniform vec2 wind_direction = vec2(0.8, 0.6);

// Same value on all three corners of a triangle: the face's seed and colour.
varying flat vec3 face_seed;
varying flat vec4 face_color;

const int RUST_LIGHT = 20;
const int RUST = 21;
const int RUST_DARK = 22;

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

vec3 nearest_palette(vec3 color) {
	vec3 best_color = color;
	float best = 1e9;
	for (int i = 0; i < 32; i++) {
		vec3 candidate = pal(i);
		// Weighted towards green and red, roughly as the eye sees.
		vec3 d = (candidate - color) * vec3(0.9, 1.2, 0.6);
		float distance = dot(d, d);
		if (distance < best) {
			best = distance;
			best_color = candidate;
		}
	}
	return best_color;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway_strength > 0.0) {
		vec3 origin = MODEL_MATRIX[3].xyz;
		float height = max(world.y - origin.y, 0.0);
		vec2 dir = normalize(wind_direction);
		float phase = TIME * sway_speed + dot(origin.xz, dir) * 0.045;
		float sway = sin(phase) * 0.7 + sin(phase * 2.3 + origin.x) * 0.3;
		vec2 push = dir * sway * sway_strength * height * height * 0.15;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(push.x, 0.0, push.y, 0.0)).xyz;
	}
	// World position: copies of one mesh rust on different faces.
	face_seed = world;
	vec3 color = srgb_to_linear(COLOR.rgb) * tint.rgb;
	face_color = vec4(snap_to_palette ? nearest_palette(color) : color, COLOR.a);
}

void fragment() {
	vec3 flat_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = FRONT_FACING ? flat_normal : -flat_normal;

	vec3 albedo = use_palette ? texture(palette, UV).rgb : face_color.rgb;
	float h = hash13(floor(face_seed * 4.0));
	// Rust in patches about a metre wide, so corrugated sheets do not stripe.
	vec3 patch = floor(face_seed * 0.9);
	if (rust_from_alpha && hash13(patch + 5.0) < face_color.a) {
		float pick = hash13(patch.zxy + 1.0);
		albedo = pal(pick < 0.45 ? RUST : (pick < 0.8 ? RUST_LIGHT : RUST_DARK));
	}
	albedo *= 1.0 + (h - 0.5) * 2.0 * face_variation;
	ALBEDO = albedo;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

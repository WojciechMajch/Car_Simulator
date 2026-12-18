shader_type spatial;
render_mode cull_disabled;
// The shared low-poly look (docs/ART_STYLE.md): one flat normal per triangle,
// the colour from the vertex colour or from the palette texture by UV, and a
// small brightness change per face so large flat areas still read as facets.
// Rust is never a texture: with rust_from_alpha, vertex alpha is the share of
// faces painted in rust colours.

uniform sampler2D palette : source_color, filter_nearest;
// Off: vertex colour (procedural meshes). On: palette cell under UV (Blender
// models UV-mapped onto resources/art/palette.png).
uniform bool use_palette = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float face_variation : hint_range(0.0, 0.2) = 0.05;
uniform bool rust_from_alpha = false;
uniform vec4 rust_light : source_color = vec4(0.753, 0.427, 0.243, 1.0);
uniform vec4 rust_dark : source_color = vec4(0.561, 0.298, 0.192, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.2;

// Same value on all three corners of a triangle: the face's seed.
varying flat vec3 face_seed;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	face_seed = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 flat_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = FRONT_FACING ? flat_normal : -flat_normal;

	vec3 albedo = use_palette ? texture(palette, UV).rgb : srgb_to_linear(COLOR.rgb);
	float h = hash13(floor(face_seed * 4.0));
	if (rust_from_alpha && h < COLOR.a) {
		albedo = mix(rust_dark.rgb, rust_light.rgb, hash13(face_seed.zxy));
	}
	albedo *= 1.0 + (h - 0.5) * 2.0 * face_variation;
	ALBEDO = albedo * tint.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

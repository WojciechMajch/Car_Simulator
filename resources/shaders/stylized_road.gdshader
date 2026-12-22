// Stylized road surface. The ribbons carry UV.x across the road (0 = left edge,
// 1 = right edge) and UV.y in metres along it, and the terrain colour under each
// vertex as COLOR (sRGB). The surface varies gently along its length and its
// edges fade into that terrain colour, so a road sits in the ground instead of
// lying on it like a strip of tape.
shader_type spatial;
render_mode cull_disabled;

#include "res://resources/shaders/stylized_noise.gdshaderinc"
#include "res://resources/shaders/cloud_shadows.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.2, 0.2, 0.23);
uniform vec3 alt_color : source_color = vec3(0.25, 0.24, 0.26);
// Large patches along the road (repairs, damp, gravel spread).
uniform float patch_scale = 0.035;
uniform float patch_strength : hint_range(0.0, 1.0) = 0.5;
// Streaks running along the driving direction.
uniform float streak_strength : hint_range(0.0, 0.5) = 0.06;
// Width of the edge fade, as a fraction of the road width per side.
uniform float edge_width : hint_range(0.0, 0.5) = 0.12;
// How far the edge turns into the ground colour (1 = fully).
uniform float edge_blend : hint_range(0.0, 1.0) = 0.85;
// Ragged edge: how much the noise moves the fade in and out.
uniform float edge_noise : hint_range(0.0, 0.5) = 0.08;
// Lighter dusty band in the middle of the lane (wheels keep the tracks dark).
uniform float centre_dust : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dust_color : source_color = vec3(0.72, 0.62, 0.48);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float specular_value : hint_range(0.0, 1.0) = 0.0;

uniform float slab_length = 0.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = UV.x;
	float along = UV.y;

	float patches = smoothstep(0.35, 0.75, sn_fbm(world_pos.xz * patch_scale));
	vec3 color = mix(base_color, alt_color, patches * patch_strength);

	float streak = sn_noise(vec2(across * 24.0, along * 0.08)) - 0.5;
	color *= 1.0 + streak * 2.0 * streak_strength;

	float centre = 1.0 - smoothstep(0.0, 0.22, abs(across - 0.5));
	color = mix(color, dust_color, centre * centre_dust * (0.6 + 0.4 * sn_noise(world_pos.xz * 0.2)));

	float ragged = (sn_noise(vec2(along * 0.35, across * 3.0)) - 0.5) * 2.0 * edge_noise;
	float edge_distance = min(across, 1.0 - across) + ragged;
	float edge = 1.0 - smoothstep(0.0, max(edge_width, 0.001), edge_distance);
	vec3 ground = sn_srgb_to_linear(COLOR.rgb);
	color = mix(color, ground, edge * edge_blend);

	if (slab_length > 0.0) {
		vec2 joints = vec2(across * 4.0, along / slab_length);
		vec2 gap = abs(fract(joints + 0.5) - 0.5);
		vec2 aa = max(fwidth(joints), vec2(0.001));
		vec2 seam = 1.0 - smoothstep(vec2(0.003), vec2(0.003) + aa, gap);
		color *= 1.0 - 0.32 * max(seam.x, seam.y) * (1.0 - smoothstep(35.0, 85.0, length(VERTEX)));
	}

	ALBEDO = apply_cloud_shadow(color, world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

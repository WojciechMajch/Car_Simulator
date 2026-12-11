// Trees, bushes, shrubs and cacti of the island scatter (MultiMesh).
//
// Colour: the mesh's vertex colours (sRGB) times the instance colour, lit with a
// soft two-band toon response like the props.
// Wind: each instance sways around its own base, more the higher a vertex is,
// with a phase from its position so a stand of trees moves in slow waves rather
// than in step. Rocks and props do not use this material, so they stay still.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "res://resources/shaders/stylized_noise.gdshaderinc"
#include "res://resources/shaders/cloud_shadows.gdshaderinc"

varying vec3 world_pos;

uniform float sway_strength : hint_range(0.0, 0.2) = 0.035;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.1;
uniform vec2 wind_direction = vec2(0.8, 0.6);
// Extra leaf flutter on top of the sway, in metres.
uniform float flutter : hint_range(0.0, 0.2) = 0.03;
// Width of the soft band between lit and shadowed faces.
uniform float toon_softness : hint_range(0.01, 1.0) = 0.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float height = max(VERTEX.y - origin.y, 0.0);
	vec2 dir = normalize(wind_direction);
	float phase = TIME * sway_speed + dot(origin.xz, dir) * 0.045;
	float gust = 0.6 + 0.4 * sn_noise(origin.xz * 0.01 + dir * TIME * 0.15);
	float sway = sin(phase) * 0.7 + sin(phase * 2.3 + origin.x) * 0.3;
	VERTEX.xz += dir * sway * gust * sway_strength * height * height * 0.15;
	float leaf = sin(TIME * 4.0 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * flutter * smoothstep(0.5, 2.5, height);
	VERTEX.xz += vec2(leaf, -leaf * 0.6);
	world_pos = VERTEX;
}

void fragment() {
	ALBEDO = apply_cloud_shadow(sn_srgb_to_linear(COLOR.rgb), world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.2;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float band = smoothstep(-toon_softness * 0.3, toon_softness, facing);
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}

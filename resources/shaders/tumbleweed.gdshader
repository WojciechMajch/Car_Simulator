// Tumbleweeds rolling slowly with the wind (MultiMesh, purely visual).
//
// Each instance stands in the middle of a straight, flat stretch of
// `path_length` metres along the wind (the scatter checks that the stretch is
// level and off the roads). The shader rolls the ball along that stretch,
// spinning it to match the distance covered and hopping now and then, then
// shrinks it away at the far end and lets it grow in again at the start.
// The mesh is a 1 m ball centred 0.5 m above its origin.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "res://resources/shaders/stylized_noise.gdshaderinc"
#include "res://resources/shaders/cloud_shadows.gdshaderinc"

uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float roll_speed = 1.4;
uniform float path_length = 26.0;
uniform float hop_height = 0.35;
uniform float toon_softness : hint_range(0.01, 1.0) = 0.35;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

varying vec3 world_pos;

vec3 rotate_about(vec3 v, vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float scale = length(MODEL_MATRIX[0].xyz);
	float radius = 0.5 * scale;
	vec3 dir = normalize(vec3(wind_direction.x, 0.0, wind_direction.y));
	vec3 axis = normalize(cross(vec3(0.0, 1.0, 0.0), dir));

	float seed = sn_hash(origin.xz);
	float speed = roll_speed * (0.75 + 0.5 * seed);
	float travelled = mod(TIME * speed + seed * path_length, path_length);
	float grow = smoothstep(0.0, 2.5, travelled) * (1.0 - smoothstep(path_length - 2.5, path_length, travelled));
	float hop = pow(abs(sin(travelled * 0.9 + seed * 6.0)), 6.0) * hop_height * scale;

	vec3 center = origin + vec3(0.0, radius, 0.0);
	vec3 rel = rotate_about(VERTEX - center, axis, travelled / max(radius, 0.05));
	NORMAL = rotate_about(NORMAL, axis, travelled / max(radius, 0.05));
	vec3 moved_center = center + dir * (travelled - path_length * 0.5) + vec3(0.0, hop - radius * (1.0 - grow), 0.0);
	VERTEX = moved_center + rel * grow;
	world_pos = VERTEX;
}

void fragment() {
	ALBEDO = apply_cloud_shadow(sn_srgb_to_linear(COLOR.rgb), world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float band = smoothstep(-toon_softness * 0.3, toon_softness, facing);
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}

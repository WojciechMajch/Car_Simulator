// Stylized grass tufts for the island scatter (MultiMesh).
//
// Wind: each blade bends along the wind direction, weighted by UV.y squared so
// the root stays put and the tip moves most. The phase comes from the instance
// position, so neighbouring tufts move together in slow waves.
// Colour: a gradient from a dark root to a light tip, multiplied by the
// instance colour (the zone tint, sRGB).
// Distance: a tuft shrinks to nothing over the last stretch of its layer's
// visibility range, so the grass edge recedes instead of popping.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

#include "res://resources/shaders/stylized_noise.gdshaderinc"
#include "res://resources/shaders/cloud_shadows.gdshaderinc"

varying vec3 world_pos;

uniform vec3 root_color : source_color = vec3(0.42, 0.4, 0.3);
uniform vec3 tip_color : source_color = vec3(1.0, 0.97, 0.8);
uniform float wind_strength : hint_range(0.0, 1.0) = 0.22;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.3;
uniform float wind_wave_scale = 0.06;
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float gust_strength : hint_range(0.0, 1.0) = 0.5;
uniform float fade_start = 95.0;
uniform float fade_end = 130.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float distance_to_camera = distance(origin, CAMERA_POSITION_WORLD);
	float size = 1.0 - smoothstep(fade_start, fade_end, distance_to_camera);
	VERTEX = origin + (VERTEX - origin) * size;

	vec2 dir = normalize(wind_direction);
	float phase = TIME * wind_speed + dot(origin.xz, dir) * wind_wave_scale;
	float wave = sin(phase) * 0.5 + 0.5;
	float gust = sn_noise(origin.xz * 0.02 + dir * TIME * 0.25) * gust_strength;
	float flutter = sin(TIME * wind_speed * 3.7 + origin.x * 1.3 + origin.z * 0.7) * 0.15;
	float bend = UV.y * UV.y * wind_strength * size * (wave + gust + flutter);
	VERTEX.xz += dir * bend;
	VERTEX.y -= bend * 0.25;
	NORMAL = vec3(0.0, 1.0, 0.0);
	world_pos = VERTEX;
}

void fragment() {
	vec3 tint = sn_srgb_to_linear(COLOR.rgb);
	vec3 gradient = mix(root_color, tip_color, smoothstep(0.0, 1.0, UV.y));
	ALBEDO = apply_cloud_shadow(gradient * tint, world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = 0.15;
	// The root sits in the tuft's own shade; this darkens only ambient light.
	AO = mix(0.55, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.0;
}

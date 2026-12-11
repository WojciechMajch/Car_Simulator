// Stylized water for the island's lagoons.
//
// Colour runs from turquoise in the shallows to dark blue in the deep, from the
// water's thickness along the view ray (scene depth behind the surface minus the
// surface depth). A bright, slightly broken foam line sits where the water meets
// the ground, and gentle moving ripples are drawn as normal waves.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

#include "res://resources/shaders/stylized_noise.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

uniform vec3 shallow_color : source_color = vec3(0.3, 0.86, 0.82);
uniform vec3 deep_color : source_color = vec3(0.04, 0.2, 0.46);
// Water thickness, in metres, at which the deep colour is reached.
uniform float depth_range = 3.5;
uniform float shallow_alpha : hint_range(0.0, 1.0) = 0.72;
uniform float deep_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec3 foam_color : source_color = vec3(0.97, 0.98, 1.0);
// Width of the shore foam, in metres of water thickness.
uniform float foam_width = 0.7;
uniform float foam_speed = 0.6;
uniform float wave_strength : hint_range(0.0, 1.0) = 0.25;
uniform float wave_scale = 0.18;
uniform float wave_speed = 0.8;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.22;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	behind.xyz /= behind.w;
	float thickness = max(0.0, VERTEX.z - behind.z);

	float deep = smoothstep(0.0, depth_range, thickness);
	vec3 color = mix(shallow_color, deep_color, deep);

	// Ripples: two crossing wave trains, tilted into the normal.
	vec2 p = world_pos.xz * wave_scale;
	float t = TIME * wave_speed;
	vec2 slope = vec2(
		cos(p.x * 1.0 + p.y * 0.6 + t) + 0.6 * cos(p.x * -0.7 + p.y * 1.3 + t * 1.3),
		0.6 * cos(p.x * 1.0 + p.y * 0.6 + t) + 1.3 * 0.6 * cos(p.x * -0.7 + p.y * 1.3 + t * 1.3)
	);
	slope += (vec2(sn_noise(p * 2.0 + t * 0.3), sn_noise(p * 2.0 - t * 0.3 + 17.0)) - 0.5) * 0.6;
	vec3 world_normal = normalize(vec3(-slope.x * wave_strength * 0.25, 1.0, -slope.y * wave_strength * 0.25));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	// Shore foam, broken up by noise and pulsing gently toward the shore.
	float breakup = sn_noise(world_pos.xz * 0.6 + vec2(TIME * 0.2, 0.0));
	float band = 0.5 + 0.5 * sin(thickness * 6.0 - TIME * foam_speed * 3.0);
	float foam = 1.0 - smoothstep(foam_width * 0.4, foam_width * (0.8 + 0.4 * breakup), thickness);
	foam = max(foam, (1.0 - smoothstep(0.0, foam_width * 1.8, thickness)) * step(0.72, band) * step(0.45, breakup));

	ALBEDO = mix(color, foam_color, foam);
	ALPHA = mix(mix(shallow_alpha, deep_alpha, deep), 1.0, foam);
	ROUGHNESS = mix(roughness_value, 0.8, foam);
	SPECULAR = 0.5;
}

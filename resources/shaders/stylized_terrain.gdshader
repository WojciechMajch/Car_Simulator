// Stylized terrain: the zone and rock colours come in as vertex colours (sRGB)
// from IslandHeightfield; this adds large soft colour patches and a fine grain
// that fades out with distance, so the ground is never one flat colour but
// also never looks like a photo texture.
shader_type spatial;
render_mode cull_disabled;

#include "res://resources/shaders/stylized_noise.gdshaderinc"
#include "res://resources/shaders/cloud_shadows.gdshaderinc"

// Brightness swing of the large patches.
uniform float patch_strength : hint_range(0.0, 0.5) = 0.12;
uniform float patch_scale = 0.006;
// Warm/cool hue drift across the patches.
uniform vec3 warm_tint : source_color = vec3(1.0, 0.92, 0.8);
uniform vec3 cool_tint : source_color = vec3(0.86, 0.9, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.25;
// Fine grain near the camera.
uniform float grain_strength : hint_range(0.0, 0.5) = 0.07;
uniform float grain_scale = 0.9;
uniform float grain_fade_distance = 120.0;
// Steep faces get slightly darker, so slopes read even in flat light.
uniform float slope_darken : hint_range(0.0, 1.0) = 0.18;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;
uniform float specular_value : hint_range(0.0, 1.0) = 0.15;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = sn_srgb_to_linear(COLOR.rgb);

	float large = sn_fbm(world_pos.xz * patch_scale);
	base *= 1.0 + (large - 0.5) * 2.0 * patch_strength;
	vec3 tint = mix(cool_tint, warm_tint, smoothstep(0.3, 0.7, sn_noise(world_pos.xz * patch_scale * 0.5 + 31.0)));
	base *= mix(vec3(1.0), tint, tint_strength);

	float distance_to_camera = length(world_pos - CAMERA_POSITION_WORLD);
	float grain = sn_noise(world_pos.xz * grain_scale) * 0.6 + sn_noise(world_pos.xz * grain_scale * 3.1) * 0.4;
	float grain_fade = 1.0 - smoothstep(grain_fade_distance * 0.5, grain_fade_distance, distance_to_camera);
	base *= 1.0 + (grain - 0.5) * 2.0 * grain_strength * grain_fade;

	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	base *= 1.0 - smoothstep(0.15, 0.7, slope) * slope_darken;

	ALBEDO = apply_cloud_shadow(base, world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

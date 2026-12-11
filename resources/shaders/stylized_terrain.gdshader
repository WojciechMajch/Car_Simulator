// Stylized terrain: the zone and rock colours come in as vertex colours (sRGB)
// from IslandHeightfield; this adds large soft colour patches and a fine grain
// that fades out with distance, so the ground is never one flat colour but
// also never looks like a photo texture.
//
// Steep rock shows horizontal strata: bands of cream, terracotta, deep red and
// ochre stone a few metres thick, with darker seams between them. The dry lake
// pans (vertex alpha below 1) get a polygonal crack pattern.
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
// Rock strata on steep faces.
uniform float strata_strength : hint_range(0.0, 1.0) = 0.75;
uniform float strata_thickness = 3.2;
uniform vec3 strata_cream : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 strata_terracotta : source_color = vec3(0.95, 0.72, 0.6);
uniform vec3 strata_red : source_color = vec3(0.8, 0.56, 0.48);
uniform vec3 strata_ochre : source_color = vec3(1.0, 0.86, 0.62);
// Dry lake cracks.
uniform float crack_scale = 2.4;
uniform float crack_width : hint_range(0.0, 0.3) = 0.06;
uniform vec3 crack_color : source_color = vec3(0.55, 0.45, 0.36);
uniform float crack_fade_distance = 160.0;

varying vec3 world_pos;
varying vec3 world_normal;

// Distance to the nearest edge of a cellular pattern: 0 on a crack.
float crack_edge(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(sn_hash(cell + g), sn_hash(cell + g + vec2(37.0, 11.0)));
			float d = length(g + o * 0.8 + 0.1 - local);
			if (d < nearest) {
				second = nearest;
				nearest = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - nearest;
}

vec3 strata_tint(float band) {
	float pick = sn_hash(vec2(band, 3.0));
	if (pick < 0.3) {
		return strata_cream;
	} else if (pick < 0.6) {
		return strata_terracotta;
	} else if (pick < 0.8) {
		return strata_red;
	}
	return strata_ochre;
}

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

	// Horizontal rock layers on the steep faces, gently warped so the bands
	// follow the stone rather than a ruler.
	float rock = smoothstep(0.22, 0.5, slope);
	if (rock > 0.0) {
		float level = (world_pos.y + (sn_noise(world_pos.xz * 0.015) - 0.5) * 6.0) / strata_thickness;
		float band = floor(level);
		float seam = smoothstep(0.0, 0.1, fract(level)) * (1.0 - smoothstep(0.9, 1.0, fract(level)) * 0.4);
		vec3 tint = strata_tint(band) * mix(0.82, 1.0, seam);
		base *= mix(vec3(1.0), tint, rock * strata_strength);
	}

	// Cracked salt and clay on the dry lakes; far away the cracks turn into an
	// even slight darkening instead of shimmering.
	float pan = 1.0 - COLOR.a;
	if (pan > 0.01) {
		float fade = 1.0 - smoothstep(crack_fade_distance * 0.4, crack_fade_distance, distance_to_camera);
		float edge = crack_edge(world_pos.xz / crack_scale);
		float fine = crack_edge(world_pos.xz / (crack_scale * 0.35) + 17.0);
		float crack = (1.0 - smoothstep(crack_width * 0.5, crack_width, edge)) * 0.85
			+ (1.0 - smoothstep(crack_width * 0.3, crack_width * 0.6, fine)) * 0.35;
		crack = mix(0.12, clamp(crack, 0.0, 1.0), fade);
		base = mix(base, base * sn_srgb_to_linear(crack_color), crack * smoothstep(0.3, 0.9, pan));
	}

	ALBEDO = apply_cloud_shadow(base, world_pos, TIME);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

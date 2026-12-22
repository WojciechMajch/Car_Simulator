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

uniform bool highway = false;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = UV.x;
	float along = UV.y;

	float patches = smoothstep(0.35, 0.75, sn_fbm(world_pos.xz * patch_scale));
	vec3 color = mix(base_color, alt_color, patches * patch_strength);

	float streak = sn_noise(vec2(across * 24.0, dot(world_pos.xz, vec2(0.071, 0.049)))) - 0.5;
	color *= 1.0 + streak * 2.0 * streak_strength;

	float centre = 1.0 - smoothstep(0.0, 0.22, abs(across - 0.5));
	color = mix(color, dust_color, centre * centre_dust * (0.6 + 0.4 * sn_noise(world_pos.xz * 0.2)));

	float grain_fade = 1.0 - smoothstep(0.06, 0.25, length(fwidth(world_pos.xz)));
	float grit = mix(0.5, sn_noise(world_pos.xz * 6.0), grain_fade);
	float near_detail = 1.0 - smoothstep(18.0, 60.0, length(VERTEX));
	float drift = sn_noise(world_pos.xz * 0.32);
	float margin = min(across, 1.0 - across);
	if (highway) {
		// Dark wheel paths through windblown dust.
		float track = abs(abs(abs(across - 0.5) - 0.25) - 0.05);
		color *= 0.87 + 0.13 * smoothstep(0.005, 0.045, track);
		color *= 1.0 + (grit - 0.5) * 0.26 * near_detail;

		// Paint shares the asphalt depth and follows the road UVs through bends.
		float aa = max(fwidth(across), 0.0001);
		float line = min(abs(across - 0.5), abs(margin - 0.058));
		float stripe = (1.0 - smoothstep(0.005 - aa, 0.005 + aa, line)) * min(1.0, 0.01 / aa);
		float dash = abs(fract(along / 12.0) - 0.5);
		float wear = smoothstep(0.22, 0.74, drift * 0.55 + grit * 0.45);
		bool middle = margin > 0.25;
		float mask = middle ? 1.0 - smoothstep(0.15, 0.17, dash) : 1.0;
		vec3 paint = middle ? vec3(0.74, 0.46, 0.13) : vec3(0.76, 0.71, 0.62);
		color = mix(color, paint, stripe * mask * (0.12 + 0.62 * wear));

		// Fissures follow broken noise contours in patches of damaged paving.
		float fissure = abs(sn_noise(world_pos.xz * 0.67 + 0.12 * sn_noise(world_pos.xz * 3.0)) - 0.5);
		float damage = smoothstep(0.56, 0.82, sn_noise(world_pos.xz * 0.17));
		color *= 1.0 - damage * near_detail * (0.08 + 0.43 * grain_fade * (1.0 - smoothstep(0.004, 0.025, fissure)));
	}

	float ragged = (drift - 0.5 + (grit - 0.5) * near_detail * 0.42) * edge_noise;
	float edge = 1.0 - smoothstep(0.0, max(edge_width + ragged, 0.001), margin);
	vec3 ground = highway ? dust_color : sn_srgb_to_linear(COLOR.rgb);
	color = mix(color, ground, edge * edge_blend);

	vec3 shaded = apply_cloud_shadow(color, world_pos, TIME);
	ALBEDO = highway ? mix(shaded, ground, edge * edge) : shaded;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
}

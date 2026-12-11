// Heat shimmer: a full-screen pass that makes distant ground near the horizon
// waver, as hot air does over a desert. Drawn on a quad that covers the screen
// (see IslandAtmosphere); it reads the opaque scene and offsets it a little in
// a band around the horizon, only where the ground is far away. Everywhere
// else it is fully transparent. Switch it off by hiding the quad.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://resources/shaders/stylized_noise.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// Distance over which the shimmer fades in, in metres.
uniform float start_distance = 220.0;
uniform float full_distance = 900.0;
// Height of the band around the horizon, as the sine of the view elevation.
uniform float band = 0.09;
// Largest offset, as a fraction of the screen.
uniform float strength : hint_range(0.0, 0.01) = 0.0022;
uniform float speed = 3.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	view.xyz /= view.w;
	float distance_to = raw <= 0.0 ? 1.0e6 : length(view.xyz);
	vec3 direction = normalize((INV_VIEW_MATRIX * vec4(normalize(view.xyz), 0.0)).xyz);

	float far = smoothstep(start_distance, full_distance, distance_to);
	float near_horizon = 1.0 - smoothstep(band * 0.3, band, abs(direction.y + 0.01));
	float amount = far * near_horizon;

	vec2 p = SCREEN_UV * vec2(9.0, 140.0);
	float wave = sin(p.y + TIME * speed + sn_noise(p * 0.3 + TIME * 0.4) * 4.0);
	float wobble = sn_noise(vec2(p.x * 0.5, p.y * 0.08 - TIME * 0.6)) - 0.5;
	vec2 offset = vec2(wave * 0.6 + wobble, wave * 0.35) * strength * amount;

	ALBEDO = texture(screen_texture, SCREEN_UV + offset).rgb;
	ALPHA = clamp(amount * 1.5, 0.0, 1.0);
}

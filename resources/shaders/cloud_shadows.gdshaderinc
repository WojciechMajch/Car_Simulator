// Soft cloud shadows drifting over the ground: a large noise field moved by the
// wind, darkening and slightly cooling what lies beneath. Shared by the terrain,
// road and grass shaders so a shadow crosses all three together.

uniform float cloud_shadow_strength : hint_range(0.0, 1.0) = 0.28;
uniform float cloud_shadow_scale = 0.0022;
uniform float cloud_shadow_coverage : hint_range(0.0, 1.0) = 0.52;
uniform vec2 cloud_shadow_wind = vec2(6.0, 3.5);

vec3 apply_cloud_shadow(vec3 albedo, vec3 position, float time) {
	vec2 p = (position.xz + cloud_shadow_wind * time) * cloud_shadow_scale;
	float n = sn_fbm(p);
	float shade = smoothstep(cloud_shadow_coverage, cloud_shadow_coverage + 0.18, n);
	vec3 shadowed = albedo * vec3(1.0 - cloud_shadow_strength) * vec3(0.95, 1.0, 1.2);
	return mix(albedo, shadowed, shade);
}

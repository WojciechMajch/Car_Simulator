// Stylized sky for the island: a soft gradient from a warm horizon to a clear
// blue zenith, a warm glow around the sun and a few soft clouds.
//
// No textures and no TIME: the clouds are static, so the radiance cubemap that
// feeds ambient light and reflections is only rendered when something changes.
// The clouds are left out of that cubemap pass on purpose, so the ambient light
// stays a smooth gradient instead of picking up cloud blotches.
shader_type sky;
render_mode use_debanding;

group_uniforms gradient;
uniform vec3 zenith_color : source_color = vec3(0.13, 0.4, 0.86);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.86, 0.72);
uniform vec3 ground_color : source_color = vec3(0.55, 0.47, 0.52);
// Lower values pull the zenith colour further down toward the horizon.
uniform float gradient_curve : hint_range(0.05, 1.5) = 0.38;
// A slight violet band just above the horizon, typical for stylized skies.
uniform vec3 band_color : source_color = vec3(0.86, 0.7, 0.86);
uniform float band_strength : hint_range(0.0, 1.0) = 0.18;

group_uniforms sun;
uniform vec3 sun_disc_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float sun_disc_size : hint_range(0.0, 0.2) = 0.035;
uniform float sun_disc_energy : hint_range(0.0, 20.0) = 6.0;
uniform vec3 sun_glow_color : source_color = vec3(1.0, 0.72, 0.42);
uniform float sun_glow_exponent : hint_range(1.0, 64.0) = 7.0;
uniform float sun_glow_strength : hint_range(0.0, 2.0) = 0.55;

group_uniforms clouds;
uniform vec3 cloud_color : source_color = vec3(1.0, 0.97, 0.93);
uniform vec3 cloud_shade_color : source_color = vec3(0.74, 0.72, 0.88);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.2;
uniform float cloud_scale : hint_range(0.1, 8.0) = 1.4;
uniform float cloud_opacity : hint_range(0.0, 1.0) = 0.85;
uniform vec2 cloud_offset = vec2(3.7, 1.3);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		total += value_noise(p) * amplitude;
		p = p * 2.03 + vec2(17.1, 9.2);
		amplitude *= 0.5;
	}
	return total;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 color;

	if (up >= 0.0) {
		float t = pow(clamp(up, 0.0, 1.0), gradient_curve);
		color = mix(horizon_color, zenith_color, t);
		float band = exp(-up * 14.0) * (1.0 - exp(-up * 60.0));
		color = mix(color, band_color, band * band_strength);
	} else {
		color = mix(horizon_color, ground_color, smoothstep(0.0, 0.2, -up));
	}

	if (LIGHT0_ENABLED) {
		float facing = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		color += sun_glow_color * pow(facing, sun_glow_exponent) * sun_glow_strength;
		color = mix(color, sun_glow_color, pow(facing, 2.0) * 0.12 * (1.0 - clamp(up * 2.0, 0.0, 1.0)));

		float disc_edge = cos(sun_disc_size);
		float disc = smoothstep(disc_edge, mix(disc_edge, 1.0, 0.25), dot(dir, LIGHT0_DIRECTION));
		color = mix(color, sun_disc_color * sun_disc_energy, disc);
	}

	if (!AT_CUBEMAP_PASS && up > 0.0) {
		// Project onto a flat cloud layer, so the clouds squash toward the horizon.
		vec2 uv = dir.xz / (up + 0.35) * cloud_scale + cloud_offset;
		float n = fbm(uv);
		float cover = smoothstep(cloud_coverage, cloud_coverage + cloud_softness, n);
		// The thicker middle of a cloud is shaded, its thin edge lit.
		float thick = smoothstep(cloud_coverage + 0.05, cloud_coverage + 0.3, fbm(uv + vec2(0.06, 0.04)));
		vec3 cloud = mix(cloud_color, cloud_shade_color, thick * 0.6);
		if (LIGHT0_ENABLED) {
			float facing = max(dot(dir, LIGHT0_DIRECTION), 0.0);
			cloud += sun_glow_color * pow(facing, 6.0) * 0.35;
		}
		float fade = smoothstep(0.04, 0.32, up);
		color = mix(color, cloud, cover * cloud_opacity * fade);
	}

	COLOR = color;
}

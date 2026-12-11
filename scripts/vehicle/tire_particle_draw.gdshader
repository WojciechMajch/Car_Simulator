shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

varying vec2 particle_state;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), blend.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), blend.x), blend.y);
}

void vertex() {
	particle_state = INSTANCE_CUSTOM.xy;
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(scale, 0, 0, 0), vec4(0, scale, 0, 0),
		vec4(0, 0, scale, 0), VIEW_MATRIX * MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = particle_state.x;
	float density;
	if (particle_state.y > 0.5) {
		density = 1.0 - smoothstep(0.14, 0.34, abs(p.x + p.y * 0.55));
		density *= 1.0 - smoothstep(0.55, 1.0, abs(p.y));
	} else {
		float radius = length(p);
		if (radius > 1.13) {
			discard;
		}
		float turbulence = noise_at(UV * 7.0 + vec2(age * 0.7, -age));
		density = (1.0 - smoothstep(0.12, 1.0, radius + (turbulence - 0.5) * 0.28));
		density *= mix(0.67, 1.0, turbulence);
	}
	ALBEDO = COLOR.rgb;
	float fade = 1.0 - smoothstep(0.14, 1.0, age);
	ALPHA = COLOR.a * density * fade * mix(1.0, 0.52, age);
}

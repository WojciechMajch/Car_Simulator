shader_type particles;

void start() {
	CUSTOM.x = 0.0;
}

void process() {
	CUSTOM.x += DELTA / LIFETIME;
	bool grass = CUSTOM.y > 0.5;
	float size = CUSTOM.z * mix(1.0, grass ? 0.8 : 3.4, CUSTOM.x);
	TRANSFORM[0].xyz = vec3(size, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, size, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, size);
	VELOCITY *= exp(-DELTA * 1.55);
	VELOCITY.y += DELTA * (grass ? -5.0 : 0.5);
	if (CUSTOM.x >= 1.0) {
		ACTIVE = false;
	}
}

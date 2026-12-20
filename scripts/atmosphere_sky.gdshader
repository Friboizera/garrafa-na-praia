shader_type sky;

uniform vec3 zenith : source_color = vec3(0.20, 0.53, 0.75);
uniform vec3 horizon : source_color = vec3(0.69, 0.83, 0.85);
uniform vec3 cloud_light : source_color = vec3(0.96, 0.94, 0.86);
uniform vec3 cloud_shade : source_color = vec3(0.48, 0.62, 0.69);

float cloud_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cloud_hash(i), cloud_hash(i + vec2(1.0, 0.0)), f.x),
		mix(cloud_hash(i + vec2(0.0, 1.0)), cloud_hash(i + vec2(1.0)), f.x), f.y);
}

float cloud_fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.53;
	mat2 turn = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		value += amplitude * cloud_noise(p);
		p = turn * p * 2.05 + vec2(13.4, 7.1);
		amplitude *= 0.49;
	}
	return value;
}

void sky() {
	vec3 direction = normalize(EYEDIR);
	float elevation = max(direction.y, 0.0);
	vec3 color = mix(horizon, zenith, pow(clamp(elevation * 1.7, 0.0, 1.0), 0.65));
	vec3 sun_direction = normalize(vec3(-0.62, 0.30, -0.88));
	float sun_angle = max(dot(direction, sun_direction), 0.0);
	color += vec3(0.22, 0.14, 0.065) * pow(sun_angle, 18.0);
	color = mix(color, cloud_light, smoothstep(0.9990, 0.9997, sun_angle) * 0.85);
	if (direction.y > 0.015) {
		vec2 p = direction.xz / max(direction.y + 0.11, 0.12) * 0.78;
		p += vec2(TIME * 0.006, TIME * 0.002);
		float cloud = cloud_fbm(p + vec2(4.7, 12.3));
		float coverage = smoothstep(0.43, 0.65, cloud);
		float horizon_fade = smoothstep(0.015, 0.045, direction.y);
		vec3 lit_cloud = mix(cloud_shade, cloud_light, smoothstep(0.47, 0.77, cloud));
		color = mix(color, lit_cloud, coverage * horizon_fade * 0.87);
	}
	COLOR = color;
}

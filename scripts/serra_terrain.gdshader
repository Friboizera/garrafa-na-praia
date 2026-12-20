shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying vec3 terrain_position;
varying vec3 terrain_normal;

float terrain_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float terrain_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(terrain_hash(i), terrain_hash(i + vec2(1.0, 0.0)), f.x),
		mix(terrain_hash(i + vec2(0.0, 1.0)), terrain_hash(i + vec2(1.0)), f.x), f.y);
}
void vertex() {
	terrain_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	terrain_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 p = terrain_position.xz;
	float canopy = terrain_noise(p * 0.62) * 0.52 + terrain_noise(p * 1.47 + 8.2) * 0.30
		+ terrain_noise(p * 3.4 + 2.1) * 0.18;
	float patches = terrain_noise(p * 0.12 + vec2(7.0, 2.0));
	float slope = 1.0 - clamp(terrain_normal.y, 0.0, 1.0);
	float rock = smoothstep(0.18, 0.48, slope) * smoothstep(0.42, 0.75, patches);
	vec3 base = COLOR.rgb * (0.74 + canopy * 0.43 + patches * 0.16);
	ALBEDO = mix(base, vec3(0.24, 0.25, 0.21), rock * 0.55);
	ROUGHNESS = 1.0;
}

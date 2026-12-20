shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float seed = 0.0;
uniform float opacity = 0.76;
uniform vec3 lit : source_color = vec3(0.95, 0.93, 0.86);
uniform vec3 shade : source_color = vec3(0.57, 0.69, 0.73);

float hash_cloud(vec2 p) {
	return fract(sin(dot(p, vec2(43.13, 117.7))) * 43758.5453);
}
float noise_cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cloud(i), hash_cloud(i + vec2(1.0, 0.0)), f.x),
		mix(hash_cloud(i + vec2(0.0, 1.0)), hash_cloud(i + vec2(1.0)), f.x), f.y);
}
float puff(vec2 p, vec2 center, vec2 radius) {
	return 1.0 - length((p - center) / radius);
}
void fragment() {
	vec2 p = UV;
	// Overlapping rounded tops and a broad, soft base.
	float shape = puff(p, vec2(0.50, 0.63), vec2(0.46, 0.19));
	shape = max(shape, puff(p, vec2(0.25, 0.49), vec2(0.19, 0.30)));
	shape = max(shape, puff(p, vec2(0.42, 0.42), vec2(0.20, 0.36)));
	shape = max(shape, puff(p, vec2(0.62, 0.44), vec2(0.20, 0.34)));
	shape = max(shape, puff(p, vec2(0.79, 0.53), vec2(0.17, 0.24)));
	float detail = noise_cloud(p * vec2(14.0, 7.0) + seed) * 0.15
		+ noise_cloud(p * vec2(34.0, 16.0) + seed) * 0.06 - 0.10;
	float alpha = smoothstep(-0.12, 0.22, shape + detail);
	float lighting = clamp(1.1 - p.y * 0.75 + detail * 1.4, 0.0, 1.0);
	ALBEDO = mix(shade, lit, lighting);
	ALPHA = alpha * opacity;
}

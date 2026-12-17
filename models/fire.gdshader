// Стена огня: языки пламени бегут вверх.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = vec2(UV.x * 60.0, UV.y * 4.0 + TIME * 3.0);
	float n = noise(uv) * 0.65 + noise(uv * 2.3) * 0.35;
	float h = 1.0 - UV.y * 2.0;         // 1 — верх стены, 0 — низ
	h = clamp(h, 0.0, 1.0);
	float flame = smoothstep(h * 0.95, h * 0.95 + 0.25, n);
	vec3 color = mix(vec3(1.0, 0.25, 0.03), vec3(1.0, 0.85, 0.25), clamp(n * 1.4 - h, 0.0, 1.0));
	ALBEDO = color * 1.3;
	ALPHA = flame * 0.9;
}

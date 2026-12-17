// Бездна под ареной: дымка, звёзды и медленные вихри.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 color_a : source_color = vec3(0.05, 0.05, 0.14);
uniform vec3 color_b : source_color = vec3(0.2, 0.12, 0.4);
uniform float stars = 1.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz * 0.06;
	float n = noise(p + TIME * 0.02) * 0.6 + noise(p * 2.3 - TIME * 0.03) * 0.4;
	vec3 color = mix(color_a, color_b, smoothstep(0.35, 0.75, n));
	vec2 g = wpos.xz * 0.7;
	vec2 c = floor(g);
	float tw = 0.5 + 0.5 * sin(TIME * 2.0 + hash(c) * 20.0);
	float star = step(0.93, hash(c + 9.0)) * smoothstep(0.14, 0.02, length(fract(g) - 0.5)) * tw;
	color += vec3(0.8, 0.85, 1.0) * star * stars;
	ALBEDO = color;
}

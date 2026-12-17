// Мультяшная вода: два слоя бликов, пена у берега (круг или прямоугольник).
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.1, 0.35, 0.6);
uniform vec3 shallow : source_color = vec3(0.25, 0.6, 0.8);
uniform vec3 foam : source_color = vec3(0.9, 0.97, 1.0);
uniform float speed = 1.0;
uniform float shore = 0.0;          // радиус берега, 0 — нет пены
uniform vec2 shore_box = vec2(0.0);

varying vec3 wpos;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float cells(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(i + o);
			vec2 r = o + 0.5 + 0.4 * sin(t + 6.28 * h) - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float t = TIME * speed;
	vec2 p = wpos.xz;
	float a = cells(p * 0.35 + vec2(t * 0.05, t * 0.03), t * 0.9);
	float b = cells(p * 0.8 - vec2(t * 0.04, t * 0.06), t * 1.3);
	float line = (1.0 - smoothstep(0.03, 0.09, a)) * 0.75 + (1.0 - smoothstep(0.02, 0.06, b)) * 0.25;
	float dist = length(p);
	vec3 color = mix(shallow, deep, smoothstep(6.0, 30.0, dist));
	color = mix(color, foam, line * 0.22);
	float d = 99.0;
	if (shore > 0.0) { d = dist - shore; }
	if (shore_box.x > 0.0) {
		vec2 q = abs(p) - shore_box;
		d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	}
	float wave = d + sin(t * 1.4 + p.x * 0.8) * 0.18 + sin(t * 1.1 + p.y * 1.1) * 0.18;
	float ring = smoothstep(0.75, 0.6, abs(wave - 0.4)) * 0.9 + smoothstep(0.25, 0.1, abs(wave - 1.9 - sin(t) * 0.25)) * 0.5;
	color = mix(color, foam, clamp(ring, 0.0, 1.0));
	ALBEDO = color;
}

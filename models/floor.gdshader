// Пол арены. Рисунок считается по координатам мира, поэтому не растягивается.
// style: 0 — техно-панели, 1 — доски, 2 — трава, 3 — каменная кладка, 4 — лёд, 5 — рифлёный металл
shader_type spatial;

uniform vec3 color_a : source_color = vec3(0.4, 0.45, 0.6);
uniform vec3 color_b : source_color = vec3(0.3, 0.35, 0.5);
uniform vec3 glow_color : source_color = vec3(0.2, 0.8, 1.0);
uniform int style = 0;
uniform float scale = 1.0;
uniform float wear = 0.0;

varying vec3 wpos;
varying vec3 wnormal;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.7) * 0.15; }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnormal);
	vec2 p = (n.y > 0.5 ? wpos.xz : (n.x > 0.5 ? wpos.zy : wpos.xy)) * scale;
	float big = fbm(p * 0.35);
	vec3 color = mix(color_a, color_b, smoothstep(0.3, 0.7, big));
	vec3 glow = vec3(0.0);
	if (style == 0) {
		vec2 c = floor(p / 1.1);
		vec2 f = fract(p / 1.1);
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		color = mix(color_a, color_b, hash(c) * 0.8);
		color *= edge < 0.035 ? 0.55 : 1.0;
		color *= (edge > 0.035 && edge < 0.06) ? 1.18 : 1.0;
		// Заклёпки и редкие светящиеся щели.
		vec2 r = abs(f - 0.5);
		color *= length(r - vec2(0.4)) < 0.035 ? 0.6 : 1.0;
		if (hash(c + 5.0) > 0.86 && abs(f.y - 0.5) < 0.05 && r.x < 0.28) {
			glow = glow_color * 0.8;
		}
	} else if (style == 1) {
		float row = floor(p.y / 0.55);
		float along = p.x + hash(vec2(row, 1.0)) * 3.0;
		float board = floor(along / 2.4);
		vec2 f = vec2(fract(along / 2.4), fract(p.y / 0.55));
		color = mix(color_a, color_b, hash(vec2(row, board)));
		color *= 0.9 + 0.2 * noise(vec2(along * 1.2, p.y * 14.0));
		color *= (f.y < 0.06 || f.x < 0.012) ? 0.55 : 1.0;
	} else if (style == 2) {
		float blades = noise(p * 9.0) * 0.5 + noise(p * 21.0) * 0.5;
		color = mix(color_a, color_b, smoothstep(0.35, 0.65, big + (blades - 0.5) * 0.35));
		color *= blades > 0.66 ? 1.14 : (blades < 0.33 ? 0.88 : 1.0);
		if (hash(floor(p * 2.0)) > 0.94 && length(fract(p * 2.0) - 0.5) < 0.14) {
			color = mix(vec3(1.0, 0.95, 0.6), vec3(1.0, 0.6, 0.7), hash(floor(p * 2.0) + 3.0));
		}
	} else if (style == 3) {
		vec2 q = p / vec2(1.3, 0.8);
		q.x += floor(q.y) * 0.5;
		vec2 c = floor(q);
		vec2 f = fract(q);
		float edge = min(min(f.x, 1.0 - f.x) * 1.3, min(f.y, 1.0 - f.y) * 0.8);
		color = mix(color_a, color_b, hash(c));
		color *= 0.92 + 0.16 * fbm(p * 3.0);
		color *= edge < 0.04 ? 0.5 : (edge < 0.08 ? 1.12 : 1.0);
	} else if (style == 4) {
		float streak = smoothstep(0.45, 0.6, noise(vec2(p.x * 0.7 + p.y * 1.1, p.x * 0.25)));
		color = mix(color_a, color_b, streak * 0.7);
		color = mix(color, vec3(1.0), smoothstep(0.62, 0.75, fbm(p * 1.6)) * 0.6);
	} else {
		vec2 q = p * 2.6;
		vec2 c = floor(q);
		vec2 f = fract(q) - 0.5;
		if (mod(c.x + c.y, 2.0) < 1.0) { f = f.yx; }
		float bump = 1.0 - smoothstep(0.10, 0.16, length(f * vec2(0.42, 1.3)));
		color = mix(color_a, color_b, smoothstep(0.35, 0.65, big));
		color *= 1.0 + bump * 0.22;
		vec2 plate = fract(p / 2.0);
		color *= min(min(plate.x, 1.0 - plate.x), min(plate.y, 1.0 - plate.y)) < 0.012 ? 0.5 : 1.0;
		color *= 1.0 - smoothstep(0.6, 0.8, fbm(p * 0.9 + 7.0)) * 0.25;
	}
	ALBEDO = mix(color, vec3(0.95, 0.35, 0.25), wear * 0.75);
	EMISSION = glow;
	ROUGHNESS = style == 4 ? 0.2 : 0.85;
	SPECULAR = style == 4 ? 0.6 : 0.15;
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = smoothstep(0.08, 0.2, l) * 0.7 + smoothstep(0.5, 0.65, l) * 0.3;
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
	if (style == 4) {
		float spec = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 60.0);
		SPECULAR_LIGHT += step(0.4, spec) * 0.35 * LIGHT_COLOR * ATTENUATION;
	}
}

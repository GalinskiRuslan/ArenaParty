// Разрушаемый объект: доски, перила или лёд. damage = 1 рисует трещины.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.7, 0.45, 0.25);
uniform int style = 0;        // 0 — доски, 1 — перила в полоску, 2 — лёд
uniform float damage = 0.0;

varying vec3 local_pos;
varying vec3 local_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Ячейки Вороного: расстояние до границы ячейки — готовый рисунок трещин.
float cracks(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + vec2(hash(cell + o), hash(cell + o + 7.3)) - f;
			float d = length(r);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv = n.y > 0.5 ? local_pos.xz : (n.x > 0.5 ? local_pos.zy : local_pos.xy);
	vec3 color = base_color;
	if (style == 0) {
		float plank = fract(uv.y / 0.36);
		color *= 0.82 + 0.3 * hash(vec2(floor(uv.y / 0.36), 3.0));
		color *= plank < 0.1 ? 0.55 : 1.0;
	} else if (style == 1) {
		color = fract((uv.x + uv.y) / 0.7) < 0.5 ? base_color : base_color * 0.25;
	} else if (style == 3) {
		float stone = cracks(uv * 1.3);
		color *= 0.85 + 0.25 * hash(floor(uv * 1.3));
		color *= smoothstep(0.02, 0.08, stone) * 0.45 + 0.55;
	} else {
		color = mix(base_color, vec3(1.0), 0.35 * smoothstep(0.2, 0.9, fract(uv.x * 0.7 + uv.y * 0.9)));
	}
	if (damage > 0.05) {
		// Чем сильнее повреждение, тем шире и гуще трещины.
		float c = cracks(uv * (1.0 + damage));
		float w = 0.03 + 0.08 * damage;
		vec3 dark = style == 2 ? vec3(0.04, 0.16, 0.3) : vec3(0.05, 0.04, 0.05);
		color = mix(dark, color, smoothstep(w * 0.4, w, c));
	}
	ALBEDO = color;
	ROUGHNESS = style == 2 ? 0.25 : 0.9;
}

void light() {
	// Мультяшный свет: две ступени.
	float l = dot(NORMAL, LIGHT) * ATTENUATION;
	DIFFUSE_LIGHT += (l > 0.1 ? 0.75 : 0.25) * LIGHT_COLOR / PI;
}

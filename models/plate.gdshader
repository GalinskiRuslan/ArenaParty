// Плита пола станции: металл с фаской, болты по углам, огоньки по краям.
// damage рисует трещины (0 — целая, 0.25/0.5/0.75 — всё сильнее треснула), alarm — мигание перед падением.
// Рисунок считается в координатах самой плиты: у каждой плиты свой seed.
shader_type spatial;

uniform vec3 color_a : source_color = vec3(0.56, 0.62, 0.72);
uniform vec3 color_b : source_color = vec3(0.4, 0.45, 0.56);
uniform vec3 light_color : source_color = vec3(0.3, 0.85, 1.0);
uniform vec3 stripe_color : source_color = vec3(0.95, 0.72, 0.15);
uniform float damage = 0.0;
uniform float alarm = 0.0;
uniform float seed = 0.0;
uniform float half_size = 0.73;

varying vec3 lpos;
varying vec3 lnormal;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	lpos = VERTEX;
	lnormal = NORMAL;
}

void fragment() {
	vec3 color;
	vec3 glow = vec3(0.0);
	if (lnormal.y < 0.5) {
		// Бока: тёмный металл и жёлто-чёрная полоса, чтобы край дыры был хорошо виден.
		float stripe = step(0.5, fract((lpos.x + lpos.z + lpos.y) * 2.5));
		color = lpos.y > -0.06 ? mix(vec3(0.08, 0.08, 0.1), stripe_color, stripe) : color_b * 0.45;
	} else {
		vec2 uv = lpos.xz / half_size;          // от -1 до 1
		vec2 a = abs(uv);
		float edge = 1.0 - max(a.x, a.y);       // 0 на самом краю
		color = mix(color_a, color_b, noise(lpos.xz * 2.5 + seed * 13.0) * 0.7);
		// Внутренняя панель чуть утоплена, вокруг фаска с бликом.
		color *= edge < 0.16 ? 0.82 : 1.0;
		color *= (edge > 0.025 && edge < 0.055) ? 1.3 : 1.0;
		color *= edge < 0.025 ? 0.4 : 1.0;
		// Рифление в середине панели.
		vec2 q = fract(lpos.xz * 3.4) - 0.5;
		if (mod(floor(lpos.x * 3.4) + floor(lpos.z * 3.4), 2.0) < 1.0) { q = q.yx; }
		float bump = 1.0 - smoothstep(0.1, 0.15, length(q * vec2(0.45, 1.3)));
		color *= edge > 0.2 ? 1.0 + bump * 0.16 : 1.0;
		// Болты по углам.
		color = length(a - vec2(0.86)) < 0.05 ? color_a * 1.35 : color;
		// Огоньки посередине каждого края.
		float lamp = (edge > 0.05 && edge < 0.12 && min(a.x, a.y) < 0.2) ? 1.0 : 0.0;
		glow += light_color * lamp * 1.4;
		// Трещины: тонкие линии там, где шум проходит через 0.5. Чем больше урон, тем их больше.
		float n1 = noise(lpos.xz * 4.0 + seed * 7.0);
		float n2 = noise(lpos.xz * 7.5 + seed * 3.0 + 11.0);
		// Каждая потерянная единица прочности добавляет свой слой трещин.
		float n3 = noise(lpos.xz * 11.0 + seed * 5.0 + 23.0);
		float crack = (1.0 - smoothstep(0.0, 0.03, abs(n1 - 0.5))) * step(0.2, damage);
		crack = max(crack, (1.0 - smoothstep(0.0, 0.025, abs(n2 - 0.5))) * step(0.45, damage));
		crack = max(crack, (1.0 - smoothstep(0.0, 0.02, abs(n3 - 0.5))) * step(0.7, damage));
		color = mix(color, vec3(0.06, 0.04, 0.04), crack);
		glow += vec3(1.0, 0.42, 0.1) * crack * (0.6 + damage);
		// Тревога: плита краснеет и мигает огоньками.
		color = mix(color, vec3(0.95, 0.28, 0.16), alarm * 0.5);
		glow = mix(glow, vec3(1.6, 0.3, 0.15) * lamp, alarm);
	}
	ALBEDO = color;
	EMISSION = glow;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = smoothstep(0.08, 0.2, l) * 0.7 + smoothstep(0.5, 0.65, l) * 0.3;
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
	float spec = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 40.0);
	SPECULAR_LIGHT += step(0.5, spec) * 0.2 * LIGHT_COLOR * ATTENUATION;
}

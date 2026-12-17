// Планета под станцией: полосы облаков, свет с одной стороны, светлый край атмосферы.
// Без освещения сцены (unshaded): так на неё не падают тени от станции.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 ocean : source_color = vec3(0.12, 0.3, 0.75);
uniform vec3 land : source_color = vec3(0.25, 0.6, 0.55);
uniform vec3 cloud : source_color = vec3(0.92, 0.95, 1.0);
uniform vec3 light_dir = vec3(0.5, 0.6, 0.6);

varying vec3 lpos;
varying vec3 wnormal;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lpos = normalize(VERTEX);
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = noise(lpos * 3.0) * 0.6 + noise(lpos * 7.0) * 0.4;
	vec3 color = mix(ocean, land, smoothstep(0.5, 0.56, n));
	float c = noise(vec3(lpos.x * 2.0, lpos.y * 9.0 + TIME * 0.02, lpos.z * 2.0));
	color = mix(color, cloud, smoothstep(0.6, 0.72, c) * 0.85);
	float lit = smoothstep(-0.25, 0.6, dot(wnormal, normalize(light_dir)));
	color *= 0.25 + 0.85 * lit;
	float rim = pow(1.0 - clamp(dot(wnormal, VIEW * mat3(VIEW_MATRIX)), 0.0, 1.0), 3.0);
	color += vec3(0.4, 0.7, 1.0) * rim * 0.8;
	ALBEDO = color;
}

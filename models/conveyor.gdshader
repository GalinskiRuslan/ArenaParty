// Лента конвейера: бегущие стрелки показывают направление.
shader_type spatial;

uniform float speed = 1.5;
uniform float length = 8.0;
uniform float blink = 0.0;

void fragment() {
	// Вдоль ленты: в метрах, чтобы стрелки ехали с настоящей скоростью.
	float along = (1.0 - UV.y) * length;
	float side = abs(UV.x - 0.5) * 2.0;
	float dir = sign(speed);
	float wave = fract((along - TIME * speed + dir * side * 0.45) / 1.2);
	float arrow = step(0.62, wave) * step(side, 0.72);
	vec3 belt = vec3(0.10, 0.09, 0.11);
	vec3 color = mix(belt, vec3(1.0, 0.42, 0.06), arrow * 0.9);
	color = mix(color, vec3(0.9, 0.6, 0.08), step(0.88, side) * 0.8);
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.5), blink * 0.6);
	ROUGHNESS = 0.8;
}

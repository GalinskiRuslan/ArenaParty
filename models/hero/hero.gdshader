// Шейдер — маленькая программа для видеокарты: она решает,
// какого цвета будет каждый пиксель модели.
shader_type spatial;
render_mode cull_disabled; // рисуем обе стороны треугольников: прячет мелкие дырки в сетке

uniform sampler2D color_texture : source_color, filter_linear_mipmap_anisotropic; // раскраска
uniform sampler2D hoodie_mask : filter_linear_mipmap;   // белое = худи, чёрное = всё остальное
uniform vec3 player_color : source_color = vec3(0.5);   // сюда скрипт передаёт цвет игрока

void fragment() {
	vec3 base = texture(color_texture, UV).rgb;
	float mask = texture(hoodie_mask, UV).r;

	// Худи на текстуре серое. Его яркость оставляем (это складки и тени),
	// а сам цвет заменяем на цвет игрока. 0.25 — примерная яркость серого худи.
	float brightness = dot(base, vec3(0.2126, 0.7152, 0.0722)) / 0.25;
	vec3 tinted = player_color * clamp(brightness, 0.0, 1.5);

	ALBEDO = mix(base, tinted, mask);
	ROUGHNESS = 0.85;
}

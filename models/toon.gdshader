// Мультяшный шейдер (cel shading): свет ложится не плавно, а ступенями.
shader_type spatial;
render_mode cull_disabled; // обе стороны треугольников: прячет мелкие дырки в сетке

uniform sampler2D color_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(0.0);  // подкраска: rgb — цвет, a — сила
uniform float rim_power = 0.55;
uniform float flash = 0.0;                     // белая вспышка при ударе

void fragment() {
	vec3 base = texture(color_texture, UV).rgb;
	base = mix(base, tint.rgb, tint.a);
	ALBEDO = mix(base, vec3(1.0), clamp(flash, 0.0, 1.0) * 0.75);
	// Светлая кромка: фигура отделяется от пола и видна издалека.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base * smoothstep(0.35, 0.75, rim) * rim_power;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

// light() вызывается для каждого источника света. Обычно тут плавный переход,
// а мы оставляем всего две ступени: тень и свет.
void light() {
	float brightness = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = smoothstep(0.12, 0.2, brightness) * 0.75 + smoothstep(0.55, 0.62, brightness) * 0.25;
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}

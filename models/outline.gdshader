// Контур: модель рисуется второй раз, чуть "надутая" и вывернутая наизнанку.
// Спереди её закрывает сам герой, видно только тонкую кромку.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.011;
uniform vec4 outline_color : source_color = vec4(0.06, 0.05, 0.1, 1.0);

void vertex() {
	// Чем дальше камера, тем толще обводка: на экране она одинаковая.
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(away / 13.0, 0.7, 2.4);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}

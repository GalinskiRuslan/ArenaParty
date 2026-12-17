// Опасная зона на полу. Не только цвет: штриховка, контур точной границы и
// заливка, которая показывает, сколько осталось до удара.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 zone_color : source_color = vec4(1.0, 0.75, 0.1, 1.0);
uniform vec2 size = vec2(2.0, 2.0);   // в метрах
uniform bool circle = false;
uniform float progress = 0.0;         // 0..1 — заполнение до удара
uniform float active = 0.0;           // 1 — бьёт прямо сейчас

void fragment() {
	vec2 p = (UV - 0.5) * size;
	// Расстояние до границы зоны: внутри положительное.
	float edge = circle ? size.x * 0.5 - length(p) : min(size.x * 0.5 - abs(p.x), size.y * 0.5 - abs(p.y));
	if (edge < 0.0) {
		discard;
	}
	float contour = 1.0 - smoothstep(0.08, 0.14, edge);
	float hatch = step(0.5, fract((p.x + p.y) / 0.7 - TIME * 0.4));
	// Заливка растёт от центра к краям.
	float reach = circle ? length(p) / (size.x * 0.5) : max(abs(p.x) / (size.x * 0.5), abs(p.y) / (size.y * 0.5));
	float fill = step(reach, progress);
	float pulse = 0.5 + 0.5 * sin(TIME * (8.0 + progress * 14.0));
	float alpha = 0.16 + hatch * 0.16 + fill * 0.26 + contour * (0.55 + 0.45 * pulse);
	vec3 color = zone_color.rgb;
	if (active > 0.5) {
		float spark = step(0.68, fract(sin(dot(floor(p * 3.5) + floor(TIME * 24.0), vec2(12.98, 78.23))) * 43758.5));
		// Насыщенный цвет, почти непрозрачный: с «предупреждением» не спутать.
		color = mix(zone_color.rgb, vec3(1.0, 1.0, 0.9), 0.85 * spark);
		alpha = 0.86 + contour;
	}
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0);
}

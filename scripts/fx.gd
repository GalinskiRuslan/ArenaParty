# Визуальные эффекты. Глобальный скрипт (Autoload):
#     Fx.hit(позиция, цвет), Fx.splash(позиция), Fx.shake(0.3) ...
extends Node

const SHAKE_FADE := 2.2  # как быстро затихает тряска (больше = быстрее)

var _shake := 0.0        # текущая сила тряски
var _hit_stop_id := 0


# ---------------------------------------------------------------------------
#  Тряска камеры. h_offset / v_offset сдвигают картинку, не двигая саму камеру,
#  поэтому её настоящее положение не собьётся.
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return  # в меню 3D-камеры нет
	_shake = move_toward(_shake, 0.0, SHAKE_FADE * delta)
	camera.h_offset = randf_range(-1, 1) * _shake
	camera.v_offset = randf_range(-1, 1) * _shake


func shake(strength: float) -> void:
	# maxf, а не сложение: десять ударов сразу не превратят экран в кашу.
	_shake = maxf(_shake, strength)


# ---------------------------------------------------------------------------
#  Стоп-кадр: на долю секунды почти останавливаем время. Глаз не успевает
#  его заметить, но удар кажется намного тяжелее.
# ---------------------------------------------------------------------------
func hit_stop(seconds := 0.06) -> void:
	_hit_stop_id += 1
	var my_id := _hit_stop_id
	Engine.time_scale = 0.05
	# Последний true = таймер считает настоящее время, а не замедленное.
	await get_tree().create_timer(seconds, true, false, true).timeout
	if my_id == _hit_stop_id:  # если за это время не случился ещё один удар
		Engine.time_scale = 1.0


# ---------------------------------------------------------------------------
#  Частицы
# ---------------------------------------------------------------------------
# Искры удара: половина белых, половина цвета того, кто ударил.
func hit(pos: Vector3, color: Color) -> void:
	for spark_color: Color in [Color.WHITE, color]:
		var p := _burst(pos, 12, 0.35, spark_color)
		p.mesh = _sphere(0.1)
		p.spread = 180.0  # во все стороны
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 8.0
		p.gravity = Vector3(0, -6, 0)


# Пыль из-под ног.
func dust(pos: Vector3, amount := 6) -> void:
	var p := _burst(pos, amount, 0.45, Color(0.8, 0.68, 0.46))
	p.mesh = _sphere(0.13)
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -1.0, 0)


# Всплеск: капли вверх и расходящееся кольцо на воде.
func splash(pos: Vector3) -> void:
	var p := _burst(pos, 45, 0.95, Color(0.8, 0.93, 1.0))
	p.mesh = _sphere(0.16)
	p.direction = Vector3.UP
	p.spread = 32.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 11.0
	p.gravity = Vector3(0, -18, 0)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.95, 1.0, 0.9)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(ring)
	ring.global_position = pos + Vector3(0, 0.05, 0)
	ring.scale = Vector3(0.4, 0.2, 0.4)

	# set_parallel — все шаги идут одновременно: кольцо растёт И тает.
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(3.2, 0.2, 3.2), 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.9)
	tween.chain().tween_callback(ring.queue_free)  # в конце удалить


# Блёстки, когда подобрали монету.
func sparkle(pos: Vector3, color: Color) -> void:
	var p := _burst(pos, 10, 0.45, color)
	p.mesh = _sphere(0.08)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -7, 0)


# Конфетти для победителя.
func confetti(pos: Vector3) -> void:
	for c: Color in Game.PLAYER_COLORS:
		var p := _burst(pos, 14, 1.6, c)
		var paper := BoxMesh.new()
		paper.size = Vector3(0.16, 0.02, 0.1)
		p.mesh = paper
		p.direction = Vector3.UP
		p.spread = 35.0
		p.initial_velocity_min = 5.0
		p.initial_velocity_max = 9.0
		p.gravity = Vector3(0, -8, 0)
		p.angle_max = 360.0
		p.angular_velocity_min = -400.0
		p.angular_velocity_max = 400.0


# Общая заготовка: частицы, которые вылетают разом, тают и сами себя удаляют.
func _burst(pos: Vector3, amount: int, lifetime: float, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false       # пока не стрелять: ещё не всё настроено
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true        # один залп, а не бесконечный поток
	p.explosiveness = 1.0    # все частицы сразу
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shrink := Curve.new()  # размер за время жизни: от полного до нуля
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # не зависит от света
	mat.albedo_color = color
	p.material_override = mat

	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)  # доиграли — удалить узел
	# call_deferred = "сделай это в конце кадра". К тому моменту hit() или splash()
	# уже зададут скорость и направление. Если включить сразу, частицы
	# вылетят с настройками по умолчанию — то есть никуда.
	_start.call_deferred(p)
	return p


func _start(p: CPUParticles3D) -> void:
	if p.is_inside_tree():  # за это время сцену могли уже сменить
		p.emitting = true


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


# ---------------------------------------------------------------------------
#  Эффекты способностей
# ---------------------------------------------------------------------------
# Простой материал без света, можно полупрозрачный.
func flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


# Светящийся материал: ярче единицы, поэтому вокруг появляется ореол (glow).
func glow_material(color: Color, energy := 1.5) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	return mat


# След удара: дуга, которая раскрывается по ходу взмаха.
func slash(pos: Vector3, direction: Vector3, reach: float, sector: float, color: Color, big := false) -> void:
	var points := PackedVector3Array()
	var steps := 12
	var width := 0.55 if big else 0.32
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var a := deg_to_rad(sector) * (t0 - 0.5)
		var b := deg_to_rad(sector) * (t1 - 0.5)
		# К концам дуга сужается.
		var w0 := width * sin(PI * t0)
		var w1 := width * sin(PI * t1)
		var p0 := Vector3(sin(a), 0, -cos(a))
		var p1 := Vector3(sin(b), 0, -cos(b))
		points.append_array([p0 * reach, p1 * reach, p1 * (reach - w1), p0 * reach, p1 * (reach - w1), p0 * (reach - w0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := _add_mesh(mesh, Color(color.lightened(0.55), 0.95), pos + Vector3(0, 1.1, 0))
	node.rotation.y = atan2(-direction.x, -direction.z)
	node.rotation.z = randf_range(-0.35, 0.35)
	node.scale = Vector3.ONE * 0.7
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * 1.05, 0.1).set_ease(Tween.EASE_OUT)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.2).set_delay(0.05)
	tween.chain().tween_callback(node.queue_free)


# Добавить в сцену картинку-эффект.
func _add_mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = flat_material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(node)
	node.global_position = pos
	return node


func _torus(radius: float, thickness: float) -> TorusMesh:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thickness
	torus.outer_radius = radius
	return torus


# Предупреждение: кольцо на полу, которое мигает до начала действия.
func ring(pos: Vector3, radius: float, color: Color, time: float) -> void:
	var node := _add_mesh(_torus(radius, 0.1), Color(color, 0.25), pos + Vector3(0, 0.06, 0))
	node.scale.y = 0.3
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.95, time)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.15)
	tween.tween_callback(node.queue_free)


# Импульс: волна расходится от центра.
func pulse(pos: Vector3, radius: float, color: Color) -> void:
	var node := _add_mesh(_torus(1.0, 0.22), Color(color, 0.9), pos + Vector3(0, 0.3, 0))
	node.scale = Vector3(0.2, 0.6, 0.2)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(radius, 0.6, radius), 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(node.queue_free)


# Плоский "веер" — сектор круга. Треугольники собираем вручную.
func _fan(attack_range: float, sector: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var steps := 14
	for i in steps:
		var a := deg_to_rad(sector) * (float(i) / steps - 0.5)
		var b := deg_to_rad(sector) * (float(i + 1) / steps - 0.5)
		points.append(Vector3.ZERO)
		points.append(Vector3(sin(a), 0, -cos(a)) * attack_range)
		points.append(Vector3(sin(b), 0, -cos(b)) * attack_range)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Предупреждение о конусе: веер наливается цветом.
func cone(pos: Vector3, direction: Vector3, attack_range: float, sector: float, color: Color, time: float) -> void:
	var node := _add_mesh(_fan(attack_range, sector), Color(color, 0.12), pos + Vector3(0, 0.06, 0))
	node.rotation.y = atan2(-direction.x, -direction.z)
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.6, time)
	tween.tween_callback(node.queue_free)


# Сама ударная волна.
func wave(pos: Vector3, direction: Vector3, attack_range: float, sector: float, color: Color) -> void:
	var node := _add_mesh(_fan(attack_range, sector), Color(color.lightened(0.4), 0.85), pos + Vector3(0, 0.1, 0))
	node.rotation.y = atan2(-direction.x, -direction.z)
	node.scale = Vector3.ONE * 0.3
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE, 0.15)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.35)
	tween.chain().tween_callback(node.queue_free)
	dust(pos + direction * attack_range * 0.6, 14)


# Цифровые пиксели Глитча.
func pixels(pos: Vector3, color: Color) -> void:
	var p := _burst(pos, 16, 0.6, color)
	p.mesh = _box(0.12)
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, 1.5, 0)


func debris(pos: Vector3, color: Color) -> void:
	var p := _burst(pos, 12, 0.6, color)
	p.mesh = _box(0.18)
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -14, 0)
	p.angular_velocity_max = 360.0


func bubble(pos: Vector3, color: Color) -> void:
	var p := _burst(pos, 2, 0.7, color.lightened(0.4))
	p.mesh = _sphere(0.1)
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.2
	p.gravity = Vector3.ZERO


# Здоровье кончилось: облако и звёздочки.
func knock_out(pos: Vector3, color: Color) -> void:
	hit(pos + Vector3(0, 1.0, 0), color)
	var p := _burst(pos + Vector3(0, 0.8, 0), 24, 0.8, Color(0.95, 0.95, 1.0))
	p.mesh = _sphere(0.3)
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, 1.0, 0)


# Луч от героя к предмету.
func beam(from: Vector3, to: Vector3, color: Color) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.1, 0.1, length)
	var node := _add_mesh(box, Color(color, 0.9), (from + to) * 0.5)
	# look_at не работает, если смотреть строго вверх, поэтому чуть сдвигаем.
	node.look_at(to + Vector3(0.01, 0, 0.01))
	var tween := node.create_tween()
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, 0.3)
	tween.tween_callback(node.queue_free)


# Купол щита. Возвращает узел: его нужно самим добавить и потом удалить.
func make_dome(color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.15
	sphere.height = 2.5
	node.mesh = sphere
	node.material_override = flat_material(Color(color, 0.32))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _box(size: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	return mesh


# ---------------------------------------------------------------------------
#  Эффекты ящиков
# ---------------------------------------------------------------------------
# Взрыв: вспышка-шар, волна по полу, искры и дым.
func explosion(pos: Vector3, radius: float, color: Color) -> void:
	_flash_ball(pos, radius, Color(1.0, 0.95, 0.7), 0.28)
	pulse(Vector3(pos.x, maxf(pos.y - 0.3, 0.0), pos.z), radius, color)
	for c: Color in [color, Color(1.0, 0.85, 0.3)]:
		var p := _burst(pos, 22, 0.6, c)
		p.mesh = _sphere(0.2)
		p.spread = 180.0
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 9.0
		p.gravity = Vector3(0, -8, 0)
	var smoke := _burst(pos, 16, 1.0, Color(0.25, 0.24, 0.26))
	smoke.mesh = _sphere(0.35)
	smoke.direction = Vector3.UP
	smoke.spread = 70.0
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 3.0
	smoke.gravity = Vector3(0, 1.5, 0)


# Мороз: голубой шар и осколки льда.
func frost(pos: Vector3, radius: float, color: Color) -> void:
	_flash_ball(pos, radius, Color(0.75, 0.95, 1.0), 0.35)
	pulse(Vector3(pos.x, maxf(pos.y - 0.3, 0.0), pos.z), radius, color)
	var p := _burst(pos, 30, 0.8, color.lightened(0.4))
	p.mesh = _box(0.16)
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -6, 0)
	p.angular_velocity_max = 360.0


func _flash_ball(pos: Vector3, radius: float, color: Color, time: float) -> void:
	var node := _add_mesh(_sphere(1.0), Color(color, 0.85), pos)
	node.scale = Vector3.ONE * 0.2
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * radius, time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node.material_override, "albedo_color:a", 0.0, time)
	tween.chain().tween_callback(node.queue_free)


# Надпись, которая всплывает и тает: "+25 HP", "Ускоритель"...
func popup(pos: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 18
	label.pixel_size = 0.008
	label.modulate = color.lightened(0.35)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	get_tree().current_scene.add_child(label)
	label.global_position = pos
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", pos.y + 1.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.chain().tween_callback(label.queue_free)

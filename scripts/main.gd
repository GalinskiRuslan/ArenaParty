# Мини-игра "Сумо": столкни всех с арены. Прикреплён к корню сцены main.tscn.
# Всё общее (игроки, отсчёт, счёт, конец матча) лежит в minigame.gd,
# здесь только то, чем сумо отличается от других игр.
extends Minigame

@export_group("Сжатие арены")  # группа — просто заголовок-раздел в Инспекторе
@export var shrink_delay := 15.0      # через сколько секунд после "Толкай!" начать сжимать
@export var shrink_duration := 20.0   # за сколько секунд сжать до минимума
@export var min_arena_radius := 2.5

var current_radius := 7.0     # радиус прямо сейчас
var arena_shape: CylinderShape3D
var arena_mesh: CylinderMesh
var mesh_bottom_ratio := 1.0  # у меша низ чуть уже верха — сохраняем эту пропорцию
var shrink_tween: Tween


func _setup() -> void:
	# duplicate() — делаем СВОЮ копию формы и меша. Ресурсы (формы, меши,
	# материалы) в Godot общие: если менять оригинал, изменения "прилипнут"
	# к загруженной сцене, и после возврата из меню арена так и осталась бы маленькой.
	arena_shape = ($Arena/CollisionShape3D.shape as CylinderShape3D).duplicate()
	$Arena/CollisionShape3D.shape = arena_shape
	arena_mesh = ($Arena/Mesh.mesh as CylinderMesh).duplicate()
	$Arena/Mesh.mesh = arena_mesh
	mesh_bottom_ratio = arena_mesh.bottom_radius / arena_mesh.top_radius


# Ящики падают на ту арену, которая осталась, а не на исходную.
func _item_point() -> Vector3:
	var angle := randf() * TAU
	return Vector3(cos(angle), 0, sin(angle)) * sqrt(randf()) * current_radius * 0.5


# В тесноте ящиков меньше, чтобы исход решала драка.
func _items_limit() -> int:
	return max_items if current_radius > 4.5 else 1


func _go_text() -> String:
	return "Толкай!"


func _prepare_round() -> void:
	# Возвращаем арене полный размер.
	_stop_shrinking()
	_set_arena_radius(base_radius)


func _on_go() -> void:
	# Ждём — и если раунд всё ещё идёт, начинаем сжимать арену.
	var my_round := round_id
	await get_tree().create_timer(shrink_delay).timeout
	if my_round == round_id and not round_over:
		_start_shrinking()


func _on_player_fell(_player: Player) -> void:
	var alive := players.filter(func(p: Player) -> bool: return p.alive)
	if alive.size() > 1:
		return
	_stop_shrinking()  # победитель не должен упасть после победы
	_finish_round(alive[0] if alive.size() == 1 else null)


# ---------------------------------------------------------------------------
#  Сжатие арены
# ---------------------------------------------------------------------------
func _start_shrinking() -> void:
	_show_big_message("Арена сжимается!")
	_clear_message_later(2.0)
	Sfx.play("shrink", -4.0)
	Music.hurry(true)
	Fx.shake(0.35)
	shrink_tween = create_tween()
	# tween_method плавно меняет число от A до B и каждый кадр вызывает
	# нашу функцию с текущим значением. Удобно, когда одним числом
	# нужно управлять сразу несколькими вещами (форма, меш, боты).
	shrink_tween.tween_method(_set_arena_radius, current_radius, min_arena_radius, shrink_duration)


func _stop_shrinking() -> void:
	if shrink_tween:
		shrink_tween.kill()  # остановить и выбросить анимацию
		shrink_tween = null


func _set_arena_radius(radius: float) -> void:
	current_radius = radius
	arena_shape.radius = radius                          # то, на чём стоят (физика)
	arena_mesh.top_radius = radius                       # то, что видно (картинка)
	arena_mesh.bottom_radius = radius * mesh_bottom_ratio
	for p in players:
		p.arena_radius = radius  # чтобы боты знали, где теперь край


func _on_timer_timeout() -> void:
	print("Прошло 5 секунд")
	$WorldEnvironment.environment.background_color = Color(randf(), randf(), randf())

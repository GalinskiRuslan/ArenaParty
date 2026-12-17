# Арена с часами: общее для "Перегрузки", "Последней льдины" и "Безумного завода".
# Отсчёт времени, дополнительное время, "последний живой" и ничья,
# если все выбыли одновременно. Ещё здесь карта проходов для ботов.
extends Minigame
class_name TimedArena

@export var round_time := 150.0
@export var sudden_time := 30.0     # дополнительное время
@export var half_size := Vector2(10, 10)

@export_group("Боты")
@export_range(0, 1) var bot_aggression := 0.4    # доля времени, когда боты лезут в драку
@export var bot_attack_chance := 0.04

var elapsed := 0.0
var running := false
var sudden := false                 # идёт дополнительное время
var _check_pending := false
var _last_second := -1

# AStarGrid2D — готовый поиск пути по клеткам. Занятые клетки помечаем,
# и он сам находит дорогу в обход.
var nav := AStarGrid2D.new()

@onready var clock_label: Label = $UI/Clock


func _arena_radius() -> float:
	return minf(half_size.x, half_size.y)


func _setup() -> void:
	nav.region = Rect2i(-Vector2i(ceili(half_size.x), ceili(half_size.y)), Vector2i(ceili(half_size.x), ceili(half_size.y)) * 2)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	_build_arena()


func _prepare_round() -> void:
	elapsed = 0.0
	running = false
	sudden = false
	_check_pending = false
	_last_second = -1
	for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
		hazard.reset()
		hazard.running = false
	for wall: Destructible in _walls:
		wall.restore()
	for p in players:
		p.arena_half = half_size
		p.bot_danger = _is_danger
		p.bot_path = _next_step
		p.bot_attack_chance = bot_attack_chance
		p.bot_aggression = bot_aggression
		p.bot_roam = _roam_point
	_rebuild_nav()
	_prepare_arena()
	_update_clock()


func _on_go() -> void:
	running = true
	for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
		hazard.running = true
	_on_start()


# ---------------------------------------------------------------------------
#  [ПЕРЕОПРЕДЕЛИТЬ]
# ---------------------------------------------------------------------------
func _build_arena() -> void:      # один раз: построить арену
	pass


func _prepare_arena() -> void:    # перед каждым раундом
	pass


func _on_start() -> void:
	pass


func _on_time(_delta: float) -> void:   # каждый шаг, пока идёт раунд
	pass


func _on_sudden() -> void:        # началось дополнительное время
	pass


func _on_time_up() -> void:       # дополнительное время вышло
	_finish_by_hp()


func _mark_nav() -> void:         # пометить занятые клетки
	pass


# ---------------------------------------------------------------------------
#  Часы
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	super(delta)
	if not running or round_over:
		return
	elapsed += delta
	_update_clock()
	_on_time(delta)
	if not sudden and elapsed >= round_time:
		_start_sudden()
	elif sudden and elapsed >= round_time + sudden_time:
		_on_time_up()


func _start_sudden() -> void:
	sudden = true
	_show_big_message("Дополнительное время!")
	_clear_message_later(2.0)
	Sfx.play("shrink", -4.0)
	Music.hurry(true)
	_on_sudden()


func _update_clock() -> void:
	var left := round_time - elapsed if not sudden else round_time + sudden_time - elapsed
	var seconds := ceili(maxf(left, 0.0))
	clock_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	clock_label.modulate = Color(1, 0.4, 0.35) if sudden or seconds <= 10 else Color.WHITE
	if running and seconds != _last_second and seconds <= 5 and seconds > 0:
		Sfx.play("beep", -10.0)
	_last_second = seconds


# ---------------------------------------------------------------------------
#  Выживание
# ---------------------------------------------------------------------------
# Проверяем в конце кадра, а не сразу: если двое выбыли в один и тот же момент,
# это ничья, а не победа того, кого посчитали вторым.
func _on_player_fell(_player: Player) -> void:
	if rules.respawn or round_over or _check_pending:
		return
	_check_pending = true
	_check_last_alive.call_deferred()


func _check_last_alive() -> void:
	_check_pending = false
	if round_over:
		return
	var alive := players.filter(func(p: Player) -> bool: return p.alive)
	if alive.size() <= 1:
		_stop(alive[0] if alive.size() == 1 else null)


# Время вышло, а живых несколько: побеждает тот, у кого больше здоровья.
func _finish_by_hp() -> void:
	var best: Player = null
	var tie := false
	for p in players:
		if not p.alive:
			continue
		if best == null or p.hp > best.hp + 0.01:
			best = p
			tie = false
		elif absf(p.hp - best.hp) <= 0.01:
			tie = true
	_stop(null if tie else best)


func _stop(winner: Player) -> void:
	running = false
	for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
		hazard.reset()
		hazard.running = false
	_finish_round(winner)


# ---------------------------------------------------------------------------
#  Опасность и путь для ботов
# ---------------------------------------------------------------------------
# Куда погулять: из нескольких случайных точек — самая далёкая от соперников.
func _roam_point(bot: Player) -> Vector3:
	var best := Vector3.ZERO
	var best_distance := -1.0
	for attempt in 8:
		var point := Vector3(randf_range(-1, 1) * (half_size.x - 1.8), 0, randf_range(-1, 1) * (half_size.y - 1.8))
		if nav.is_point_solid(_to_cell(point)) or _is_danger(point):
			continue
		var distance := INF
		for enemy in bot.enemies():
			distance = minf(distance, enemy.global_position.distance_to(point))
		if distance > best_distance:
			best_distance = distance
			best = point
	return best


func _is_danger(point: Vector3) -> bool:
	for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
		if hazard.threatens(point):
			return true
	return false


var _walls: Array[Destructible] = []


func add_wall(kind: String, hp: float, pos: Vector3, size: Vector3, color: Color, angle := 0.0) -> Destructible:
	var wall := Destructible.new()
	wall.setup(kind, hp, size, color)
	wall.rotation.y = angle
	$Geometry.add_child(wall)
	wall.position = pos
	wall.destroyed.connect(func(_w: Destructible) -> void: _rebuild_nav())
	_walls.append(wall)
	return wall


func _rebuild_nav() -> void:
	nav.fill_solid_region(nav.region, false)
	_mark_nav()
	for wall in _walls:
		if wall.stage != Destructible.Stage.BROKEN:
			_mark_wall(wall)


# Занять клетки, которые попадают внутрь стены (с запасом на ширину героя).
func _mark_wall(wall: Destructible) -> void:
	for x in range(nav.region.position.x, nav.region.end.x):
		for y in range(nav.region.position.y, nav.region.end.y):
			var point := _cell_center(Vector2i(x, y))
			if wall.closest_point(point).distance_to(point) < 0.55:
				nav.set_point_solid(Vector2i(x, y))


func mark_circle(center: Vector3, radius: float) -> void:
	for x in range(nav.region.position.x, nav.region.end.x):
		for y in range(nav.region.position.y, nav.region.end.y):
			if _cell_center(Vector2i(x, y)).distance_to(center) < radius:
				nav.set_point_solid(Vector2i(x, y))


func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


func _to_cell(point: Vector3) -> Vector2i:
	var cell := Vector2i(floori(point.x), floori(point.z))
	return cell.clamp(nav.region.position, nav.region.end - Vector2i.ONE)


# Куда шагнуть, чтобы прийти из from в to.
func _next_step(from: Vector3, to: Vector3) -> Vector3:
	var start := _to_cell(from)
	var goal := _to_cell(to)
	if start == goal:
		return to
	# true — если до цели не дойти, вести к ближайшей доступной клетке.
	var path := nav.get_id_path(start, goal, true)
	if path.size() < 2:
		return to
	# Смотрим на пару клеток вперёд, чтобы бот не дёргался по сетке.
	var ahead := path[mini(2, path.size() - 1)]
	return to if ahead == goal else _cell_center(ahead)

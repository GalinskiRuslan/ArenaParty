# Мини-игра "Шаткий пол": плитки под ногами изнашиваются и падают.
# Побеждает последний, кто остался наверху.
extends Minigame

const TILE_SCENE := preload("res://scenes/tile.tscn")

@export_group("Плитки")
@export_range(2, 7) var rings := 5      # сколько колец плиток вокруг центральной
@export var spacing := 1.5              # расстояние между центрами плиток
@export var wear_time := 1.0            # сколько секунд плитка выдерживает игрока
@export var shake_time := 0.5           # сколько дрожит перед падением
@export var collapse_delay := 20.0      # через сколько секунд пол рушится сам
@export var collapse_interval := 0.5    # как часто падает случайная плитка

# Dictionary — "словарь": по ключу (место в сетке) находит значение (плитку).
var tiles: Dictionary[Vector2i, Tile] = {}
var running := false
var collapsing := false
var _collapse_timer := 0.0

# Шесть соседей шестиугольника в координатах сетки.
const NEIGHBORS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]


func arena_id() -> String:
	return "tiles"


func skill_ready(op: String, player: Player, spec: Dictionary) -> bool:
	match op:
		"bridge": return not _holes_ahead(player, spec).is_empty()
		"dig": return _dig_target(player, spec) != null
	return true


func skill_bot_wants(op: String, player: Player, spec: Dictionary) -> bool:
	match op:
		"repair", "armor":
			var tile := tile_at(player.global_position)
			return tile != null and tile.wear > 0.35
		"corrode": return player.bot_target_distance() < 4.0 and player.bot_target_distance() > 2.0
	return skill_ready(op, player, spec) and randf() < 0.2


func _tiles_near(point: Vector3, radius: float) -> Array[Tile]:
	var result: Array[Tile] = []
	for tile: Tile in tiles.values():
		if Vector2(tile.position.x - point.x, tile.position.z - point.z).length() <= radius:
			result.append(tile)
	return result


func _holes_ahead(player: Player, spec: Dictionary) -> Array[Tile]:
	var holes := _tiles_near(player.global_position, spec.radius).filter(func(tile: Tile) -> bool:
		var offset := tile.position - player.global_position
		offset.y = 0.0
		return tile.state == Tile.State.GONE and player.facing.dot(offset.normalized()) > 0.3)
	holes.sort_custom(func(a: Tile, b: Tile) -> bool:
		return a.position.distance_to(player.global_position) < b.position.distance_to(player.global_position))
	return holes


func _dig_target(player: Player, spec: Dictionary) -> Tile:
	var best: Tile = null
	var best_distance: float = spec.range
	for enemy in player.enemies():
		var tile := tile_at(enemy.global_position)
		var distance := player.global_position.distance_to(enemy.global_position)
		if tile and tile.is_safe() and tile != tile_at(player.global_position) and distance < best_distance:
			best_distance = distance
			best = tile
	return best


func skill_op(op: String, player: Player, spec: Dictionary, point: Vector3, _target: Player) -> bool:
	if not running:
		return false
	match op:
		"repair", "armor":
			for tile in _tiles_near(player.global_position, spec.radius):
				if tile.is_safe():
					tile.repair(spec.get("time", 0.0))
			Sfx.play("bonus", -6.0)
		"corrode":
			for tile in _tiles_near(point, spec.radius):
				tile.add_wear(spec.amount)
			Sfx.play("splat", -4.0, 0.1)
		"bridge":
			var holes := _holes_ahead(player, spec)
			for i in mini(spec.count, holes.size()):
				holes[i].restore()
				Fx.sparkle(holes[i].position, player.data.theme_color)
			Sfx.play("bonus", -6.0)
		"dig":
			var tile := _dig_target(player, spec)
			if tile:
				Fx.beam(player.global_position + Vector3(0, 0.4, 0), tile.position + Vector3(0, 0.3, 0), player.data.theme_color)
				tile.start_shaking()
		_:
			return false
	return true


func _music() -> String:
	return "tiles"


func _intro_text() -> String:
	return "ШАТКИЙ ПОЛ\nОстанься последним на плитках"


func _go_text() -> String:
	return "Не стой на месте!"


func _arena_radius() -> float:
	return rings * spacing


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.item_weights = {"wood": 2.0, "heavy": 1.0, "bomb": 1.0, "ice": 2.0}
	result.jump_length = spacing  # прыжок — не дальше одной клетки: две дыры подряд не перелететь
	return result


func _item_point() -> Vector3:
	var solid := _solid_tiles()
	if solid.is_empty():
		return Vector3.ZERO
	var tile: Tile = solid.pick_random()
	return Vector3(tile.position.x, 0, tile.position.z)


func _setup() -> void:
	# Перебираем все клетки квадрата и берём те, что попали в шестиугольник.
	for q in range(-rings, rings + 1):
		for r in range(-rings, rings + 1):
			if absi(q + r) <= rings:
				_add_tile(Vector2i(q, r))


func _add_tile(cell: Vector2i) -> void:
	var tile := TILE_SCENE.instantiate() as Tile
	tile.cell = cell
	tile.position = cell_to_world(cell)
	tile.shake_time = shake_time
	$Floor.add_child(tile)
	tiles[cell] = tile


func _prepare_round() -> void:
	running = false
	collapsing = false
	for tile: Tile in tiles.values():
		tile.restore()
	for p in players:
		p.arena_radius = 99.0               # обычное "беги от края" тут не нужно
		p.bot_goal = _bot_goal
		p.bot_think_time = Vector2(0.1, 0.22)  # на шатком полу думать надо быстрее
		p.bot_wobble_scale = 0.25           # и бежать точнее


# Плитки парят в ночной бездне среди светящихся кристаллов.
func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.75, 1.15)
	$Water.material_override = ArenaArt.void_material(Color(0.08, 0.05, 0.2), Color(0.3, 0.14, 0.5))
	$Water.position.y = -5.5
	for i in 18:
		var angle := TAU * i / 18.0 + randf() * 0.2
		var distance := base_radius + 2.5 + randf() * 5.0
		var spot := Vector3(sin(angle) * distance, -3.0 + randf() * 2.5, cos(angle) * distance)
		ArenaArt.rock(self, spot + Vector3(0, -0.6, 0), 0.7 + randf() * 0.6, Color(0.28, 0.22, 0.42))
		ArenaArt.crystal(self, spot + Vector3(0, 0.5, 0), 0.7 + randf() * 0.8, [Color(0.45, 0.8, 1), Color(0.85, 0.5, 1), Color(0.4, 1, 0.8)][i % 3])
	ArenaArt.motes(self, Color(0.7, 0.6, 1), Vector3(10, 3, 9), 70, Vector3(0, 0.35, 0))


func _on_go() -> void:
	running = true
	var my_round := round_id
	await get_tree().create_timer(collapse_delay).timeout
	if my_round == round_id and not round_over:
		collapsing = true
		_collapse_timer = 0.0
		_show_big_message("Пол рушится!")
		_clear_message_later(2.0)
		Sfx.play("shrink", -4.0)
		Fx.shake(0.3)
		Music.hurry(true)


func _physics_process(delta: float) -> void:
	super(delta)  # сначала общая часть из minigame.gd (ящики)
	if not running or round_over:
		return

	# Изнашиваем плитки под ногами.
	for p in players:
		if p.alive and p.is_on_floor() and not p.buffs.has("light"):
			var tile := tile_at(p.global_position)
			if tile:
				# Тяжёлый герой изнашивает пол быстрее, но не больше чем на 15%.
				var weight := clampf(p.data.mass_factor, 1.0, CombatRules.MAX_MASS_WEAR)
				tile.add_wear(delta / wear_time * weight)

	if collapsing:
		_collapse_timer -= delta
		if _collapse_timer <= 0.0:
			_collapse_timer = collapse_interval
			var solid := _solid_tiles()
			if not solid.is_empty():
				solid.pick_random().start_shaking()


func _on_player_fell(_player: Player) -> void:
	var alive := players.filter(func(p: Player) -> bool: return p.alive)
	if alive.size() > 1:
		return
	running = false
	for tile: Tile in tiles.values():
		tile.calm_down()
	_finish_round(alive[0] if alive.size() == 1 else null)


# Победитель тоже может лететь вниз: он просто упал последним.
func _is_safe_place(pos: Vector3) -> bool:
	var tile := tile_at(pos)
	return pos.y > -0.3 and tile != null and tile.is_safe()


func _prepare_safe_place() -> Vector3:
	tiles[Vector2i.ZERO].restore()
	return Vector3(0, 0.1, 0)


# ---------------------------------------------------------------------------
#  Шестиугольная сетка. У каждой плитки две координаты (q, r), как у клетки
#  на шахматной доске, только оси стоят не под 90°, а под 60 градусов.
# ---------------------------------------------------------------------------
func cell_to_world(cell: Vector2i) -> Vector3:
	var x := spacing * (cell.x + cell.y * 0.5)
	var z := spacing * cell.y * sqrt(3.0) / 2.0
	return Vector3(x, -0.2, z)  # -0.2: плитка толщиной 0.4, верх ровно на нуле


# Обратно: какая плитка под этой точкой? null, если никакой.
func tile_at(pos: Vector3) -> Tile:
	return tiles.get(world_to_cell(pos))


func world_to_cell(pos: Vector3) -> Vector2i:
	var r := pos.z / (spacing * sqrt(3.0) / 2.0)
	var q := pos.x / spacing - r * 0.5
	# Округление для шестиугольников: сумма q + r + s всегда 0, поэтому
	# координату с самой большой ошибкой пересчитываем через две другие.
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


func _solid_tiles() -> Array[Tile]:
	var result: Array[Tile] = []
	for tile: Tile in tiles.values():
		if tile.is_safe():
			result.append(tile)
	return result


# ---------------------------------------------------------------------------
#  Мозг бота: поиск в ширину (BFS). Обходим плитки от своей наружу, шаг за
#  шагом, только по целым, и выбираем самую выгодную не дальше нескольких шагов.
#  Бежим к ПЕРВОЙ плитке на пути к ней. Так бот обходит дыры, а не падает в них.
# ---------------------------------------------------------------------------
func _bot_goal(bot: Player) -> Vector3:
	var start := world_to_cell(bot.global_position)
	var first_step: Dictionary[Vector2i, Vector2i] = {start: start}
	var depth: Dictionary[Vector2i, int] = {start: 0}
	var queue: Array[Vector2i] = [start]
	var best := start
	var best_score := -INF

	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell != start:
			var score := _cell_score(cell, bot) - depth[cell] * 0.35
			if score > best_score:
				best_score = score
				best = cell
		if depth[cell] >= 4:
			continue
		for offset in NEIGHBORS:
			var next := cell + offset
			if depth.has(next) or not tiles.has(next) or not tiles[next].is_safe():
				continue
			depth[next] = depth[cell] + 1
			first_step[next] = next if cell == start else first_step[cell]
			queue.append(next)

	var target := cell_to_world(first_step[best])
	return Vector3(target.x, 0, target.z)


# Насколько хороша плитка: новая, вокруг много целых, рядом нет соперников.
func _cell_score(cell: Vector2i, bot: Player) -> float:
	var score := (1.0 - tiles[cell].wear) * 2.0
	for offset in NEIGHBORS:
		var near: Tile = tiles.get(cell + offset)
		if near and near.is_safe():
			score += 0.4
	for p in players:
		if p != bot and p.alive:
			var distance := p.global_position.distance_to(tiles[cell].global_position)
			score -= maxf(2.5 - distance, 0.0) * 0.5
	return score + randf() * 0.8  # немного случайности, чтобы боты не были одинаковыми

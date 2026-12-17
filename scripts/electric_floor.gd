# Пол-электроплита: сетка плиток, часть из которых бьёт током.
# Перед каждым запуском проверяем, что безопасные плитки связаны между собой
# и от любой опасной до безопасной один шаг.
extends Hazard
class_name ElectricFloor

const COLOR := Color(1.0, 0.78, 0.15)
const GRID := 6
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var cell_size := 20.0 / GRID
var rng: RandomNumberGenerator
var cells: Dictionary[Vector2i, bool] = {}        # опасные сейчас
var _zones: Dictionary[Vector2i, HazardZone] = {}


func _build() -> void:
	hazard_id = "electric_tile"
	warning_time = 1.2
	active_time = 1.5
	damage = 15.0
	active_sound = "zap"
	for x in GRID:
		for y in GRID:
			var cell := Vector2i(x, y)
			var zone := HazardZone.rect(Vector2(cell_size, cell_size) * 0.96, COLOR)
			add_child(zone)
			zone.position = cell_center(cell) + Vector3(0, 0.04, 0)
			_zones[cell] = zone


func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x - (GRID - 1) * 0.5, 0, cell.y - (GRID - 1) * 0.5) * cell_size


func cell_at(point: Vector3) -> Vector2i:
	var local := to_local(point)
	return Vector2i(floori(local.x / cell_size + GRID * 0.5), floori(local.z / cell_size + GRID * 0.5))


func _contains(point: Vector3) -> bool:
	return cells.has(cell_at(point))


# Запустить примерно count плиток, не трогая запрещённые.
func shock(count: int, forbidden: Array[Vector2i] = []) -> void:
	if state != State.IDLE:
		return
	cells = _pick_cells(count, forbidden)
	trigger()


# Пробуем случайные наборы, пока не найдём честный. Не нашли — берём меньше плиток.
func _pick_cells(count: int, forbidden: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	while count > 0:
		for attempt in 40:
			# Когда опасных много, случайные группы рвут пол на куски. Тогда
			# наоборот: выращиваем связную безопасную дорожку, остальное — ток.
			var result := _random_groups(count, forbidden) if count < 12 else _grow_safe(count, forbidden)
			if is_fair(result):
				return result
		count -= 1
	return {}


# Группы: случайная плитка и несколько её соседей.
func _random_groups(count: int, forbidden: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	var guard := 0
	while result.size() < count and guard < 200:
		guard += 1
		var cell := Vector2i(rng.randi() % GRID, rng.randi() % GRID)
		for step in rng.randi_range(2, 4):
			if result.size() < count and _zones.has(cell) and not forbidden.has(cell):
				result[cell] = true
			cell += NEIGHBORS[rng.randi() % 4]
	return result


func _grow_safe(count: int, forbidden: Array[Vector2i]) -> Dictionary[Vector2i, bool]:
	var safe: Dictionary[Vector2i, bool] = {}
	var covered: Dictionary[Vector2i, bool] = {}
	var cell := Vector2i(rng.randi() % GRID, rng.randi() % GRID)
	while safe.size() < GRID * GRID - count:
		safe[cell] = true
		for near in _around(cell):
			covered[near] = true
		# Следующая — соседняя с дорожкой. Охотнее та, рядом с которой ещё нет спасения.
		var best := -1.0
		for old in safe:
			for offset in NEIGHBORS:
				var next := old + offset
				if not _zones.has(next) or safe.has(next):
					continue
				var score := rng.randf() * 2.0
				for near in _around(next):
					score += 0.0 if covered.has(near) else 1.0
				if score > best:
					best = score
					cell = next
	var result: Dictionary[Vector2i, bool] = {}
	for other in _zones:
		if not safe.has(other) and not forbidden.has(other):
			result[other] = true
	return result


# Сама плитка и восемь вокруг.
func _around(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			var near := cell + Vector2i(x, y)
			if _zones.has(near):
				result.append(near)
	return result


func is_fair(dangerous: Dictionary[Vector2i, bool]) -> bool:
	var safe: Array[Vector2i] = []
	for cell in _zones:
		if not dangerous.has(cell):
			safe.append(cell)
	if safe.is_empty():
		return false
	# Связность: обходим безопасные плитки в ширину от первой. Дошли до всех — связны.
	var seen: Dictionary[Vector2i, bool] = {safe[0]: true}
	var queue: Array[Vector2i] = [safe[0]]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for offset in NEIGHBORS:
			var next := cell + offset
			if _zones.has(next) and not dangerous.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	if seen.size() != safe.size():
		return false
	# Рядом с каждой опасной (хотя бы наискосок) есть безопасная: за 1.2 с успеть можно.
	for cell in dangerous:
		var escape := false
		for near in _around(cell):
			escape = escape or not dangerous.has(near)
		if not escape:
			return false
	return true


func _on_tick(_delta: float) -> void:
	if state == State.WARNING:
		for cell in cells:
			_zones[cell].show_warning(progress())


func _on_active() -> void:
	Fx.shake(0.12)
	for cell in cells:
		_zones[cell].show_active()


func _on_stop() -> void:
	for zone: HazardZone in _zones.values():
		zone.visible = false
	cells = {}


func reset() -> void:
	super()
	_on_stop()

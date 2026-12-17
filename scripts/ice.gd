# Арена "Последняя льдина": скользкий остров из 7 × 7 секций. Секции трескаются
# под весом героев, а с 45-й секунды исчезают с краёв. Упал — выбыл.
extends TimedArena

const GRID := 7

@export_group("Лёд")
@export var collapse_start := 45.0
@export var collapse_interval := 2.2

var tiles: Dictionary[Vector2i, IceTile] = {}
var _collapse_timer := 0.0
var _collapsing := false


func arena_id() -> String:
	return "ice"


func skill_bot_wants(op: String, player: Player, spec: Dictionary) -> bool:
	if op == "refreeze":
		var tile := tile_at(player.global_position)
		return tile != null and tile.load_sum > IceTile.CRACK_LOAD
	return skill_ready(op, player, spec) and randf() < 0.15


func skill_op(op: String, player: Player, spec: Dictionary, point: Vector3, _target: Player) -> bool:
	if not running:
		return false
	match op:
		"crack":
			var tile := tile_at(point)
			if tile and _can_fall(tile):
				tile.add_load(spec.amount, IceTile.BREAK_LOAD)
		"crack_around":
			for tile: IceTile in tiles.values():
				if tile != tile_at(player.global_position) and _can_fall(tile) and _flat(tile.position, point) <= spec.radius + 0.8:
					tile.add_load(spec.amount, IceTile.BREAK_LOAD)
		"refreeze":
			for tile: IceTile in tiles.values():
				if tile.is_safe() and _flat(tile.position, player.global_position) <= spec.radius + 0.8:
					tile.heal_cracks()
			Sfx.play("freeze", -5.0)
		_:
			return false
	return true


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _music() -> String:
	return "ice"


func _intro_text() -> String:
	return "ПОСЛЕДНЯЯ ЛЬДИНА\nНе упади в воду"


func _go_text() -> String:
	return "Не стой на месте!"


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.item_weights = {"snowball": 4.0, "wood": 1.0}
	result.base_grip_loss = 0.45   # сцепление 0.55 от обычного
	return result


func spawn_point(index: int) -> Vector3:
	var corner: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][index]
	return Vector3(corner.x, 0, corner.y) * 6.0


# Только на целой секции без трещин.
func _item_point() -> Vector3:
	var good: Array[IceTile] = []
	for tile: IceTile in tiles.values():
		if tile.is_safe() and tile.load_sum < IceTile.CRACK_LOAD:
			good.append(tile)
	if good.is_empty():
		return Vector3(99, 0, 99)  # некуда — _is_point_free ниже откажет
	var tile: IceTile = good[rng.randi() % good.size()]
	return Vector3(tile.position.x + rng.randf_range(-0.8, 0.8), 0, tile.position.z + rng.randf_range(-0.8, 0.8))


func _is_point_free(point: Vector3) -> bool:
	if tile_at(point) == null:
		return false
	for wall in _walls:
		if wall.stage != Destructible.Stage.BROKEN and wall.closest_point(point).distance_to(point) < 0.8:
			return false
	return super(point)


func _build_arena() -> void:
	for x in GRID:
		for y in GRID:
			var tile := IceTile.new()
			tile.cell = Vector2i(x, y)
			$Geometry.add_child(tile)
			tile.position = Vector3(x - 3, 0, y - 3) * IceTile.SIZE
			tile.changed.connect(_on_tile_changed.bind(tile))
			tiles[tile.cell] = tile
	# Ледяные блоки — временные укрытия.
	for spot: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		add_wall("ice", 30.0, Vector3(spot.x, 0, spot.y) * 3.0, Vector3(1.5, 1.3, 1.5), Color(0.5, 0.78, 0.95))


func _prepare_arena() -> void:
	_collapsing = false
	_collapse_timer = 0.0
	for tile: IceTile in tiles.values():
		tile.restore()
	for p in players:
		p.bot_think_time = Vector2(0.15, 0.35)
		p.bot_wobble_scale = 0.3
	_rebuild_nav()


func _on_tile_changed(tile: IceTile) -> void:
	# Вместе с секцией тонет и то, что на ней стоит.
	if tile.state == IceTile.State.FALLEN:
		for wall in _walls:
			if wall.stage != Destructible.Stage.BROKEN and tile_at(wall.position) == tile:
				wall.take_hit(null, wall.max_hp, "collapse")
	_rebuild_nav()


# Ледяной океан: айсберги, снежные шапки и птицы-зрители на льдинах.
func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.5, 1.12)
	$Water.material_override = ArenaArt.water_material(Color(0.07, 0.28, 0.46), Color(0.14, 0.42, 0.58), 0.0, Vector2(10.5, 10.5), 0.7)
	$Water.position.y = -1.6
	var ground := $Geometry
	for i in 12:
		var angle := TAU * i / 12.0 + 0.2
		if cos(angle) > 0.75:
			continue
		var distance := 16.5 + (i * 29 % 5) * 1.3
		var spot := Vector3(sin(angle), 0, cos(angle)) * distance + Vector3(0, -2.2, 0)
		var size := 1.4 + (i * 17 % 4) * 0.6
		ArenaArt.cone(ground, spot, size * 1.3, size * 0.35, size * 2.4, Color(0.72, 0.88, 0.97), 5)
		ArenaArt.cone(ground, spot + Vector3(size * 0.9, 0, 0.4), size * 0.8, size * 0.2, size * 1.5, Color(0.8, 0.93, 1.0), 5)
	for i in 5:
		var floe := Vector3(-14.5 + i * 7.2, -1.5, -13.6 - (i % 2) * 1.0)
		ArenaArt.cone(ground, floe, 1.7, 1.6, 0.4, Color(0.9, 0.96, 1.0), 7)
		for k in 2:
			_bird(ground, floe + Vector3(-0.5 + k * 1.0, 0.4, 0.1 * k))


# Круглая полярная птица.
func _bird(parent: Node3D, pos: Vector3) -> void:
	ArenaArt.ball(parent, pos + Vector3(0, 0.42, 0), 0.4, Color(0.18, 0.22, 0.32), 1.15)
	ArenaArt.ball(parent, pos + Vector3(0, 0.38, 0.14), 0.32, Color(0.96, 0.97, 1.0), 1.1)
	ArenaArt.ball(parent, pos + Vector3(0, 0.92, 0), 0.24, Color(0.18, 0.22, 0.32))
	ArenaArt.cone(parent, pos + Vector3(0, 0.82, 0.22), 0.07, 0.02, 0.12, Color(1.0, 0.65, 0.2), 5)


func _mark_nav() -> void:
	for x in range(nav.region.position.x, nav.region.end.x):
		for y in range(nav.region.position.y, nav.region.end.y):
			var tile := tile_at(_cell_center(Vector2i(x, y)))
			if tile == null or not tile.is_safe():
				nav.set_point_solid(Vector2i(x, y))


func tile_at(point: Vector3) -> IceTile:
	return tiles.get(Vector2i(floori((point.x + 10.5) / IceTile.SIZE), floori((point.z + 10.5) / IceTile.SIZE)))


# ---------------------------------------------------------------------------
#  Нагрузка и разрушение
# ---------------------------------------------------------------------------
func _on_time(delta: float) -> void:
	for p in players:
		if not p.alive or not p.is_on_floor():
			continue
		var tile := tile_at(p.global_position)
		if tile and _can_fall(tile):
			# Тяжёлый герой нагружает лёд сильнее, но не больше чем на 15%.
			# Если отступить почти некуда, секция держится в полтора раза дольше.
			var limit := IceTile.BREAK_LOAD * (1.5 if _safe_neighbors(tile) < 2 else 1.0)
			tile.add_load(delta * minf(p.data.mass_factor, CombatRules.MAX_MASS_WEAR), limit)

	if elapsed < collapse_start:
		return
	if not _collapsing:
		_collapsing = true
		_show_big_message("Льдина тает!")
		_clear_message_later(2.0)
		Sfx.play("shrink", -4.0)
		Music.hurry(true)
	_collapse_timer -= delta
	if _collapse_timer <= 0.0:
		_collapse_timer = collapse_interval
		_collapse_one()


# Последняя целая секция не падает никогда: в финале хоть одна опора есть.
func _can_fall(tile: IceTile) -> bool:
	if tile.state != IceTile.State.SOLID:
		return false
	return _safe_count() > 1


func _safe_count() -> int:
	var count := 0
	for tile: IceTile in tiles.values():
		if tile.is_safe():
			count += 1
	return count


func _safe_neighbors(tile: IceTile) -> int:
	var count := 0
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var near: IceTile = tiles.get(tile.cell + offset)
		if near and near.is_safe():
			count += 1
	return count


# По расписанию исчезает секция самого внешнего кольца. Выбираем такую, чтобы
# у каждого игрока осталось куда отступить — пока это возможно.
func _collapse_one() -> void:
	if _safe_count() <= 1:
		return
	for ring in [3, 2, 1, 0]:
		var candidates: Array[IceTile] = []
		for tile: IceTile in tiles.values():
			var distance := maxi(absi(tile.cell.x - 3), absi(tile.cell.y - 3))
			if distance == ring and tile.is_safe():
				candidates.append(tile)
		if candidates.is_empty():
			continue
		var start := rng.randi() % candidates.size()
		for i in candidates.size():
			var tile := candidates[(start + i) % candidates.size()]
			if _leaves_retreat(tile):
				tile.start_warning("schedule")
				return
		candidates[start].start_warning("schedule")
		return


func _leaves_retreat(tile: IceTile) -> bool:
	for p in players:
		var under := tile_at(p.global_position) if p.alive else null
		if under == null:
			continue
		var count := _safe_neighbors(under)
		var offset := under.cell - tile.cell
		if absi(offset.x) + absi(offset.y) == 1:
			count -= 1   # эта секция — сосед игрока и сейчас исчезнет
		if count < 2:
			return false
	return true


# Для ботов опасна и секция, которая вот-вот треснет окончательно.
func _is_danger(point: Vector3) -> bool:
	var tile := tile_at(point)
	if tile == null or not tile.is_standing():
		return true
	return tile.state == IceTile.State.WARNING or tile.load_sum > IceTile.BREAK_LOAD - 1.2


func _stop(winner: Player) -> void:
	for tile: IceTile in tiles.values():
		tile.calm_down()
	super(winner)


func _is_safe_place(pos: Vector3) -> bool:
	var tile := tile_at(pos)
	return pos.y > -0.3 and tile != null and tile.is_standing()


func _prepare_safe_place() -> Vector3:
	for tile: IceTile in tiles.values():
		if tile.is_standing():
			return tile.position + Vector3(0, 0.1, 0)
	tiles[Vector2i(3, 3)].restore()
	return Vector3(0, 0.1, 0)

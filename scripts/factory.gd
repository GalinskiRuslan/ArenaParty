# Арена "Безумный завод": носи энергокапсулы из центра в свой контейнер.
# Мешают конвейеры, прессы и соперники. Побеждает тот, у кого больше очков.
extends TimedArena

@export_group("Капсулы")
@export var capsule_interval := 4.0
@export var fast_interval := 3.0        # после fast_after секунд
@export var fast_after := 120.0
@export var max_capsules := 6
@export var gold_interval := 30.0
@export var reverse_interval := 30.0

const CONTAINER_RADIUS := 1.5
const CORNERS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]

var score := [0, 0, 0, 0]
var counters: Array[Label3D] = []
var belts: Array[Conveyor] = []
var presses: Array[Press] = []
var _belt_start: Array[float] = []
var _capsule_timer := 0.0
var _gold_timer := 0.0
var _reverse_timer := 0.0


func arena_id() -> String:
	return "factory"


func _capsule_for(player: Player, radius: float) -> Item:
	var best: Item = null
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.data.id == "capsule" and item.can_be_pulled() and item.flat_distance(player.global_position) < radius:
			radius = item.flat_distance(player.global_position)
			best = item
	return best


func skill_ready(op: String, player: Player, spec: Dictionary) -> bool:
	match op:
		"fetch": return player.held_item == null and _capsule_for(player, spec.radius) != null
		"reverse": return not belts[0].is_warning()
	return true


func skill_op(op: String, player: Player, spec: Dictionary, _point: Vector3, _target: Player) -> bool:
	match op:
		"reverse":
			Sfx.play("horn", -5.0)
			for belt in belts:
				belt.warn_reverse()
			return true
		"fetch":
			var capsule := _capsule_for(player, spec.radius)
			if capsule:
				Fx.beam(player.global_position + Vector3(0, 1.4, 0), capsule.global_position, player.data.theme_color)
				capsule.pull_to(player)
			return capsule != null
	return false


func _music() -> String:
	return "factory"


func _intro_text() -> String:
	return "БЕЗУМНЫЙ ЗАВОД\nНоси капсулы в контейнер своего цвета"


func _go_text() -> String:
	return "За работу!"


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.respawn = true
	result.item_weights = {"wood": 2.0, "heavy": 1.0}
	return result


func _extra_score(index: int) -> String:
	return "  очки: %d" % score[index]


func container_point(index: int) -> Vector3:
	return Vector3(CORNERS[index].x * 10.2, 0, CORNERS[index].y * 8.2)


func spawn_point(index: int) -> Vector3:
	return Vector3(CORNERS[index].x * 8.2, 0, CORNERS[index].y * 6.6)


# Ящики — не на конвейере, не под прессом и не у контейнеров.
func _item_point() -> Vector3:
	for attempt in 30:
		var point := Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-8, 8))
		if _is_good_spot(point):
			return point
	return Vector3(0, 0, 3.5)


func _is_good_spot(point: Vector3) -> bool:
	if point.length() < 2.6 or Conveyor.velocity_at(get_tree(), point) != Vector3.ZERO:
		return false
	for press in presses:
		if press.position.distance_to(point) < 2.4:
			return false
	for i in 4:
		if container_point(i).distance_to(point) < 3.2 or spawn_point(i).distance_to(point) < 2.0:
			return false
	for wall in _walls:
		if wall.stage != Destructible.Stage.BROKEN and wall.closest_point(point).distance_to(point) < 1.0:
			return false
	return true


# ---------------------------------------------------------------------------
#  Постройка
# ---------------------------------------------------------------------------
func _build_arena() -> void:
	var ground := $Geometry
	var base := ArenaKit.box(ground, Vector3(0, -0.5, 0), Vector3(24, 1.0, 20), Color(0.36, 0.33, 0.35))
	base.get_child(0).material_override = ArenaArt.floor_material(Color(0.4, 0.37, 0.39), Color(0.32, 0.3, 0.32), 5)
	# Неразрушимые бортики.
	for side in [-1.0, 1.0]:
		ArenaKit.box(ground, Vector3(0, 0.45, 10.15 * side), Vector3(24.6, 0.9, 0.3), Color(0.8, 0.45, 0.12))
		ArenaKit.box(ground, Vector3(12.15 * side, 0.45, 0), Vector3(0.3, 0.9, 20), Color(0.8, 0.45, 0.12))

	_build_generator(ground)
	for i in 4:
		_build_container(i)

	# Четыре ленты по кругу. Поворот на 180° переводит завод сам в себя.
	_add_belt(Vector3(-6.2, 0, 0), Vector2(2, 9), 0.0, 1.0)
	_add_belt(Vector3(6.2, 0, 0), Vector2(2, 9), 0.0, -1.0)
	_add_belt(Vector3(0, 0, -7.6), Vector2(2, 9), -PI / 2.0, 1.0)
	_add_belt(Vector3(0, 0, 7.6), Vector2(2, 9), -PI / 2.0, -1.0)

	# Прессы стоят на прямой дороге от генератора к каждому контейнеру.
	for i in 4:
		var press := Press.new()
		press.start_delay = 1.0 + 1.1 * i
		$Hazards.add_child(press)
		press.position = Vector3(CORNERS[i].x * 3.9, 0, CORNERS[i].y * 3.2)
		presses.append(press)

	# Деревянные барьеры: сломаете — путь короче.
	for side in [-1.0, 1.0]:
		add_wall("barrier", 30.0, Vector3(0, 0, 4.9 * side), Vector3(3.6, 1.1, 0.5), Color(0.72, 0.46, 0.24))
		add_wall("barrier", 30.0, Vector3(8.9 * side, 0, 0), Vector3(0.5, 1.1, 3.6), Color(0.72, 0.46, 0.24))
	for i in 4:
		add_wall("barrier", 30.0, Vector3(CORNERS[i].x * 8.0, 0, CORNERS[i].y * 4.6), Vector3(2.2, 1.1, 0.5), Color(0.72, 0.46, 0.24))


func _build_generator(ground: Node3D) -> void:
	ArenaKit.cylinder(ground, Vector3(0, 0.3, 0), 1.5, 0.6, Color(0.3, 0.3, 0.36))
	ArenaKit.cylinder(ground, Vector3(0, 1.1, 0), 1.0, 1.0, Color(0.85, 0.5, 0.15))
	var ring := CylinderMesh.new()
	ring.top_radius = 1.04
	ring.bottom_radius = 1.04
	ring.height = 0.3
	ArenaKit.glow(ground, Vector3(0, 1.1, 0), ring, Color(0.3, 0.85, 1.0))
	ArenaKit.cylinder(ground, Vector3(0, 1.75, 0), 0.6, 0.3, Color(0.3, 0.3, 0.36), false)


# Контейнер — круглая площадка цвета игрока с невысокой стенкой сзади.
func _build_container(index: int) -> void:
	var pos := container_point(index)
	var color: Color = Game.PLAYER_COLORS[index]
	var disc := CylinderMesh.new()
	disc.top_radius = CONTAINER_RADIUS
	disc.bottom_radius = CONTAINER_RADIUS
	disc.height = 0.06
	ArenaKit.glow($Geometry, pos + Vector3(0, 0.03, 0), disc, Color(color, 0.55))
	var rim := TorusMesh.new()
	rim.inner_radius = CONTAINER_RADIUS - 0.14
	rim.outer_radius = CONTAINER_RADIUS
	ArenaKit.glow($Geometry, pos + Vector3(0, 0.08, 0), rim, color.lightened(0.2)).scale.y = 0.4
	var post := BoxMesh.new()
	post.size = Vector3(0.5, 1.4, 0.5)
	var node := MeshInstance3D.new()
	node.mesh = post
	node.material_override = ArenaKit.toon(color)
	$Geometry.add_child(node)
	node.position = pos + Vector3(CORNERS[index].x * 1.4, 0.7, CORNERS[index].y * 1.4)


func _add_belt(pos: Vector3, size: Vector2, angle: float, direction: float) -> void:
	var belt := Conveyor.new()
	belt.setup(size, direction)
	belt.rotation.y = angle
	$Geometry.add_child(belt)
	belt.position = pos
	belts.append(belt)
	_belt_start.append(direction)


# Цех вокруг: трубы, шестерни, лампы, дым.
var _gears: Array[Node3D] = []


func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.7, 1.12)
	var ground := $Geometry
	$Water.material_override = ArenaArt.floor_material(Color(0.2, 0.16, 0.16), Color(0.14, 0.11, 0.12), 5, 0.5)
	$Water.position.y = -2.4
	for i in 7:
		var x := -15.0 + i * 5.0
		var pos := Vector3(x, 0.4 + (i % 2) * 0.9, -12.6)
		var gear := ArenaArt.gear(ground, pos, 1.3 + (i % 3) * 0.4, Color(0.5, 0.46, 0.48) if i % 2 else Color(0.8, 0.5, 0.18))
		gear.rotation.x = PI / 2.0
		gear.set_meta("speed", (1.0 if i % 2 else -1.0) * 0.9)
		_gears.append(gear)
	for side in [-1.0, 1.0]:
		ArenaArt.pipe(ground, Vector3(13.4 * side, -0.6, -12), Vector3(13.4 * side, -0.6, 11), 0.5, Color(0.55, 0.3, 0.16))
		ArenaArt.pipe(ground, Vector3(14.6 * side, 0.4, -12), Vector3(14.6 * side, 0.4, 11), 0.28, Color(0.42, 0.44, 0.5))
		for i in 4:
			var pos := Vector3(14.0 * side, 0, -9.0 + i * 6.0)
			ArenaArt.pipe(ground, pos + Vector3(0, -2.4, 0), pos + Vector3(0, 1.4, 0), 0.6, Color(0.36, 0.36, 0.42))
			if i % 2 == 0:
				ArenaArt.smoke(ground, pos + Vector3(0, 1.6, 0), Color(0.75, 0.72, 0.7, 0.35))
		for z in [-6.0, 6.0]:
			ArenaArt.lamp(ground, Vector3(11.5 * side, 3.0, z), Color(1.0, 0.7, 0.35), 8.0, 0.9)
	ArenaArt.lamp(ground, Vector3(0, 3.0, 0), Color(0.4, 0.85, 1.0), 7.0, 1.3)
	ArenaArt.motes(self, Color(1.0, 0.7, 0.3), Vector3(12, 2, 10), 45, Vector3(0.1, 0.5, 0))


func _process(delta: float) -> void:
	for gear in _gears:
		gear.rotate_object_local(Vector3.UP, gear.get_meta("speed") * delta)


func _mark_nav() -> void:
	mark_circle(Vector3.ZERO, 2.0)
	# Под прессы бот без нужды не лезет: такие клетки "дороже" (вес 3).
	for x in range(nav.region.position.x, nav.region.end.x):
		for y in range(nav.region.position.y, nav.region.end.y):
			var cell := Vector2i(x, y)
			nav.set_point_weight_scale(cell, 1.0)
			for press in presses:
				if press._contains(_cell_center(cell)):
					nav.set_point_weight_scale(cell, 3.0)


# ---------------------------------------------------------------------------
#  Раунд
# ---------------------------------------------------------------------------
func _prepare_arena() -> void:
	score = [0, 0, 0, 0]
	_capsule_timer = 0.0
	_gold_timer = gold_interval
	_reverse_timer = reverse_interval
	for i in belts.size():
		belts[i].reset(_belt_start[i])
	counters.clear()
	for p in players:
		p.bot_goal = _bot_goal
		p.bot_wobble_scale = 0.2
		p.bot_think_time = Vector2(0.2, 0.45)
		counters.append(_make_counter(p))
	for corner in CORNERS:  # хрупкие ящики у стен — для красоты
		spawn_item("fragile", Vector3(corner.x * 11.3, 0.4, corner.y * 2.6))


func _on_time(delta: float) -> void:
	_capsule_timer -= delta
	if _capsule_timer <= 0.0:
		_capsule_timer = fast_interval if elapsed >= fast_after else capsule_interval
		if _capsule_count() < max_capsules:
			_eject("capsule")
	_gold_timer -= delta
	if _gold_timer <= 0.0:
		_gold_timer = gold_interval
		if not _has_gold():
			_eject("gold_capsule")
			_show_big_message("Золотая капсула!")
			_clear_message_later(1.5)
			Sfx.play("gold", -4.0)

	_reverse_timer -= delta
	if _reverse_timer <= Conveyor.REVERSE_WARNING and not belts[0].is_warning():
		_reverse_timer = reverse_interval + Conveyor.REVERSE_WARNING
		Sfx.play("horn", -5.0)
		for belt in belts:
			belt.warn_reverse()

	_check_deliveries()


func _capsule_count() -> int:
	return _count_items(func(item: Item) -> bool: return item.data.points > 0)


func _has_gold() -> bool:
	return _count_items(func(item: Item) -> bool: return item.data.id == "gold_capsule") > 0


# Генератор выстреливает капсулу в случайную сторону.
func _eject(id: String) -> void:
	var angle := rng.randf() * TAU
	var direction := Vector3(cos(angle), 0, sin(angle))
	var item := spawn_item(id, Vector3(0, 2.2, 0) + direction * 1.7)
	item.velocity = direction * rng.randf_range(3.0, 5.0) + Vector3(0, 4.5, 0)
	Fx.sparkle(item.global_position, item.data.color)
	Sfx.play("pop", -10.0, 0.1)


# Доставка: капсула в руках хозяина контейнера или брошена им туда.
func _check_deliveries() -> void:
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.data.points == 0 or item.state == Item.State.BROKEN or not is_instance_valid(item.holder):
			continue
		if item.state == Item.State.THROWN or item.state == Item.State.PULLED:
			continue
		var index := item.holder.player_index
		var point := item.holder.global_position if item.state == Item.State.HELD else item.global_position
		if item.holder.alive and point.distance_to(container_point(index)) <= CONTAINER_RADIUS + 0.3:
			_deliver(item, item.holder)
			if round_over:
				return


func _deliver(item: Item, player: Player) -> void:
	var points := item.data.points
	item.consume()  # состояние сразу BROKEN: второй раз ту же капсулу не засчитать
	var i := player.player_index
	score[i] += points
	Telemetry.log_event("resource_delivered", player, {"item": item.data.id, "points": points})
	Sfx.play("gold" if points > 1 else "deliver", -5.0, 0.05)
	Fx.sparkle(container_point(i) + Vector3(0, 1, 0), player.color)
	Fx.pulse(container_point(i), CONTAINER_RADIUS, player.color)
	Fx.popup(container_point(i) + Vector3(0, 1.6, 0), "+%d" % points, player.color)
	counters[i].text = str(score[i])
	_update_score()
	if sudden:
		_stop(player)  # решающая капсула


func _leaders() -> Array[Player]:
	var top: int = score.max()
	var result: Array[Player] = []
	for p in players:
		if score[p.player_index] == top:
			result.append(p)
	return result


# Время вышло. Есть единственный лидер — он победил, иначе решает первая капсула.
func _start_sudden() -> void:
	var best := _leaders()
	if best.size() == 1:
		_stop(best[0])
	else:
		super()


func _on_sudden() -> void:
	_show_big_message("Решает первая капсула!")
	_clear_message_later(2.0)


func _on_time_up() -> void:
	_stop(null)


func _is_safe_place(_pos: Vector3) -> bool:
	return true


func _on_player_fell(player: Player) -> void:
	if round_over:
		return
	var my_round := round_id
	await get_tree().create_timer(CombatRules.RESPAWN_DELAY).timeout
	if my_round == round_id and not round_over and not player.alive:
		player.respawn(spawn_point(player.player_index) + Vector3(0, 3, 0), CombatRules.SPAWN_PROTECTION)


func _prepare_safe_place() -> Vector3:
	return Vector3(0, 0.1, 3.5)


# ---------------------------------------------------------------------------
#  Боты
# ---------------------------------------------------------------------------
func _bot_goal(bot: Player) -> Vector3:
	if is_instance_valid(bot.held_item) and bot.held_item.data.points > 0:
		return container_point(bot.player_index)
	# Если рядом несут капсулу — отобрать.
	for enemy in bot.enemies():
		if is_instance_valid(enemy.held_item) and enemy.held_item.data.points > 0 \
				and enemy.global_position.distance_to(bot.global_position) < 4.0:
			return enemy.global_position
	# Капсул нет — ждать у генератора со своей стороны, чтобы места были равны.
	var best := container_point(bot.player_index).normalized() * 3.0
	var best_cost := INF
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.data.points == 0 or not item.is_on_ground():
			continue
		var cost := bot.global_position.distance_to(item.global_position) - (5.0 if item.data.points > 1 else 0.0)
		# Если к капсуле кто-то намного ближе — она менее привлекательна.
		for enemy in bot.enemies():
			if enemy.global_position.distance_to(item.global_position) + 1.5 < bot.global_position.distance_to(item.global_position):
				cost += 3.0
		if cost < best_cost:
			best_cost = cost
			best = item.global_position
	return best


func _make_counter(player: Player) -> Label3D:
	var label := Label3D.new()
	label.text = "0"
	label.font_size = 96
	label.outline_size = 24
	label.pixel_size = 0.009
	label.modulate = player.color.lightened(0.4)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0, 3.6, 0)
	player.add_child(label)
	return label

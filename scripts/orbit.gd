# Мини-игра "Орбита": станция в космосе, пол из металлических плит.
# Пол ломает ТОЛЬКО динамит: взрыв выбивает плиты, и кто окажется над дырой — падает.
# Ходить по плитам можно сколько угодно. Последний на станции побеждает.
#   Динамит: бросили — горит фитиль, потом взрыв выбивает пол вокруг.
#   Гремучий ящик: взрывается от касания, от попавшего в него ящика или от взрыва рядом.
#   Пол он не ломает — только ранит и отбрасывает.
#   Оружие лежит на полу: бьёт сильнее кулака, но ломается.
extends Minigame

const SPACING := 1.5          # шаг сетки плит

@export_group("Станция")
@export_range(3, 9) var half_cells := 6   # сетка (2*6+1) x (2*6+1) = 13 x 13 плит
@export var corner_cut := 99              # срезать углы (99 — не срезать: арена квадратная)
@export var rain_delay := 60.0            # через сколько секунд начинается динамитный дождь
@export var weapon_interval := 5.0
@export var max_weapons := 4

var plates: Dictionary[Vector2i, Plate] = {}
var running := false
var raining := false   # динамитный дождь: ящики падают чаще, и почти все — динамит
var _weapon_timer := 0.0


func arena_id() -> String:
	return "orbit"


func _music() -> String:
	return "overload"


func _intro_text() -> String:
	return "ОРБИТА\nВыбей пол из-под соперников!\n%s — поднять и бросить ящик" % Game.key_name(0, "grab")


func _go_text() -> String:
	return "Ломай станцию!"


func _arena_radius() -> float:
	return half_cells * SPACING + 0.75


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.fist_damage_scale = 0.7
	result.item_weights = {"cargo": 2.5, "steel": 1.5, "dynamite": 3.0, "volatile": 1.3}
	return result


func _setup() -> void:
	void_below = true
	item_interval = 1.3
	max_items = 12
	for x in range(-half_cells, half_cells + 1):
		for z in range(-half_cells, half_cells + 1):
			if absi(x) + absi(z) <= corner_cut:
				_add_plate(Vector2i(x, z))
	_add_walls()


# Стены по краям: с края станции не упасть, падают только в дыры.
func _add_walls() -> void:
	var edge := half_cells * SPACING + Plate.SIZE * 0.5   # где кончаются крайние плиты
	var length := edge * 2.0 + 0.6
	for side in 4:
		var along_x := side < 2
		var side_sign := 1.0 if side % 2 == 0 else -1.0
		var pos := Vector3(0, 0.45, side_sign * (edge + 0.15)) if along_x else Vector3(side_sign * (edge + 0.15), 0.45, 0)
		var size := Vector3(length, 0.9, 0.3) if along_x else Vector3(0.3, 0.9, length)
		ArenaKit.box(self, pos, size, Color(0.36, 0.4, 0.5))
		# Светящаяся полоса по верху стены.
		var strip := BoxMesh.new()
		strip.size = Vector3(size.x, 0.08, size.z)
		ArenaKit.glow(self, pos + Vector3(0, 0.49, 0), strip, Color(0.3, 0.85, 1.0))


func _add_plate(cell: Vector2i) -> void:
	var plate := Plate.new()
	plate.cell = cell
	plate.position = Vector3(cell.x * SPACING, -Plate.THICK * 0.5, cell.y * SPACING)
	$Floor.add_child(plate)
	# Шахматный порядок: соседние плиты чуть разного оттенка, так сетку видно лучше.
	if (cell.x + cell.y) % 2 == 0:
		plate.set_colors(Color(0.6, 0.65, 0.75), Color(0.46, 0.5, 0.62), Color(0.3, 0.85, 1.0))
	else:
		plate.set_colors(Color(0.52, 0.56, 0.68), Color(0.4, 0.43, 0.55), Color(0.3, 0.85, 1.0))
	plates[cell] = plate


func plate_at(pos: Vector3) -> Plate:
	var cell := Vector2i(roundi(pos.x / SPACING), roundi(pos.z / SPACING))
	var plate: Plate = plates.get(cell)
	if plate == null:
		return null
	var offset := pos - plate.global_position
	if absf(offset.x) > Plate.SIZE * 0.5 + 0.02 or absf(offset.z) > Plate.SIZE * 0.5 + 0.02:
		return null
	return plate


func _solid_plates(max_distance := 99.0) -> Array[Plate]:
	var result: Array[Plate] = []
	for plate: Plate in plates.values():
		var flat := Vector2(plate.position.x, plate.position.z)
		if plate.is_safe() and flat.length() <= max_distance:
			result.append(plate)
	return result


func _prepare_round() -> void:
	running = false
	raining = false
	rules.item_weights = _rules().item_weights  # после дождя вернуть обычный набор ящиков
	item_interval = 1.3
	max_items = 12
	_item_timer = 0.3         # первые ящики сразу после старта
	_weapon_timer = 1.5
	for plate: Plate in plates.values():
		plate.restore()
	for p in players:
		p.bot_danger = _bot_danger
		p.bot_think_time = Vector2(0.15, 0.35)
		p.bot_wobble_scale = 0.35
		p.bot_aggression = 0.5             # чаще ищет ящики, чем лезет в драку
		p.bot_attack_chance = 0.045
		p.bot_item_reach = Vector2(6.0, 9.0)  # ящики здесь важнее кулаков
		# Арена квадратная: до края считаем по прямоугольнику, а не по кругу.
		p.arena_half = Vector2(base_radius, base_radius)
		p.bot_roam = _bot_roam


# Станция над планетой: звёзды, фермы под плитами, обломки вокруг.
func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.85, 1.15)
	# Затенение углов (SSAO) рисовало на звёздном фоне тёмные пятна: здесь оно не нужно.
	$WorldEnvironment.environment.ssao_enabled = false
	# Под станцией просто чёрный космос со звёздами (узор "бездны" здесь давал пятна).
	$Water.visible = false
	var stars := ArenaArt.motes(self, Color(0.9, 0.92, 1.0), Vector3(60, 1, 55), 600, Vector3(0, 0, 0.02))
	stars.position = Vector3(0, -22, -10)
	# Планета далеко внизу. Свой шейдер: облака, свет с одной стороны, атмосфера.
	var globe := SphereMesh.new()
	globe.radius = 9.0
	globe.height = 18.0
	globe.radial_segments = 64
	globe.rings = 32
	var look := ShaderMaterial.new()
	look.shader = preload("res://models/planet.gdshader")
	var planet := ArenaArt.mesh(self, globe, Vector3(-9, -16, -16), look, false)
	var halo := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 9.6
	shell.height = 19.2
	halo.mesh = shell
	var air := StandardMaterial3D.new()
	air.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	air.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	air.albedo_color = Color(0.4, 0.7, 1.0, 0.18)
	air.cull_mode = BaseMaterial3D.CULL_FRONT
	halo.material_override = air
	planet.add_child(halo)
	# Фермы под полом: их видно сквозь дыры.
	var steel := Color(0.3, 0.32, 0.4)
	for i in range(-half_cells, half_cells + 1, 2):
		var reach := float(half_cells) * SPACING
		ArenaArt.pipe(self, Vector3(i * SPACING, -0.9, -reach), Vector3(i * SPACING, -0.9, reach), 0.09, steel)
		ArenaArt.pipe(self, Vector3(-reach, -1.3, i * SPACING), Vector3(reach, -1.3, i * SPACING), 0.09, steel)
	# Солнечные батареи и антенны по углам станции.
	for corner in 4:
		var angle := TAU * corner / 4.0 + PI * 0.25
		var base := Vector3(cos(angle), 0, sin(angle)) * (base_radius * 1.42 + 1.0)
		var edge_point := Vector3(signf(base.x), 0, signf(base.z)) * (base_radius - 0.6)
		ArenaArt.pipe(self, edge_point + Vector3(0, -0.9, 0), base + Vector3(0, -1.6, 0), 0.08, steel)
		var panel := ArenaKit.box(self, base + Vector3(0, -1.6, 0), Vector3(2.4, 0.06, 1.4), Color(0.15, 0.25, 0.6), false)
		panel.rotation.y = -angle
		for mesh: MeshInstance3D in panel.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ArenaArt.lamp(self, edge_point + Vector3(0, 0.6, 0), Color(0.4, 0.8, 1.0), 4.0, 0.6)
	# Обломки и звёздная пыль.
	# Обломки: только по бокам и сзади, перед камерой они бы закрывали арену.
	for i in 12:
		var angle := PI * 0.6 + PI * 0.8 * i / 11.0 + randf() * 0.15
		var distance := base_radius * 1.42 + 2.0 + randf() * 5.0
		ArenaArt.rock(self, Vector3(sin(angle) * distance, -3.5 + randf() * 3.0, cos(angle) * distance), 0.4 + randf() * 0.5, Color(0.42, 0.4, 0.5))
	ArenaArt.motes(self, Color(0.75, 0.85, 1.0), Vector3(16, 4, 14), 120, Vector3(0.1, 0.05, 0.25))


func _on_go() -> void:
	running = true
	var my_round := round_id
	await get_tree().create_timer(rain_delay).timeout
	if my_round != round_id or round_over:
		return
	# Затянулось — с неба сыплется динамит. Пол по-прежнему ломает только он.
	raining = true
	rules.item_weights = {"dynamite": 6.0, "cargo": 1.0, "volatile": 1.0}
	item_interval = 0.7
	max_items = 18
	_show_big_message("Динамитный дождь!")
	_clear_message_later(2.0)
	Sfx.play("shrink", -4.0)
	Fx.shake(0.3)
	Music.hurry(true)


func _physics_process(delta: float) -> void:
	super(delta)  # общая часть: ящики падают с неба
	if not running or round_over:
		return
	_weapon_timer -= delta
	if _weapon_timer <= 0.0:
		_weapon_timer = weapon_interval
		if get_tree().get_nodes_in_group("weapons").size() < max_weapons:
			_drop_weapon()


func _drop_weapon() -> void:
	for attempt in 10:
		var point := _item_point()
		if _is_point_free(point):
			var weapon := Weapon.new()
			weapon.setup(Weapon.KIND_IDS[rng.randi() % Weapon.KIND_IDS.size()])
			add_child(weapon)
			weapon.global_position = point + Vector3(0, 8, 0)
			return


func _item_point() -> Vector3:
	var solid := _solid_plates(base_radius - 1.6)
	if solid.is_empty():
		solid = _solid_plates()
	if solid.is_empty():
		return Vector3.ZERO
	var plate: Plate = solid[rng.randi() % solid.size()]
	return Vector3(plate.position.x, 0, plate.position.z)


func _on_player_fell(_player: Player) -> void:
	var alive := players.filter(func(p: Player) -> bool: return p.alive)
	if alive.size() > 1:
		return
	running = false
	for plate: Plate in plates.values():
		plate.calm_down()
	_finish_round(alive[0] if alive.size() == 1 else null)


func _is_safe_place(pos: Vector3) -> bool:
	var plate := plate_at(pos)
	return pos.y > -0.3 and plate != null and plate.is_safe()


func _prepare_safe_place() -> Vector3:
	plates[Vector2i.ZERO].restore()
	return Vector3(0, 0.1, 0)


# ---------------------------------------------------------------------------
#  Боты: опасно там, где нет целой плиты, рядом гремучий ящик или горит фитиль.
# ---------------------------------------------------------------------------
func _bot_danger(point: Vector3) -> bool:
	var plate := plate_at(point)
	if plate == null or not plate.is_safe():
		return true
	for item: Item in get_tree().get_nodes_in_group("items"):
		var offset := item.global_position - point
		var flat := Vector2(offset.x, offset.z).length()
		if item.data.touch_trigger and flat < 1.15:
			return true
		if item.is_armed() and flat < item.data.radius + 0.4:
			return true
	return false


func _bot_roam(bot: Player) -> Vector3:
	var solid := _solid_plates(base_radius - 2.0)
	if solid.is_empty():
		return bot.global_position
	var plate: Plate = solid.pick_random()
	return Vector3(plate.position.x, 0, plate.position.z)


# ---------------------------------------------------------------------------
#  Умения арены
# ---------------------------------------------------------------------------
func skill_ready(op: String, player: Player, spec: Dictionary) -> bool:
	match op:
		"detonate": return not _armed_near(player.global_position, spec.radius).is_empty()
		"weld": return not _weld_targets(player, spec).is_empty()
		"bridge": return not _holes_ahead(player, spec).is_empty()
		"conjure": return player.held_item == null and not player.lifting()
	return true


func skill_bot_wants(op: String, player: Player, spec: Dictionary) -> bool:
	match op:
		"detonate":
			# Взорвать, когда фитиль горит возле врага, а сам бот далеко.
			for item in _armed_near(player.global_position, spec.radius):
				var near_enemy := player.enemies().any(func(e: Player) -> bool:
					return e.global_position.distance_to(item.global_position) < item.data.radius)
				if near_enemy and player.global_position.distance_to(item.global_position) > item.data.radius + 0.5:
					return true
			return false
		"weld":
			var plate := plate_at(player.global_position)
			return plate != null and plate.hp < Plate.MAX_HP
		"bridge": return skill_ready(op, player, spec) and randf() < 0.2
		"conjure": return skill_ready(op, player, spec) and player.bot_target_distance() < 8.0
	return randf() < 0.15


func _armed_near(point: Vector3, radius: float) -> Array[Item]:
	var result: Array[Item] = []
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.is_armed() and item.global_position.distance_to(point) < radius:
			result.append(item)
	return result


func _weld_targets(player: Player, spec: Dictionary) -> Array[Plate]:
	var result: Array[Plate] = []
	for plate: Plate in plates.values():
		var offset := plate.global_position - player.global_position
		offset.y = 0.0
		if offset.length() <= spec.radius and (plate.state == Plate.State.GONE and not _hole_occupied(plate) or plate.state == Plate.State.SOLID and plate.hp < Plate.MAX_HP):
			result.append(plate)
	return result


# В дыре кто-то падает? Тогда плиту возвращать нельзя: она появилась бы
# прямо внутри героя, и он бы застрял.
func _hole_occupied(plate: Plate) -> bool:
	for p in players:
		var offset := p.global_position - plate.global_position
		# Стоящий на краю соседней плиты не мешает — только тот, кто уже провалился ниже пола.
		if p.alive and absf(offset.x) < Plate.SIZE * 0.5 + 0.4 and absf(offset.z) < Plate.SIZE * 0.5 + 0.4 and p.global_position.y < -0.1:
			return true
	return false


func _holes_ahead(player: Player, spec: Dictionary) -> Array[Plate]:
	var holes: Array[Plate] = []
	for plate: Plate in plates.values():
		var offset := plate.global_position - player.global_position
		offset.y = 0.0
		if plate.state == Plate.State.GONE and offset.length() <= spec.radius and player.facing.dot(offset.normalized()) > 0.3 				and not _hole_occupied(plate):
			holes.append(plate)
	holes.sort_custom(func(a: Plate, b: Plate) -> bool:
		return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	return holes


func skill_op(op: String, player: Player, spec: Dictionary, point: Vector3, target: Player) -> bool:
	if not running:
		return false
	match op:
		"detonate":
			for item in _armed_near(player.global_position, spec.radius):
				Fx.beam(player.global_position + Vector3(0, 1.2, 0), item.global_position, player.data.theme_color)
				item.fuse_left = minf(item.fuse_left, 0.05)
			Sfx.play("charge", -6.0, 0.1)
		"weld":
			var holes := 0
			for plate in _weld_targets(player, spec):
				if plate.state == Plate.State.GONE:
					if holes >= spec.count:
						continue
					holes += 1
					plate.restore()
				plate.repair()
				Fx.sparkle(plate.global_position + Vector3(0, 0.3, 0), Color(1, 0.75, 0.3))
			Sfx.play("bonus", -6.0)
		"bridge":
			var holes := _holes_ahead(player, spec)
			for i in mini(spec.count, holes.size()):
				holes[i].restore()
				Fx.sparkle(holes[i].global_position, player.data.theme_color)
			Sfx.play("bonus", -6.0)
		"conjure":
			if not skill_ready(op, player, spec):
				return false
			var stick := spawn_item(spec.item, player.global_position + Vector3(0, 2.7, 0))
			stick.give_to(player)
			Fx.sparkle(player.global_position + Vector3(0, 2.6, 0), player.data.theme_color)
		"disarm":
			if target == null:
				return false
			# Лис выхватывает оружие, а если его нет — выбивает ящик из рук.
			if target.weapon and player.weapon == null:
				var weapon := target.weapon
				target.weapon = null
				weapon.give_to(player)
			elif target.held_item:
				target.drop_item()
			else:
				return false
			Sfx.play("pull", -5.0, 0.1)
		_:
			return false
	return true

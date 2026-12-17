# Арена "Перегрузка": лаборатория с реактором. Плитки пола бьют током,
# реактор пускает волну, по бокам — излучатели. Побеждает последний живой.
extends TimedArena

const CELL := 20.0 / 6.0

@export_group("Опасности")
@export var shock_interval := 6.0
@export var wave_interval := 25.0
@export var emitter_interval := 9.0

var floor_hazard: ElectricFloor
var wave: ReactorWave
var emitters: Array[Emitter] = []
var _shock_timer := 0.0
var _wave_timer := 0.0
var _emitter_timer := 0.0
var _first_shock := true
var _level := 0
var _core_material: StandardMaterial3D


func arena_id() -> String:
	return "overload"


func _idle_emitter(player: Player) -> Emitter:
	var best: Emitter = null
	for emitter in emitters:
		if emitter.state == Hazard.State.IDLE and (best == null or emitter.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = emitter
	return best


func skill_ready(op: String, player: Player, _spec: Dictionary) -> bool:
	return op != "fire_emitter" or _idle_emitter(player) != null


func skill_op(op: String, player: Player, _spec: Dictionary, _point: Vector3, _target: Player) -> bool:
	if op != "fire_emitter":
		return false
	var emitter := _idle_emitter(player)
	if emitter:
		Fx.beam(player.global_position + Vector3(0, 1.4, 0), emitter.global_position + Vector3(0, 1, 0), player.data.theme_color)
		Sfx.play("glitch", -4.0)
		emitter.trigger()   # сначала, как обычно, секунда предупреждения
	return emitter != null


func _music() -> String:
	return "overload"


func _intro_text() -> String:
	return "ПЕРЕГРУЗКА\nОстанься последним живым"


func _go_text() -> String:
	return "Следи за полом!"


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.item_weights = {"wood": 1.0}
	return result


func spawn_point(index: int) -> Vector3:
	var corner: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][index]
	return Vector3(corner.x, 0, corner.y) * CELL * 1.5


func _item_point() -> Vector3:
	for attempt in 20:
		var point := Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
		if point.length() > 3.0:
			return point
	return Vector3(5, 0, 0)


# ---------------------------------------------------------------------------
#  Постройка
# ---------------------------------------------------------------------------
func _build_arena() -> void:
	var ground := $Geometry
	ArenaKit.box(ground, Vector3(0, -0.55, 0), Vector3(20, 1.0, 20), Color(0.16, 0.18, 0.27))
	# Плитки — только картинка, пол под ними сплошной.
	for x in 6:
		for y in 6:
			var tile := BoxMesh.new()
			tile.size = Vector3(CELL - 0.14, 0.1, CELL - 0.14)
			var node := MeshInstance3D.new()
			node.mesh = tile
			node.material_override = ArenaArt.floor_material(Color(0.34, 0.38, 0.5) if (x + y) % 2 else Color(0.28, 0.32, 0.44), Color(0.25, 0.28, 0.4), 0)
			ground.add_child(node)
			node.position = Vector3((x - 2.5) * CELL, -0.05, (y - 2.5) * CELL)
	# Кабельные трассы от реактора к краям.
	for i in 4:
		var cable := BoxMesh.new()
		cable.size = Vector3(0.22, 0.04, 8.2)
		var line := ArenaKit.glow(ground, Vector3.ZERO, cable, Color(0.15, 0.75, 0.95, 0.75))
		line.rotation.y = PI / 2.0 * i
		line.position = line.basis.z * -5.8 + Vector3(0, 0.015, 0)

	_build_reactor(ground)

	# Перила по краям: по шесть секций на сторону. Сломаете — можно столкнуть вниз.
	for side in 4:
		var turn := Basis(Vector3.UP, PI / 2.0 * side)
		for i in 6:
			add_wall("rail", 25.0, turn * Vector3((i - 2.5) * CELL, 0, -9.85), Vector3(CELL - 0.05, 0.85, 0.3),
				Color(0.95, 0.75, 0.15), PI / 2.0 * side)
		# Излучатель стоит снаружи, луч идёт через всю арену мимо реактора.
		var emitter := Emitter.new()
		emitter.rotation.y = PI / 2.0 * side + PI
		$Hazards.add_child(emitter)
		emitter.position = turn * Vector3(CELL * 1.5, 0, -10.7)
		emitters.append(emitter)

	floor_hazard = ElectricFloor.new()
	floor_hazard.rng = rng
	$Hazards.add_child(floor_hazard)
	wave = ReactorWave.new()
	$Hazards.add_child(wave)
	wave.warning_started.connect(func() -> void: _pulse_core(wave.warning_time))


func _build_reactor(ground: Node3D) -> void:
	ArenaKit.cylinder(ground, Vector3(0, 0.25, 0), 1.6, 0.5, Color(0.28, 0.3, 0.4))
	ArenaKit.cylinder(ground, Vector3(0, 1.3, 0), 1.05, 1.8, Color(0.5, 0.54, 0.68))
	ArenaKit.cylinder(ground, Vector3(0, 2.3, 0), 1.3, 0.25, Color(0.28, 0.3, 0.4), false)
	var core := CylinderMesh.new()
	core.top_radius = 1.09
	core.bottom_radius = 1.09
	core.height = 0.7
	_core_material = ArenaKit.glow(ground, Vector3(0, 1.35, 0), core, Color(0.2, 0.85, 1.0)).material_override
	var ball := SphereMesh.new()
	ball.radius = 0.55
	ball.height = 1.1
	ArenaKit.glow(ground, Vector3(0, 2.7, 0), ball, Color(0.45, 0.95, 1.0))


# Перед волной реактор раскаляется добела.
func _pulse_core(time: float) -> void:
	var tween := create_tween()
	tween.tween_property(_core_material, "albedo_color", Color(1, 1, 1), time)
	tween.tween_property(_core_material, "albedo_color", Color(0.2, 0.85, 1.0), 0.6)


# Лаборатория вокруг: серверные стойки, трубы, экраны.
func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.9, 1.1)
	$Water.material_override = ArenaArt.void_material(Color(0.03, 0.04, 0.09), Color(0.08, 0.12, 0.26), 0.35)
	var ground := $Geometry
	# Нижний ярус: пол зала глубоко внизу.
	for i in 14:
		var x := -16.9 + i * 2.6
		var height := 2.6 + (i * 37 % 5) * 0.5
		_rack(ground, Vector3(x, 0, -14.6), height, 0.0)
	for side in [-1.0, 1.0]:
		for i in 6:
			_rack(ground, Vector3(15.2 * side, 0, -11.0 + i * 3.4), 2.4 + (i * 53 % 4) * 0.5, PI / 2.0)
		ArenaArt.pipe(ground, Vector3(12.6 * side, -1.6, -13), Vector3(12.6 * side, -1.6, 12), 0.45, Color(0.35, 0.38, 0.48))
		ArenaArt.pipe(ground, Vector3(13.6 * side, -1.0, -13), Vector3(13.6 * side, -1.0, 12), 0.22, Color(0.75, 0.5, 0.2))
		ArenaArt.lamp(ground, Vector3(11 * side, 4, -9), Color(0.4, 0.8, 1.0), 12.0, 1.2)
	ArenaArt.lamp(ground, Vector3(0, 3.2, 0), Color(0.35, 0.9, 1.0), 9.0, 2.0)
	ArenaArt.motes(self, Color(0.5, 0.9, 1), Vector3(10, 3, 10), 50, Vector3(0, 0.4, 0))


# Серверная стойка с мигающими огоньками.
func _rack(parent: Node3D, pos: Vector3, height: float, angle: float) -> void:
	var rack := Node3D.new()
	parent.add_child(rack)
	rack.position = pos + Vector3(0, -3.2, 0)
	rack.rotation.y = angle
	ArenaKit.box(rack, Vector3(0, height * 0.5, 0), Vector3(2.2, height, 1.4), Color(0.2, 0.22, 0.32), false)
	for i in int(height / 0.55):
		var light := BoxMesh.new()
		light.size = Vector3(1.5, 0.08, 0.06)
		var color: Color = [Color(0.2, 0.9, 1.0), Color(0.3, 1.0, 0.6), Color(1.0, 0.45, 0.7)][(i + int(absf(pos.x) * 3.0)) % 3]
		var node := ArenaArt.mesh(rack, light, Vector3(0, 0.45 + i * 0.55, 0.72), Fx.glow_material(color, 1.6), false)
		node.scale.x = 0.4 + float((i * 31 + int(absf(pos.z))) % 6) * 0.1


func _mark_nav() -> void:
	mark_circle(Vector3.ZERO, 2.1)


# ---------------------------------------------------------------------------
#  Расписание
# ---------------------------------------------------------------------------
func _prepare_arena() -> void:
	_shock_timer = 3.0
	_wave_timer = wave_interval
	_emitter_timer = emitter_interval
	_first_shock = true
	_level = 0
	for i in 4:  # хрупкие ящики по углам — для красоты
		spawn_item("fragile", spawn_point(i).normalized() * 12.6 + Vector3(0, 0.4, 0))


# Сколько плиток под током. Растёт на 60-й и 110-й секунде и в дополнительное время.
func _tile_count() -> int:
	if sudden:
		return 22 if elapsed < round_time + 15.0 else 24
	if elapsed >= 110.0:
		return 18
	return 13 if elapsed >= 60.0 else 8


func _on_time(delta: float) -> void:
	_announce_level()
	_shock_timer -= delta
	if _shock_timer <= 0.0:
		_shock_timer = shock_interval if not sudden else 3.5
		var forbidden: Array[Vector2i] = []
		if _first_shock:
			# В первый раз плитки стартов не трогаем.
			for p in players:
				forbidden.append(floor_hazard.cell_at(p.global_position))
			_first_shock = false
		floor_hazard.shock(_tile_count(), forbidden)

	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_wave_timer = wave_interval if not sudden else 10.0
		wave.trigger()

	_emitter_timer -= delta
	if _emitter_timer <= 0.0:
		_emitter_timer = emitter_interval
		var order := [0, 1, 2, 3]
		for i in range(3, 0, -1):  # перемешиваем генератором матча
			var j := rng.randi_range(0, i)
			var keep: int = order[i]
			order[i] = order[j]
			order[j] = keep
		for i in mini(1 + _level, 4):
			emitters[order[i]].trigger()


func _announce_level() -> void:
	var level := 2 if elapsed >= 110.0 else 1 if elapsed >= 60.0 else 0
	if level > _level:
		_level = level
		_show_big_message("Напряжение растёт!")
		_clear_message_later(1.5)
		Sfx.play("shrink", -6.0)


func _on_sudden() -> void:
	_level = 3


func _prepare_safe_place() -> Vector3:
	return Vector3(0, 0.1, 4)

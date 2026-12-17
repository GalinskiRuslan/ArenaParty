# Арена "Бои": ринг без пропасти. Серии ударов, блок, перекат, здоровье.
# Побеждает последний на ногах. Затянулось — огненное кольцо сжимается.
extends TimedArena

const RADIUS := 8.5

@export_group("Огненное кольцо")
@export var min_ring := 1.6

var ring: FireRing
var _crowd: Array[Node3D] = []
var _crowd_time := 0.0
var _cheer := 0.0


func arena_id() -> String:
	return "fight"


func _music() -> String:
	return "sumo"


func _intro_text() -> String:
	return "БОИ\nУдар ×3 — серия  ·  %s — блок, на бегу — перекат" % Game.key_name(0, "guard")


func _go_text() -> String:
	return "Бой!"


func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.combat = true
	result.item_weights = {"wood": 2.0, "heavy": 1.0, "bomb": 1.0}
	return result


func _arena_radius() -> float:
	return RADIUS


func spawn_point(index: int) -> Vector3:
	var angle := TAU * index / 4.0 + PI / 4.0
	return Vector3(cos(angle), 0.0, sin(angle)) * RADIUS * 0.62


func _item_point() -> Vector3:
	var limit := (ring.radius if ring.running else RADIUS) - 1.5
	var angle := rng.randf() * TAU
	return Vector3(cos(angle), 0, sin(angle)) * sqrt(rng.randf()) * maxf(limit, 0.5)


func _is_point_free(point: Vector3) -> bool:
	for pillar in _pillars():
		if pillar.distance_to(point) < 1.4:
			return false
	return super(point)


func _pillars() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for i in 4:
		result.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0) * 4.6)
	return result


# ---------------------------------------------------------------------------
#  Постройка
# ---------------------------------------------------------------------------
func _build_arena() -> void:
	var ground := $Geometry
	ArenaKit.cylinder(ground, Vector3(0, -0.5, 0), RADIUS + 0.6, 1.0, Color(0.3, 0.24, 0.26))
	ArenaArt.disc(ground, RADIUS + 0.3, ArenaArt.floor_material(Color(0.62, 0.5, 0.38), Color(0.48, 0.37, 0.28), 1))
	# Круглая стена из 16 секций.
	for i in 16:
		var angle := TAU * i / 16.0
		var wall := ArenaKit.box(ground, Vector3(sin(angle), 0, cos(angle)) * (RADIUS + 0.2) + Vector3(0, 0.55, 0),
			Vector3(3.5, 1.1, 0.5), Color(0.5, 0.16, 0.18) if i % 2 else Color(0.72, 0.62, 0.5))
		wall.rotation.y = angle
	for point in _pillars():
		ArenaKit.cylinder(ground, point + Vector3(0, 0.9, 0), 0.55, 1.8, Color(0.55, 0.5, 0.48))
		ArenaKit.cylinder(ground, point + Vector3(0, 1.85, 0), 0.72, 0.25, Color(0.4, 0.36, 0.36), false)
		ArenaArt.torch(ground, point + Vector3(0, 2.0, 0))
	_build_stands(ground)
	ring = FireRing.new()
	ring.start_radius = RADIUS
	$Hazards.add_child(ring)


# Трибуны со зрителями: простые фигурки, которые подпрыгивают.
func _build_stands(ground: Node3D) -> void:
	for row in 2:
		var radius := RADIUS + 2.2 + row * 1.7
		ArenaArt.ring_step(ground, radius - 0.9, radius + 0.9, 0.2 + row * 0.8, Color(0.26, 0.2, 0.25) if row else Color(0.32, 0.25, 0.29))
		var count := 26 + row * 6
		for i in count:
			var angle := TAU * (i + randf() * 0.3) / count
			if cos(angle) > 0.75:
				continue   # спереди пусто: зрители закрывали бы ринг от камеры
			var fan := ArenaArt.spectator(Color.from_hsv(randf(), 0.45, 0.85))
			ground.add_child(fan)
			fan.position = Vector3(sin(angle), 0, cos(angle)) * radius + Vector3(0, 0.2 + row * 0.8, 0)
			fan.rotation.y = angle + PI
			fan.set_meta("phase", randf() * TAU)
			fan.set_meta("base", fan.position.y)
			_crowd.append(fan)


func _process(delta: float) -> void:
	_crowd_time += delta
	_cheer = move_toward(_cheer, 0.15, delta * 0.4)
	for fan in _crowd:
		var phase: float = fan.get_meta("phase")
		fan.position.y = fan.get_meta("base") + absf(sin(_crowd_time * 5.0 + phase)) * 0.5 * _cheer


func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.7, 1.15)
	$Water.material_override = ArenaArt.void_material(Color(0.09, 0.05, 0.09), Color(0.2, 0.08, 0.12), 0.0)
	$Water.position.y = -1.2
	# Прожекторы и флаги по кругу.
	for i in 6:
		var angle := TAU * i / 6.0 + PI
		var pos := Vector3(sin(angle), 0, cos(angle)) * (RADIUS + 5.6)
		if cos(angle) > 0.6:
			continue
		ArenaArt.pipe($Geometry, pos, pos + Vector3(0, 5.0, 0), 0.14, Color(0.35, 0.3, 0.34))
		var flag := BoxMesh.new()
		flag.size = Vector3(1.3, 1.8, 0.06)
		var node := ArenaArt.mesh($Geometry, flag, pos + Vector3(0, 4.0, 0), ArenaKit.toon(Game.PLAYER_COLORS[i % 4]))
		node.rotation.y = angle + PI
	# Эмблема в центре ринга.
	for r in [1.6, 1.25]:
		var rim := TorusMesh.new()
		rim.inner_radius = r - 0.1
		rim.outer_radius = r
		ArenaArt.mesh($Geometry, rim, Vector3(0, 0.03, 0), ArenaKit.toon(Color(0.3, 0.2, 0.16), 0.0), false).scale.y = 0.2
	ArenaArt.motes(self, Color(1.0, 0.75, 0.4), Vector3(9, 2, 9), 40, Vector3(0.2, 0.5, 0))


func _mark_nav() -> void:
	for point in _pillars():
		mark_circle(point, 1.2)


# ---------------------------------------------------------------------------
#  Раунд
# ---------------------------------------------------------------------------
func _prepare_arena() -> void:
	for p in players:
		p.arena_half = Vector2.ZERO
		p.arena_radius = RADIUS
		p.was_pushed.connect(func(_p: Player) -> void: _cheer = minf(_cheer + 0.12, 1.0))


# Страховка: если кого-то всё же вынесло за стену, вернуть на ринг.
func _on_time(_delta: float) -> void:
	for p in players:
		var flat := Vector3(p.global_position.x, 0, p.global_position.z)
		if p.alive and flat.length() > RADIUS - 0.1:
			flat = flat.normalized() * (RADIUS - 0.5)
			p.global_position = Vector3(flat.x, maxf(p.global_position.y, 0.1), flat.z)
			p.knockback = Vector3.ZERO


func _on_sudden() -> void:
	_show_big_message("Огненное кольцо!")
	_clear_message_later(2.0)
	ring.ignite(sudden_time * 0.85, min_ring)


func _on_player_fell(player: Player) -> void:
	_cheer = 1.0
	super(player)


func _stop(winner: Player) -> void:
	_cheer = 1.0
	super(winner)


func _prepare_safe_place() -> Vector3:
	return Vector3(0, 0.1, 2)

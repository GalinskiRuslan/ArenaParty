# Камера большой арены: держит всех живых в кадре. Сошлись в кучу —
# приближается, разбежались — отъезжает. Угол наклона не меняется.
extends Camera3D
class_name ArenaCamera

@export var min_distance := 17.0      # ближе не подъезжать
@export var max_distance := 34.0      # дальше не отъезжать
@export var margin := 2.2             # запас вокруг игроков, метров
@export var follow_speed := 2.5
@export var center := Vector3.ZERO    # середина арены
@export_range(0, 1) var pan := 0.8    # 0 — смотреть в середину, 1 — точно за игроками

const FREE_HEIGHT := 0.72

var _focus := Vector3.ZERO
var _distance := 30.0


func _ready() -> void:
	_focus = center
	_distance = max_distance
	_place()


func _process(delta: float) -> void:
	var points: Array[Vector3] = []
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.alive and player.global_position.y > -2.0:
			points.append(player.global_position)
	if points.is_empty():
		return
	var low := points[0]
	var high := points[0]
	for point in points:
		low = low.min(point)
		high = high.max(point)
	var focus := (low + high) * 0.5
	focus.y = 0.0
	focus = center.lerp(focus, pan)

	# Насколько далеко надо отъехать, чтобы каждая точка попала в кадр.
	var size := get_viewport().get_visible_rect().size
	var tan_v := tan(deg_to_rad(fov) * 0.5)
	var tan_h := tan_v * size.x / size.y
	var need := min_distance
	for point in points:
		var offset := point - focus
		var x := absf(offset.dot(global_basis.x)) + margin
		var y := absf(offset.dot(global_basis.y)) + margin
		var z := offset.dot(global_basis.z)
		# По высоте свободна не вся картинка: снизу плашки игроков, сверху надписи.
		need = maxf(need, maxf(x / tan_h, y / (tan_v * FREE_HEIGHT)) + z)
	need = minf(need, max_distance)

	# exp делает плавность одинаковой при любой частоте кадров.
	var weight := 1.0 - exp(-follow_speed * delta)
	_focus = _focus.lerp(focus, weight)
	_distance = lerpf(_distance, need, weight)
	_place()


func _place() -> void:
	# Камеру чуть опускаем, чтобы арена в кадре поднялась над плашками.
	var shift := _distance * tan(deg_to_rad(fov) * 0.5) * 0.14
	global_position = _focus + global_basis.z * _distance - global_basis.y * shift

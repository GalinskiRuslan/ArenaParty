# Конвейер: всё, что на нём стоит, едет с постоянной скоростью.
# Раз в 30 секунд меняет направление — заранее мигает и гудит.
extends Node3D
class_name Conveyor

const SPEED := 1.5
const REVERSE_WARNING := 1.5

var size := Vector2(2, 8)        # ширина и длина
var direction := 1.0             # 1 — вдоль своего "вперёд" (-Z), -1 — назад
var _warning_left := -1.0
var _material: ShaderMaterial


func setup(belt_size: Vector2, start_direction := 1.0) -> void:
	size = belt_size
	direction = start_direction


func _ready() -> void:
	add_to_group("conveyors")
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mesh.mesh = plane
	_material = ShaderMaterial.new()
	_material.shader = preload("res://models/conveyor.gdshader")
	_material.set_shader_parameter("length", size.y)
	mesh.material_override = _material
	mesh.position.y = 0.03
	add_child(mesh)
	_show_direction()


# Бегущие стрелки рисует шейдер: ему нужна только скорость.
func _show_direction() -> void:
	_material.set_shader_parameter("speed", SPEED * direction)


func warn_reverse() -> void:
	_warning_left = REVERSE_WARNING


func is_warning() -> bool:
	return _warning_left > 0.0


func reset(start_direction: float) -> void:
	_warning_left = -1.0
	direction = start_direction
	_material.set_shader_parameter("blink", 0.0)
	_show_direction()


func _physics_process(delta: float) -> void:
	if _warning_left <= 0.0:
		return
	_warning_left -= delta
	_material.set_shader_parameter("blink", 1.0 if fmod(_warning_left, 0.3) > 0.15 else 0.0)
	if _warning_left <= 0.0:
		direction = -direction
		_material.set_shader_parameter("blink", 0.0)
		_show_direction()


func contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5 and absf(local.y) < 1.0


func belt_velocity() -> Vector3:
	return -global_basis.z * SPEED * direction


# Скорость ленты в этой точке (ноль, если ленты тут нет).
static func velocity_at(tree: SceneTree, point: Vector3) -> Vector3:
	for belt: Conveyor in tree.get_nodes_in_group("conveyors"):
		if belt.contains(point):
			return belt.belt_velocity()
	return Vector3.ZERO

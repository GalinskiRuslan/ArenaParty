# Секция льда. Вместо здоровья у неё НАГРУЗКА: копится, пока на ней стоят.
# SOLID -> (2.5) трещины -> (5) WARNING 0.8 с -> FALLEN
extends StaticBody3D
class_name IceTile

signal changed

enum State { SOLID, WARNING, FALLEN }

const SIZE := 3.0
const CRACK_LOAD := 2.5
const BREAK_LOAD := 5.0
const WARNING_TIME := 0.8

var cell := Vector2i.ZERO
var load_sum := 0.0
var state := State.SOLID
var _warning_left := 0.0
var _material: ShaderMaterial
var _mesh: MeshInstance3D
var _zone: HazardZone
var _shape: CollisionShape3D
var _tween: Tween


func _ready() -> void:
	add_to_group("ice_tiles")
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, 0.6, SIZE)
	_shape.shape = box
	_shape.position.y = -0.3
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(SIZE - 0.08, 0.6, SIZE - 0.08)
	_mesh.mesh = cube
	_mesh.position.y = -0.3
	_material = ShaderMaterial.new()
	_material.shader = preload("res://models/crackable.gdshader")
	_material.set_shader_parameter("style", 2)
	_material.set_shader_parameter("base_color", Color(0.62, 0.85, 0.95) if (cell.x + cell.y) % 2 else Color(0.7, 0.9, 0.98))
	_mesh.material_override = _material
	add_child(_mesh)
	# Снег по краям секции и толстый лёд под водой.
	for side in 4:
		# Только по внешнему краю льдины.
		var out: bool = [cell.y == 6, cell.x == 6, cell.y == 0, cell.x == 0][side]
		if not out:
			continue
		var drift := BoxMesh.new()
		drift.size = Vector3(SIZE * (0.35 + 0.1 * ((cell.x * 3 + cell.y * 5 + side) % 4)), 0.1, 0.18)
		var node := MeshInstance3D.new()
		node.mesh = drift
		node.material_override = ArenaKit.toon(Color(0.96, 0.98, 1.0), 0.0)
		node.rotation.y = PI / 2.0 * side
		_mesh.add_child(node)
		node.position = node.basis.z * (SIZE * 0.5 - 0.13) + Vector3(0, 0.3, 0) + node.basis.x * (0.25 * ((cell.x + side) % 3 - 1))
	_zone = HazardZone.rect(Vector2(SIZE, SIZE) * 0.97, Color(1.0, 0.3, 0.35))
	_zone.position.y = 0.03
	add_child(_zone)


func is_standing() -> bool:
	return state != State.FALLEN


func is_safe() -> bool:
	return state == State.SOLID


# limit — при какой нагрузке ломаться (обычно BREAK_LOAD).
func add_load(amount: float, limit: float) -> void:
	if state != State.SOLID:
		return
	var before := load_sum
	load_sum += amount
	if before < CRACK_LOAD and load_sum >= CRACK_LOAD:
		Sfx.play("ice_crack", -4.0, 0.1)
		Fx.debris(global_position + Vector3(0, 0.1, 0), Color(0.85, 0.95, 1))
	# Трещины видны после порога и растут до разрушения.
	var cracks := clampf((load_sum - CRACK_LOAD) / (BREAK_LOAD - CRACK_LOAD), 0.0, 1.0) * 0.8 + 0.2
	_material.set_shader_parameter("damage", cracks if load_sum >= CRACK_LOAD else 0.0)
	if load_sum >= limit:
		start_warning("load")


func start_warning(reason: String) -> void:
	if state != State.SOLID:
		return
	state = State.WARNING
	_warning_left = WARNING_TIME
	_material.set_shader_parameter("damage", 1.0)
	Telemetry.log_event("hazard_warning", null, {"hazard": "ice_" + reason, "cell": [cell.x, cell.y]})
	Sfx.play("ice_crack", -2.0, 0.05)
	changed.emit()


func _physics_process(delta: float) -> void:
	if state != State.WARNING:
		return
	_warning_left -= delta
	_zone.show_warning(1.0 - _warning_left / WARNING_TIME)
	_mesh.position.x = sin(_warning_left * 70.0) * 0.04
	if _warning_left <= 0.0:
		_fall()


func _fall() -> void:
	state = State.FALLEN
	_zone.visible = false
	_shape.set_deferred("disabled", true)
	Sfx.play("ice_break", -5.0, 0.08)
	Fx.debris(global_position, Color(0.85, 0.95, 1))
	_tween = create_tween()
	_tween.tween_property(_mesh, "position:y", -6.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: _mesh.visible = false)
	changed.emit()


func heal_cracks() -> void:
	load_sum = 0.0
	_material.set_shader_parameter("damage", 0.0)
	Fx.sparkle(global_position + Vector3(0, 0.2, 0), Color(0.7, 0.95, 1))


# Раунд кончился: падение отменяется.
func calm_down() -> void:
	if state == State.WARNING:
		state = State.SOLID
		_zone.visible = false
		_mesh.position.x = 0.0


func restore() -> void:
	if _tween:
		_tween.kill()
	state = State.SOLID
	load_sum = 0.0
	_zone.visible = false
	_mesh.visible = true
	_mesh.position = Vector3(0, -0.3, 0)
	_material.set_shader_parameter("damage", 0.0)
	_shape.set_deferred("disabled", false)

# Пресс: секунду растёт тень, потом удар. Раненый роняет то, что нёс.
# Работает сам по кругу. Механизм взламываемый.
extends Hazard
class_name Press

const COLOR := Color(1.0, 0.35, 0.15)
const UP := 3.4
const SIZE := 2.4

var start_delay := 0.0
var _wait := 0.0
var _zone: HazardZone
var _head: Node3D
var _head_materials: Array[StandardMaterial3D] = []


func _build() -> void:
	hazard_id = "press"
	warning_time = 1.0
	active_time = 0.4
	recovery_time = 2.5
	damage = 20.0
	push = 4.0
	stun = 0.3
	drops_item = true
	hackable = true
	warn_sound = "tick"
	active_sound = "press"

	_zone = HazardZone.rect(Vector2(SIZE, SIZE), COLOR)
	add_child(_zone)
	_zone.position.y = 0.05

	# Плита на полу: место пресса видно всегда, даже когда он поднят.
	_add_plate()
	_head = Node3D.new()
	add_child(_head)
	_head.position.y = UP
	_add_box(_head, Vector3(SIZE, 0.4, SIZE), Vector3(0, 0.2, 0), Color(0.95, 0.55, 0.15))
	_add_box(_head, Vector3(0.5, 2.0, 0.5), Vector3(0, 1.4, 0), Color(0.6, 0.62, 0.7))
	_add_box(_head, Vector3(SIZE, 0.12, 0.2), Vector3(0, 0.2, SIZE * 0.5 + 0.1), Color(0.3, 1.0, 0.7))
	_wait = start_delay


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	# Полупрозрачный: поднятый пресс не должен закрывать игроков.
	var mat := Fx.flat_material(Color(color, 0.22))
	_head_materials.append(mat)
	mesh.material_override = mat
	parent.add_child(mesh)


func _add_plate() -> void:
	var plate := BoxMesh.new()
	plate.size = Vector3(SIZE, 0.04, SIZE)
	var node := MeshInstance3D.new()
	node.mesh = plate
	node.material_override = ArenaKit.toon(Color(0.23, 0.22, 0.25), 0.0)
	node.position.y = 0.01
	add_child(node)
	for side in 4:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(SIZE, 0.05, 0.12)
		var line := ArenaKit.glow(self, Vector3.ZERO, stripe, Color(0.95, 0.65, 0.1))
		line.rotation.y = PI / 2.0 * side
		line.position = line.basis.z * (SIZE * 0.5 - 0.06) + Vector3(0, 0.015, 0)


func _contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= SIZE * 0.5 and absf(local.z) <= SIZE * 0.5


func _on_tick(delta: float) -> void:
	var target := UP
	match state:
		State.IDLE:
			_wait -= delta
			if _wait <= 0.0:
				trigger()
		State.WARNING:
			_zone.show_warning(progress())
			target = UP - 0.5 * progress() + 0.06 * sin(_time_left * 60.0)
		State.ACTIVE:
			target = 0.0
		State.RECOVERY:
			target = lerpf(0.0, UP, 1.0 - _time_left / recovery_time)
	var alpha := 1.0 if state == State.ACTIVE else 0.22 + 0.4 * progress()
	for mat in _head_materials:
		mat.albedo_color.a = move_toward(mat.albedo_color.a, alpha, 4.0 * delta)
	var speed := 40.0 if state == State.ACTIVE else 6.0
	_head.position.y = move_toward(_head.position.y, target, speed * delta)


func _on_active() -> void:
	_zone.show_active()
	Fx.shake(0.12)
	Fx.dust(global_position, 10)


func _on_stop() -> void:
	_zone.visible = false


func reset() -> void:
	super()
	_zone.visible = false
	_wait = start_delay
	_head.position.y = UP

# Разрушаемый объект: барьер, перила, ледяной блок.
# Стадии: INTACT (целый) -> DAMAGED (треснул) -> BROKEN (сломан, прохода больше
# не закрывает). До нового раунда не восстанавливается.
extends StaticBody3D
class_name Destructible

signal destroyed(wall: Destructible)

enum Stage { INTACT, DAMAGED, BROKEN }

var kind := "barrier"
var max_hp := 30.0
var hp := 30.0
var size := Vector3(2, 1.2, 0.5)
var color := Color(0.7, 0.45, 0.25)
var crack_at := 0.5              # при какой доле прочности появляются трещины
var stage := Stage.INTACT
var lifetime := 0.0              # больше нуля — временная стена умения

var _material: ShaderMaterial
var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func setup(object_kind: String, object_hp: float, object_size: Vector3, object_color: Color) -> void:
	kind = object_kind
	max_hp = object_hp
	hp = object_hp
	size = object_size
	color = object_color


func _ready() -> void:
	add_to_group("destructibles")
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = size.y * 0.5
	add_child(_shape)

	_mesh = MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	_mesh.mesh = cube
	_mesh.position.y = size.y * 0.5
	_material = ShaderMaterial.new()
	_material.shader = preload("res://models/crackable.gdshader")
	_material.set_shader_parameter("base_color", color)
	_material.set_shader_parameter("style", {"barrier": 0, "rail": 1, "ice": 2, "stone": 3}.get(kind, 0))
	var outline := ShaderMaterial.new()
	outline.shader = Player.OUTLINE_SHADER
	_material.next_pass = outline
	_mesh.material_override = _material
	add_child(_mesh)
	if lifetime > 0.0:
		add_to_group("skill_objects")


# Временная стена сама уходит в пол.
func _physics_process(delta: float) -> void:
	if lifetime <= 0.0 or stage == Stage.BROKEN:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		_break(null, "time")
	elif Item.floor_height(self, global_position + Vector3(0, -0.05, 0)) < -5.0:
		_break(null, "collapse")  # пол под ней провалился


# Вырастает из пола.
func rise() -> void:
	_mesh.scale.y = 0.05
	_mesh.position.y = 0.05
	var tween := create_tween().set_parallel()
	tween.tween_property(_mesh, "scale:y", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_mesh, "position:y", size.y * 0.5, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Расстояние до точки ещё до того, как стена добавлена в сцену.
func local_distance(point: Vector3) -> float:
	var local := transform.affine_inverse() * point
	var half := size * 0.5
	return Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.z, 0.0)).length()


# Ближайшая к точке точка этого объекта (он — коробка, возможно повёрнутая).
func closest_point(point: Vector3) -> Vector3:
	var local := to_local(point)
	var half := size * 0.5
	local.x = clampf(local.x, -half.x, half.x)
	local.y = clampf(local.y, 0.0, size.y)
	local.z = clampf(local.z, -half.z, half.z)
	return to_global(local)


func take_hit(player: Player, damage: float, source: String) -> void:
	if stage == Stage.BROKEN:
		return
	hp -= damage
	Telemetry.log_event("object_hit", player, {"object": kind, "damage": damage, "source": source})
	Fx.debris(global_position + Vector3(0, size.y * 0.6, 0), color)
	if hp <= 0.0:
		_break(player, source)
		return
	if stage == Stage.INTACT and hp <= max_hp * crack_at:
		stage = Stage.DAMAGED
		_material.set_shader_parameter("damage", 1.0)
		Sfx.play("ice_crack" if kind == "ice" else "crack", -5.0, 0.1)
	else:
		Sfx.play("hit", -10.0, 0.15)


func _break(player: Player, source: String) -> void:
	stage = Stage.BROKEN
	_mesh.visible = false
	_shape.set_deferred("disabled", true)
	remove_from_group("destructibles")
	Telemetry.log_event("object_destroyed", player, {"object": kind, "source": source})
	Sfx.play("ice_break" if kind == "ice" else "crate_break", -4.0, 0.08)
	Fx.shake(0.15)
	for i in 3:
		var along := global_basis.x * size.x * (float(i) - 1.0) * 0.3
		Fx.debris(global_position + along + Vector3(0, size.y * 0.5, 0), color)
	destroyed.emit(self)
	if is_in_group("skill_objects"):
		queue_free()


# Новый раунд.
func restore() -> void:
	stage = Stage.INTACT
	hp = max_hp
	_mesh.visible = true
	_shape.set_deferred("disabled", false)
	_material.set_shader_parameter("damage", 0.0)
	if not is_in_group("destructibles"):
		add_to_group("destructibles")

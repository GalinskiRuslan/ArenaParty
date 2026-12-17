# Плита пола станции «Орбита». Ходьба её не портит, ломают только попадания.
#     SOLID (целая) -> FALLING (мигает и сейчас упадёт) -> GONE (дыра)
# У плиты 4 единицы прочности. Упавший на неё брошенный ящик снимает 1 —
# значит, обычным ящиком в одну плиту надо попасть 4 раза. Взрыв (динамит,
# гремучий ящик) выбивает плиту под собой целиком, а 8 соседних трескаются на 2.
extends StaticBody3D
class_name Plate

signal fell(plate: Plate)

enum State { SOLID, FALLING, GONE }

const SIZE := 1.46        # ширина плиты; между плитами щель 4 см
const THICK := 0.3
const MAX_HP := 4
const BLAST_CRACK := 2   # на сколько трескаются соседи взорванной плиты
const SHADER := preload("res://models/plate.gdshader")

var cell := Vector2i.ZERO
var state := State.SOLID
var hp := MAX_HP
var _alarm_left := 0.0
var _alarm_total := 0.0
var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _material: ShaderMaterial


# _init вызывается при создании объекта — ещё до того, как он попал в сцену.
# Плиту целиком собираем кодом, отдельная сцена .tscn ей не нужна.
func _init() -> void:
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, THICK, SIZE)
	_shape.shape = box
	add_child(_shape)

	_mesh = MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(SIZE, THICK, SIZE)
	_mesh.mesh = cube
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("seed", randf() * 10.0)
	var outline := ShaderMaterial.new()
	outline.shader = Player.OUTLINE_SHADER
	outline.set_shader_parameter("width", 0.012)
	_material.next_pass = outline
	_mesh.material_override = _material
	add_child(_mesh)


func _ready() -> void:
	add_to_group("plates")


func set_colors(a: Color, b: Color, light: Color) -> void:
	_material.set_shader_parameter("color_a", a)
	_material.set_shader_parameter("color_b", b)
	_material.set_shader_parameter("light_color", light)


func is_safe() -> bool:
	return state == State.SOLID


# Ударить плиту. amount — сколько прочности снять. delay — сколько она
# мигает, прежде чем упасть (у взрыва — чуть-чуть, у обвала станции — дольше).
func damage(amount: int, delay := 0.2) -> void:
	if state != State.SOLID or amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		start_falling(delay)
	else:
		Sfx.play("crack", -10.0, 0.15)
		Fx.debris(global_position + Vector3(0, 0.2, 0), Color(0.6, 0.62, 0.7))
		_update_look()


func start_falling(delay: float) -> void:
	if state != State.SOLID:
		return
	state = State.FALLING
	hp = 0
	_alarm_left = delay
	_alarm_total = maxf(delay, 0.01)
	_update_look()
	if delay > 0.5:
		Sfx.play("crack", -12.0, 0.15)


# Взрыв в точке center: плита под ним выбита, 8 соседних треснули.
# static — вызывается без конкретной плиты: Plate.explode(get_tree(), точка).
static func explode(tree: SceneTree, center: Vector3) -> void:
	var middle := under(tree, center)
	if middle == null:
		return  # взорвалось за краем станции
	for plate: Plate in tree.get_nodes_in_group("plates"):
		if plate == middle:
			plate.damage(MAX_HP, 0.15)
		else:
			var offset := plate.global_position - middle.global_position
			offset.y = 0.0
			if offset.length() < SIZE * 1.5:   # соседи сбоку (1,5 м) и по диагонали (2,1 м)
				plate.damage(BLAST_CRACK, 0.15)


func _process(delta: float) -> void:
	if state != State.FALLING:
		return
	_alarm_left -= delta
	# Мигает тем чаще, чем меньше осталось. Дрожит только картинка.
	var blink := 1.0 if fmod(_alarm_left, 0.16 if _alarm_left < 0.5 else 0.3) > 0.08 else 0.3
	_material.set_shader_parameter("alarm", blink)
	_mesh.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.04 * (1.0 - _alarm_left / _alarm_total)
	if _alarm_left <= 0.0:
		_drop()


func _drop() -> void:
	state = State.GONE
	_shape.set_deferred("disabled", true)  # больше не держит ни игроков, ни ящики
	Fx.debris(global_position, Color(0.55, 0.58, 0.66))
	Sfx.play("tile_fall", -10.0, 0.15)
	var tween := create_tween().set_parallel()
	tween.tween_property(_mesh, "position:y", -7.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_mesh, "rotation", Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)), 0.9)
	tween.chain().tween_callback(_mesh.hide)
	fell.emit(self)


# Сварка: треснувшая плита снова целая.
func repair() -> void:
	if state == State.SOLID and hp < MAX_HP:
		hp = MAX_HP
		_update_look()
		Fx.sparkle(global_position + Vector3(0, 0.3, 0), Color(1, 0.8, 0.4))


# Вернуть на место (новый раунд или заплатка).
func restore() -> void:
	state = State.SOLID
	hp = MAX_HP
	_mesh.position = Vector3.ZERO
	_mesh.rotation = Vector3.ZERO
	_mesh.show()
	_shape.set_deferred("disabled", false)
	_material.set_shader_parameter("alarm", 0.0)
	_update_look()


# Раунд окончен: падающие плиты остаются на месте, чтобы победитель не упал.
func calm_down() -> void:
	if state == State.FALLING:
		state = State.SOLID
		hp = 1
		_mesh.position = Vector3.ZERO
		_material.set_shader_parameter("alarm", 0.0)
		_update_look()


func _update_look() -> void:
	_material.set_shader_parameter("damage", 1.0 - float(hp) / MAX_HP)


# Плита под точкой (или null). Ищем среди всех плит сцены.
static func under(tree: SceneTree, point: Vector3) -> Plate:
	for plate: Plate in tree.get_nodes_in_group("plates"):
		var offset := plate.global_position - point
		if absf(offset.x) <= SIZE * 0.5 and absf(offset.z) <= SIZE * 0.5:
			return plate
	return null

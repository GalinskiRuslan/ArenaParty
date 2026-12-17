# Одна плитка пола. Живёт по простому автомату из трёх состояний:
#     SOLID (целая) -> SHAKING (дрожит) -> GONE (упала)
extends StaticBody3D
class_name Tile

signal fell(tile: Tile)

# enum — список именованных вариантов. Внутри это просто числа 0, 1, 2,
# но читать State.SHAKING гораздо понятнее, чем "1".
enum State { SOLID, SHAKING, GONE }

const FRESH := Color(0.62, 0.68, 0.95)  # цвет новой плитки
const WORN := Color(0.95, 0.35, 0.25)   # цвет почти сломанной

var cell := Vector2i.ZERO    # место в сетке (см. tiles.gd)
var state := State.SOLID
var wear := 0.0              # износ: 0 — новая, 1 — сломалась
var shake_time := 0.5        # сколько дрожит перед падением

var armor_left := 0.0        # клёпка Болта: плитка изнашивается вдвое медленнее

var _shake_left := 0.0
var _material: ShaderMaterial

@onready var mesh: MeshInstance3D = $Mesh
@onready var shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("tiles")  # по этой группе плитки находит взрыв
	_material = ArenaArt.floor_material(FRESH, FRESH.darkened(0.15), 3, 1.6)
	var outline := ShaderMaterial.new()
	outline.shader = Player.OUTLINE_SHADER
	outline.set_shader_parameter("width", 0.018)
	_material.next_pass = outline
	mesh.material_override = _material
	_update_color()


func _process(delta: float) -> void:
	if armor_left > 0.0:
		armor_left -= delta
		if armor_left <= 0.0:
			_update_color()
	if state != State.SHAKING:
		return
	_shake_left -= delta
	# Дрожит только картинка, сама плитка стоит ровно.
	mesh.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.05
	if _shake_left <= 0.0:
		_drop()


# На плитке стоят: износ растёт. amount — сколько прибавить.
func add_wear(amount: float) -> void:
	if state != State.SOLID:
		return
	wear = minf(wear + amount * (0.5 if armor_left > 0.0 else 1.0), 1.0)
	_update_color()
	if wear >= 1.0:
		start_shaking()


func start_shaking() -> void:
	if state != State.SOLID:
		return
	state = State.SHAKING
	_shake_left = shake_time
	wear = 1.0
	_update_color()
	Sfx.play("crack", -12.0, 0.15)


func is_safe() -> bool:
	return state == State.SOLID


func _drop() -> void:
	state = State.GONE
	mesh.position = Vector3.ZERO
	shape.set_deferred("disabled", true)  # больше не держит
	Fx.dust(global_position + Vector3(0, 0.2, 0), 5)
	Sfx.play("tile_fall", -14.0, 0.15)

	var tween := create_tween().set_parallel()
	tween.tween_property(mesh, "position:y", -6.0, 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(mesh, "rotation", Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), 0.7)
	tween.chain().tween_callback(mesh.hide)
	fell.emit(self)


# Починить целую плитку; time — сколько секунд она будет крепче обычной.
func repair(time := 0.0) -> void:
	wear = 0.0
	armor_left = maxf(armor_left, time)
	_update_color()
	Fx.sparkle(global_position + Vector3(0, 0.3, 0), Color(0.6, 1, 0.8))


# Вернуть плитку в целое состояние.
func restore() -> void:
	state = State.SOLID
	wear = 0.0
	armor_left = 0.0
	mesh.position = Vector3.ZERO
	mesh.rotation = Vector3.ZERO
	mesh.show()
	shape.set_deferred("disabled", false)
	_update_color()


# Раунд окончен: дрожащие плитки успокаиваются, чтобы победитель не упал.
func calm_down() -> void:
	if state == State.SHAKING:
		restore()


func _update_color() -> void:
	# lerp — смешать два цвета: 0 даст первый, 1 — второй, 0.5 — середину.
	var color := FRESH.lerp(WORN, wear)
	if armor_left > 0.0:
		color = color.lerp(Color(1.0, 0.75, 0.3), 0.5)  # укреплённая отливает медью
	_material.set_shader_parameter("color_a", color)
	_material.set_shader_parameter("color_b", color.darkened(0.15))

# Лужа реагента: пока враг внутри, его сцепление с полом снижено.
extends Node3D
class_name Puddle

var owner_player: Player
var color := Color.GREEN
var radius := 2.0
var power := 0.35
var _left := 4.0
var _bubble_timer := 0.0


func setup(player: Player, r: float, duration: float, grip_loss: float) -> void:
	owner_player = player
	color = player.data.theme_color
	radius = r
	power = grip_loss
	_left = duration


# Ничья лужа (от ледяного ящика): скользко всем.
func setup_neutral(puddle_color: Color, r: float, duration: float, grip_loss: float) -> void:
	color = puddle_color
	radius = r
	power = grip_loss
	_left = duration


func _ready() -> void:
	add_to_group("puddles")
	# Сама лужа и отчётливая граница вокруг неё.
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	_add_mesh(disc, Color(color, 0.32))
	var border := TorusMesh.new()
	border.inner_radius = radius - 0.12
	border.outer_radius = radius
	_add_mesh(border, Color(color.lightened(0.3), 0.95)).scale.y = 0.3


func _add_mesh(mesh: Mesh, mesh_color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Fx.flat_material(mesh_color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func affects(player: Player) -> bool:
	if (owner_player and player == owner_player) or not player.is_on_floor():
		return false
	var offset := player.global_position - global_position
	return Vector2(offset.x, offset.z).length() <= radius


func _process(delta: float) -> void:
	_left -= delta
	_bubble_timer -= delta
	if _bubble_timer <= 0.0:
		_bubble_timer = 0.25
		var angle := randf() * TAU
		Fx.bubble(global_position + Vector3(cos(angle), 0, sin(angle)) * sqrt(randf()) * radius, color)
	if _left <= 0.0:
		queue_free()

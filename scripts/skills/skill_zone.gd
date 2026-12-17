# Лужа или облако умения: вредит врагам (или лечит хозяина), пока существует.
extends Node3D
class_name SkillZone

var owner_player: Player
var spec: Dictionary
var radius := 2.0
var power := 0.0            # скользкость: на ней строится проверка сцепления у героя
var _left := 4.0
var _tick := 0.5
var _bubble := 0.0


func setup(player: Player, skill_spec: Dictionary) -> void:
	owner_player = player
	spec = skill_spec
	radius = spec.radius
	power = spec.get("grip", 0.0)
	_left = spec.time


func _ready() -> void:
	add_to_group("skill_objects")
	if power > 0.0:
		add_to_group("slippery")
	var color := owner_player.data.theme_color
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	_add(disc, Color(color, 0.3))
	var rim := TorusMesh.new()
	rim.inner_radius = radius - 0.12
	rim.outer_radius = radius
	_add(rim, Color(color.lightened(0.35), 0.95)).scale.y = 0.3


func _add(mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Fx.flat_material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func affects(player: Player) -> bool:
	return player != owner_player and _inside(player)


func _inside(player: Player) -> bool:
	var offset := player.global_position - global_position
	return player.alive and player.is_on_floor() and Vector2(offset.x, offset.z).length() <= radius


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(owner_player):
		queue_free()
		return
	_bubble -= delta
	if _bubble <= 0.0:
		_bubble = 0.2
		var angle := randf() * TAU
		Fx.bubble(global_position + Vector3(cos(angle), 0, sin(angle)) * sqrt(randf()) * radius, owner_player.data.theme_color)
	if spec.has("slow"):
		for enemy in owner_player.enemies():
			if _inside(enemy):
				enemy.apply_slow(spec.slow[0], spec.slow[1])
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if spec.has("heal") and _inside(owner_player):
		owner_player.heal(spec.heal * 0.5)
		Fx.sparkle(owner_player.global_position + Vector3(0, 1.4, 0), Color(0.4, 1, 0.5))
	if spec.has("tick"):
		for enemy in owner_player.enemies():
			if _inside(enemy):
				enemy.receive_chip(owner_player, spec.tick * 0.5)

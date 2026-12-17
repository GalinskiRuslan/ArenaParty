# Ловушка на полу. Обманка Миры выглядит как монета.
extends Node3D
class_name SkillMine

var owner_player: Player
var spec: Dictionary
var on_hit: Callable
var _left := 12.0
var _arm := 0.5
var _mesh: MeshInstance3D


func setup(player: Player, skill_spec: Dictionary, hit: Callable) -> void:
	owner_player = player
	spec = skill_spec
	on_hit = hit
	_left = spec.time


func _ready() -> void:
	add_to_group("skill_objects")
	_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.38
	disc.bottom_radius = 0.38
	disc.height = 0.12
	_mesh.mesh = disc
	# Внимательный игрок заметит: настоящая монета золотая, а эта чуть лиловее.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.72, 0.45)
	mat.metallic = 0.4
	mat.roughness = 0.35
	_mesh.material_override = mat
	_mesh.position.y = 0.7
	_mesh.rotation.x = PI / 2.0
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_left -= delta
	_arm -= delta
	rotate_y(3.0 * delta)
	if _left <= 0.0 or not is_instance_valid(owner_player):
		queue_free()
		return
	if _arm > 0.0:
		return
	for enemy in owner_player.enemies():
		var offset := enemy.global_position - global_position
		if Vector2(offset.x, offset.z).length() < 0.9 and absf(offset.y) < 1.2:
			Fx.hit(global_position + Vector3(0, 0.7, 0), owner_player.data.theme_color)
			Sfx.play("pop", -3.0, 0.1)
			queue_free()
			if on_hit.is_valid():
				on_hit.call(enemy, offset.normalized() if offset.length() > 0.1 else enemy.facing)
			return

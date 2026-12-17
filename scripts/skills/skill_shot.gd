# Снаряд умения: летит прямо, срабатывает о врага или стену.
extends Node3D
class_name SkillShot

var owner_player: Player
var direction := Vector3.FORWARD
var spec: Dictionary
var on_hit: Callable
var _flown := 0.0
var _trail := 0.0


func setup(player: Player, dir: Vector3, skill_spec: Dictionary, hit: Callable) -> void:
	owner_player = player
	direction = dir
	spec = skill_spec
	on_hit = hit


func _ready() -> void:
	add_to_group("skill_objects")
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	ball.mesh = sphere
	ball.material_override = Fx.glow_material(owner_player.data.theme_color, 2.5)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_player):
		queue_free()
		return
	var step: float = spec.speed * delta
	var next := global_position + direction * step
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.04
		Fx.sparkle(global_position, owner_player.data.theme_color)
	for decoy: Decoy in get_tree().get_nodes_in_group("decoys"):
		if decoy.owner_player != owner_player and _touches(decoy.global_position):
			decoy.pop()
			_burst(null)
			return
	for enemy in owner_player.enemies():
		if _touches(enemy.global_position):
			_burst(enemy)
			return
	var wall := Item.cast_ray(self, global_position, next)
	if not wall.is_empty() and wall.normal.y < 0.7:
		if wall.collider is Destructible:
			wall.collider.take_hit(owner_player, maxf(spec.get("dmg", 0.0), 5.0), "skill")
		_burst(null)
		return
	global_position = next
	_flown += step
	if _flown >= spec.range:
		_burst(null)


func _touches(feet: Vector3) -> bool:
	var offset := feet + Vector3(0, 1, 0) - global_position
	return Vector2(offset.x, offset.z).length() < 0.7 and absf(offset.y) < 1.2


func _burst(enemy: Player) -> void:
	Fx.hit(global_position, owner_player.data.theme_color)
	if enemy and spec.has("chip"):
		# Выстрел турели колет, но не оглушает: иначе из-под неё было бы не выйти.
		enemy.receive_chip(owner_player, spec.dmg)
		Sfx.play("hit", -10.0, 0.2)
	elif enemy and on_hit.is_valid():
		on_hit.call(enemy, direction)
	elif spec.get("op", "") == "crack":
		# Перегрев действует на лёд и без попадания во врага.
		owner_player.arena().skill_op("crack", owner_player, spec, global_position, null)
	queue_free()

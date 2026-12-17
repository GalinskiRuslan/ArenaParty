# Турель Бита: стоит на месте и стреляет по ближайшему врагу.
extends Node3D
class_name SkillTurret

var owner_player: Player
var spec: Dictionary
var _left := 5.0
var _cooldown := 0.6
var _head: Node3D


func setup(player: Player, skill_spec: Dictionary) -> void:
	owner_player = player
	spec = skill_spec
	_left = spec.time


func _ready() -> void:
	add_to_group("skill_objects")
	var color := owner_player.data.theme_color
	ArenaKit.cylinder(self, Vector3(0, 0.2, 0), 0.35, 0.4, Color(0.85, 0.88, 0.92), false)
	_head = Node3D.new()
	_head.position.y = 0.65
	add_child(_head)
	ArenaKit.box(_head, Vector3.ZERO, Vector3(0.5, 0.4, 0.5), Color(0.92, 0.95, 0.98), false)
	ArenaKit.box(_head, Vector3(0, 0, -0.4), Vector3(0.16, 0.16, 0.4), color, false)
	scale = Vector3.ONE * 0.2
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(owner_player) or not owner_player.alive:
		Fx.debris(global_position + Vector3(0, 0.5, 0), Color(0.85, 0.9, 0.95))
		queue_free()
		return
	# Пол под турелью пропал — она падает вместе с ним.
	if Item.floor_height(self, global_position) < -5.0:
		queue_free()
		return
	var target: Player = null
	var best: float = spec.range
	for enemy in owner_player.enemies():
		var distance := global_position.distance_to(enemy.global_position)
		if distance < best and enemy.hidden_left <= 0.0:
			best = distance
			target = enemy
	if target == null:
		return
	var look := target.global_position - global_position
	_head.rotation.y = lerp_angle(_head.rotation.y, atan2(-look.x, -look.z), minf(10.0 * delta, 1.0))
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	_cooldown = spec.rate
	var shot := SkillShot.new()
	var direction := Vector3(look.x, 0, look.z).normalized()
	shot.setup(owner_player, direction, {"speed": 14.0, "range": spec.range, "dmg": spec.dmg, "chip": true}, Callable())
	get_parent().add_child(shot)
	shot.global_position = global_position + Vector3(0, 0.9, 0) + direction * 0.5
	Sfx.play("laser", -18.0, 0.3)

# Дрон Бита на "Монетах": летает и подбирает обычные монеты для хозяина.
extends Node3D
class_name SkillDrone

var owner_player: Player
var spec: Dictionary
var _left := 6.0
var _rotor: Node3D


func setup(player: Player, skill_spec: Dictionary) -> void:
	owner_player = player
	spec = skill_spec
	_left = spec.time


func _ready() -> void:
	add_to_group("skill_objects")
	ArenaKit.box(self, Vector3.ZERO, Vector3(0.5, 0.22, 0.5), Color(0.92, 0.95, 0.98), false)
	_rotor = ArenaKit.box(self, Vector3(0, 0.22, 0), Vector3(1.0, 0.04, 0.1), owner_player.data.theme_color, false)


func _physics_process(delta: float) -> void:
	_left -= delta
	_rotor.rotation.y += 30.0 * delta
	if _left <= 0.0 or not is_instance_valid(owner_player) or not owner_player.alive:
		Fx.sparkle(global_position, Color(0.6, 1, 1))
		queue_free()
		return
	var target: Coin = null
	var best := 99.0
	for coin: Coin in get_tree().get_nodes_in_group("coins"):
		var distance := global_position.distance_to(coin.global_position)
		if coin.can_be_pulled() and distance < best:
			best = distance
			target = coin
	var goal := owner_player.global_position + Vector3(0, 2.4, 0)
	if target:
		goal = target.global_position + Vector3(0, 0.3, 0)
	global_position = global_position.move_toward(goal, spec.speed * delta)
	if target and best < 0.6:
		target._on_body_entered(owner_player)

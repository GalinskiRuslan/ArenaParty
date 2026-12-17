# Фласк — "Реагент": скользкая лужа. Сама не ранит, но врагов на ней заносит.
extends Ability

const RADIUS := 2.0
const DURATION := 4.0
const GRIP_LOSS := 0.35
const THROW_DISTANCE := 2.2

var _puddle: Puddle = null
var _target := Vector3.ZERO


func _configure() -> void:
	windup_time = 0.4


func _on_windup() -> void:
	player.play_action("throw", 0.9)
	Sfx.play("bubble", -6.0, 0.1)
	_target = player.global_position + player.facing * THROW_DISTANCE
	_target.y = 0.0
	Fx.ring(_target, RADIUS, player.data.theme_color, windup_time)  # видно заранее


func _on_activate() -> void:
	if is_instance_valid(_puddle):
		_puddle.queue_free()  # не больше одной лужи
	_puddle = Puddle.new()
	_puddle.setup(player, RADIUS, DURATION, GRIP_LOSS)
	player.get_parent().add_child(_puddle)
	_puddle.global_position = _target + Vector3(0, 0.03, 0)
	Sfx.play("splat", -5.0, 0.1)


func bot_wants() -> bool:
	return player.bot_target_distance() < 3.2

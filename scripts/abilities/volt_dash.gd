# Вольт — "Рывок": 3 метра за 0.25 секунды. Стена и пропасть останавливают.
extends Ability

const DISTANCE := 3.0
const TIME := 0.25

var _direction := Vector3.ZERO
var _start := Vector3.ZERO
var _trail_timer := 0.0


func _configure() -> void:
	active_time = TIME + 0.1  # с запасом: останавливаемся по расстоянию, а не по времени


func _on_activate() -> void:
	_direction = player.facing
	_start = player.global_position
	_trail_timer = 0.0
	Sfx.play("dash", -5.0, 0.08)
	player.knockback = Vector3.ZERO


func _on_active_tick(delta: float) -> void:
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		_trail_timer = 0.04
		Fx.sparkle(player.global_position + Vector3(0, 1, 0), player.data.theme_color)
	# Пробежали свои 3 метра.
	var passed := player.global_position - _start
	if Vector2(passed.x, passed.z).length() >= DISTANCE - 0.01:
		_finish()
		return
	# Впереди нет пола или упёрлись в стену — рывок закончен.
	var next := player.global_position + _direction * 0.7
	if not player.has_floor_at(next) or player.is_on_wall():
		_finish()


func _on_finish() -> void:
	player.walk_velocity = Vector3.ZERO  # без инерции: ровно 3 метра, ни шагом больше


func forced_velocity() -> Vector3:
	return _direction * (DISTANCE / TIME) if state == State.ACTIVE else Vector3.ZERO


func looped_animation() -> String:
	return "dash" if state == State.ACTIVE else ""


func bot_wants() -> bool:
	# В беге за целью — сократить путь.
	if player.bot_goal.is_valid():
		var to_goal := player.bot_goal_point - player.global_position
		to_goal.y = 0.0
		return to_goal.length() > 3.2 and player.facing.dot(to_goal.normalized()) > 0.95
	# В драке — отскочить от края к центру или догнать врага.
	var flat := Vector3(player.global_position.x, 0, player.global_position.z)
	if player.edge_distance(flat) < 1.8:
		return player.facing.dot(-flat.normalized()) > 0.8
	var d := player.bot_target_distance()
	return d > 3.2 and d < 5.0 and randf() < 0.3

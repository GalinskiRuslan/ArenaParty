# Глитч — "Помеха": импульс замедляет врагов вокруг.
extends Ability

const RADIUS := 2.5
const SLOW := 0.25
const DURATION := 1.5


func _configure() -> void:
	windup_time = 0.35


func _on_windup() -> void:
	player.play_action("cast")
	Sfx.play("glitch", -6.0, 0.05)
	Fx.ring(player.global_position, RADIUS, player.data.theme_color, windup_time)
	Fx.pixels(player.global_position + Vector3(0, 1, 0), player.data.theme_color)


func _on_activate() -> void:
	Fx.pulse(player.global_position, RADIUS, player.data.theme_color)
	for enemy in player.enemies():
		if _flat_distance(enemy.global_position) <= RADIUS:
			enemy.apply_slow(SLOW, DURATION)
			Fx.pixels(enemy.global_position + Vector3(0, 1.2, 0), player.data.theme_color)
	# Механизмы арены, которые разрешено взламывать (группа "hackable").
	for device in get_tree().get_nodes_in_group("hackable"):
		if _flat_distance(device.global_position) <= RADIUS:
			device.pause(DURATION)


func _flat_distance(point: Vector3) -> float:
	var offset := point - player.global_position
	return Vector2(offset.x, offset.z).length()


func threatens(point: Vector3) -> bool:
	return state == State.WINDUP and _flat_distance(point) < RADIUS + 0.3


func bot_wants() -> bool:
	return player.bot_target_distance() < RADIUS - 0.4

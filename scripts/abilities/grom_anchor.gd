# Гром — "Якорь": 1.5 секунды стоит как скала. Отбросить нельзя, ранить можно.
# Повторное нажатие отменяет раньше. Пол под ним разрушиться может!
extends Ability


func _configure() -> void:
	active_time = 1.5


func _can_cancel() -> bool:
	return true


func blocks_movement() -> bool:
	return state == State.ACTIVE


func blocks_attack() -> bool:
	return state == State.ACTIVE


func blocks_knockback() -> bool:
	return state == State.ACTIVE


func looped_animation() -> String:
	return "anchor" if state == State.ACTIVE else ""


func _on_activate() -> void:
	player.knockback = Vector3.ZERO
	player.walk_velocity = Vector3.ZERO
	Sfx.play("anchor", -4.0, 0.05)
	Fx.dust(player.global_position, 18)
	Fx.pulse(player.global_position, 1.4, player.data.theme_color)


func bot_wants() -> bool:
	# Враг рядом и смотрит на нас, а сзади близко край.
	var near_edge := player.edge_distance(player.global_position) < 3.0
	for enemy in player.enemies():
		var to_me := player.global_position - enemy.global_position
		to_me.y = 0.0
		if to_me.length() < 1.9 and enemy.facing.dot(to_me.normalized()) > 0.6:
			return near_edge or randf() < 0.15
	return false

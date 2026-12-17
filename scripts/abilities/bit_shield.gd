# Бит — "Щит": 1,8 секунды, поглощает первый удар вместе с отбрасыванием.
extends Ability

var _dome: MeshInstance3D = null


func _configure() -> void:
	active_time = 1.8


func _on_activate() -> void:
	Sfx.play("shield", -6.0, 0.05)
	player.buffs.erase("shield")  # с щитом-бонусом не суммируется
	_dome = Fx.make_dome(player.data.theme_color)
	player.add_child(_dome)
	_dome.position.y = 1.0


func is_shielding() -> bool:
	return state == State.ACTIVE


func absorb_hit(_attacker: Player) -> bool:
	if state != State.ACTIVE:
		return false
	# Щит ловит один удар и разрушается с заметной вспышкой.
	Sfx.play("shield_break", -4.0, 0.05)
	Fx.hit(player.global_position + Vector3(0, 1.2, 0), player.data.theme_color)
	Fx.pulse(player.global_position, 1.6, player.data.theme_color)
	_finish()
	return true


func _on_finish() -> void:
	if is_instance_valid(_dome):
		_dome.queue_free()
	_dome = null


func bot_wants() -> bool:
	# Враг рядом и смотрит на нас — сейчас ударит.
	for enemy in player.enemies():
		var to_me := player.global_position - enemy.global_position
		to_me.y = 0.0
		if to_me.length() < 2.0 and enemy.facing.dot(to_me.normalized()) > 0.6:
			return true
	return false

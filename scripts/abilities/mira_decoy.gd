# Мира — "Двойник": копия бежит в сторону взгляда и отвлекает врагов.
extends Ability

const DURATION := 3.0


func _on_activate() -> void:
	Sfx.play("decoy", -6.0, 0.05)
	var decoy := Decoy.new()
	decoy.setup(player, player.facing, DURATION)
	player.get_parent().add_child(decoy)
	decoy.global_position = player.global_position
	Fx.sparkle(player.global_position + Vector3(0, 1, 0), player.data.theme_color)
	Fx.pulse(player.global_position, 1.0, player.data.theme_color)


func bot_wants() -> bool:
	return player.bot_target_distance() < 3.5 and randf() < 0.5

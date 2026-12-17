# Болт — "Ударная волна": мощный удар перчаткой по конусу перед собой.
extends Ability

const RANGE := 2.8
const SECTOR := 100.0
const DAMAGE := 12.0
const FORCE := 1.4


func _configure() -> void:
	windup_time = 0.5
	recovery_time = 0.4


func blocks_movement() -> bool:
	return state == State.WINDUP or state == State.RECOVERY


func _on_windup() -> void:
	player.play_action("slam")
	Sfx.play("charge", -8.0, 0.05)
	Fx.cone(player.global_position, player.facing, RANGE, SECTOR, player.data.theme_color, windup_time)


func _on_activate() -> void:
	Sfx.play("shockwave", -3.0, 0.05)
	Fx.shake(0.3)
	Fx.wave(player.global_position, player.facing, RANGE, SECTOR, player.data.theme_color)
	player.attack_sector(RANGE, SECTOR, DAMAGE, FORCE)


func threatens(point: Vector3) -> bool:
	return state == State.WINDUP and player._in_sector(point, RANGE + 0.3, cos(deg_to_rad(SECTOR * 0.5 + 10.0)))


func bot_wants() -> bool:
	if not is_instance_valid(player._bot_target):
		return false
	var to_enemy := player._bot_target.global_position - player.global_position
	to_enemy.y = 0.0
	return to_enemy.length() < RANGE - 0.7 and player.facing.dot(to_enemy.normalized()) > 0.85

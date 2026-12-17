# Гром — "Якорь": 1.5 секунды стоит как скала. Отбросить нельзя, ранить можно.
# В конце (или когда нажали повторно) бьёт кулаком по земле: все враги вокруг
# получают урон и отлетают. Кольцо на земле показывает, докуда достанет удар.
extends Ability

const RADIUS := 2.4        # дальность удара по земле, метров
const DAMAGE := 12.0
const FORCE := 1.0         # поверх силы самого Грома (1,2)
const MIN_HOLD := 0.5      # раньше этого срока отменить нельзя: враги должны успеть заметить


func _configure() -> void:
	active_time = 1.5
	recovery_time = 0.25   # короткая пауза после удара: он не бьёт сразу ещё и кулаком


func _can_cancel() -> bool:
	return active_time - _time_left >= MIN_HOLD


func blocks_movement() -> bool:
	return state == State.ACTIVE


func blocks_attack() -> bool:
	return state == State.ACTIVE or state == State.RECOVERY


func blocks_knockback() -> bool:
	return state == State.ACTIVE


func looped_animation() -> String:
	return "anchor" if state == State.ACTIVE else ""


func _on_activate() -> void:
	player.knockback = Vector3.ZERO
	player.walk_velocity = Vector3.ZERO
	Sfx.play("anchor", -4.0)
	Fx.dust(player.global_position, 18)
	Fx.pulse(player.global_position, 1.4, player.data.theme_color)
	# Заранее показываем, куда ударит: кольцо держится всё время действия.
	Fx.ring(player.global_position, RADIUS, player.data.theme_color, active_time)


# Вызывается и при обычном окончании, и при отмене. Если героя выбили из раунда
# или раунд закончился, удара нет.
func _on_finish() -> void:
	if not player.alive or player.frozen:
		return
	Sfx.play("shockwave", -3.0, 0.05)
	Fx.shake(0.3)
	Fx.dust(player.global_position, 20)
	Fx.pulse(player.global_position, RADIUS, player.data.theme_color)
	# Сектор 360° — это круг вокруг героя. Заодно ломает ящики и барьеры рядом.
	player.attack_sector(RADIUS, 360.0, DAMAGE, FORCE)


# Ботам: удар по земле скоро — отойти из круга.
func threatens(point: Vector3) -> bool:
	if state != State.ACTIVE or _time_left > 0.6:
		return false
	var offset := point - player.global_position
	offset.y = 0.0
	return offset.length() < RADIUS + 0.3


func bot_wants() -> bool:
	var near_edge := player.edge_distance(player.global_position) < 3.0
	for enemy in player.enemies():
		var to_me := player.global_position - enemy.global_position
		to_me.y = 0.0
		# Враг уже в круге удара и смотрит на нас, а сзади близко край — не отбросят.
		if to_me.length() < RADIUS - 0.4 and enemy.facing.dot(to_me.normalized()) > 0.6:
			return near_edge or randf() < 0.4
	return false

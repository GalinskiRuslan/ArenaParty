# Активная способность героя — отдельный узел-компонент внутри Player.
# Каждая конкретная способность (папка abilities) наследует этот класс
# и переопределяет только своё.
#
# Состояния: READY (готова) -> WINDUP (подготовка, видно врагам) ->
#            ACTIVE (действует) -> RECOVERY (восстановление) -> READY
# Перезарядка идёт отдельно и начинается сразу при нажатии.
extends Node
class_name Ability

signal ability_started
signal ability_finished

enum State { READY, WINDUP, ACTIVE, RECOVERY }

var player: Player
var state := State.READY
var cooldown_left := 0.0

# Сколько длится каждая стадия. Наследники задают свои числа в _configure().
var windup_time := 0.0
var active_time := 0.0
var recovery_time := 0.0

var _time_left := 0.0


func setup(owner_player: Player) -> void:
	player = owner_player
	_configure()


# ---------------------------------------------------------------------------
#  [ПЕРЕОПРЕДЕЛИТЬ]
# ---------------------------------------------------------------------------
func _configure() -> void:
	pass


func _can_use() -> bool:
	return true


func _on_windup() -> void:
	pass


func _on_activate() -> void:
	pass


func _on_active_tick(_delta: float) -> void:
	pass


func _on_finish() -> void:
	pass


# Можно ли прервать действие повторным нажатием (Якорь).
func _can_cancel() -> bool:
	return false


func blocks_movement() -> bool:
	return false


func blocks_attack() -> bool:
	return state == State.WINDUP or state == State.RECOVERY


func blocks_knockback() -> bool:
	return false


# Принудительная скорость (рывок). ZERO — не вмешиваемся.
func forced_velocity() -> Vector3:
	return Vector3.ZERO


# Поглотить удар (щит). true — удар не прошёл.
func absorb_hit(_attacker: Player) -> bool:
	return false


# Действует ли сейчас щит от способности.
func is_shielding() -> bool:
	return false


# Что сказать игроку, если способность сейчас применить нельзя.
func fail_text() -> String:
	return ""


func looped_animation() -> String:
	return ""


# Опасна ли готовящаяся способность для героя в этой точке? (для уворота ботов)
func threatens(_point: Vector3) -> bool:
	return false


# Захотел бы бот применить способность прямо сейчас?
func bot_wants() -> bool:
	return player.bot_target_distance() < 2.5


# ---------------------------------------------------------------------------
#  Общая механика
# ---------------------------------------------------------------------------
func is_ready() -> bool:
	return state == State.READY and cooldown_left <= 0.0


# 0 — только что использовали, 1 — готова. Для полоски в интерфейсе.
func readiness() -> float:
	return 1.0 - clampf(cooldown_left / cooldown_time(), 0.0, 1.0)


# Перезарядка и название: у второго умения они свои.
func cooldown_time() -> float:
	return player.data.ability_cooldown


func title() -> String:
	return player.data.ability_name


func try_use() -> void:
	if state == State.ACTIVE and _can_cancel():
		_finish()
		return
	if not is_ready() or player._windup_left >= 0.0 or player.down_left > 0.0 or player.dodge_left > 0.0:
		return
	# Две способности одновременно не применить.
	for other in player.powers:
		if other != self and other.state != State.READY:
			return
	if not _can_use():
		_show_fail()
		return
	player.end_protection()
	player.hidden_left = 0.0
	cooldown_left = cooldown_time()  # отсчёт начинается при активации
	Telemetry.log_event("ability_used", player, {"ability": title()})
	ability_started.emit()
	_enter(State.WINDUP, windup_time)
	_on_windup()
	if windup_time <= 0.0:
		_activate()


# Человеку объясняем, почему ничего не произошло. Боту незачем.
func _show_fail() -> void:
	if player.is_bot or fail_text() == "":
		return
	Sfx.play("denied", -6.0)
	Fx.popup(player.global_position + Vector3(0, 2.9, 0), fail_text(), Color(0.8, 0.8, 0.85))


func _enter(new_state: State, time: float) -> void:
	state = new_state
	_time_left = time


func _activate() -> void:
	_enter(State.ACTIVE, active_time)
	_on_activate()
	if active_time <= 0.0 and state == State.ACTIVE:
		_finish()


func _finish() -> void:
	_on_finish()
	ability_finished.emit()
	if recovery_time > 0.0:
		_enter(State.RECOVERY, recovery_time)
	else:
		_enter(State.READY, 0.0)


# Прервать. Оглушение сбивает подготовку; force (герой выбыл) — всё.
# Перезарядка при этом не возвращается.
func interrupt(force := false) -> void:
	if state == State.WINDUP or (force and state != State.READY):
		if state == State.ACTIVE:
			_on_finish()
		_enter(State.READY, 0.0)


func _physics_process(delta: float) -> void:
	if not player.frozen:
		cooldown_left = maxf(cooldown_left - delta, 0.0)
	if state == State.READY or not player.alive:
		return
	if state == State.ACTIVE:
		_on_active_tick(delta)
		if state != State.ACTIVE:
			return  # действие закончилось само
	_time_left -= delta
	if _time_left > 0.0:
		return
	match state:
		State.WINDUP: _activate()
		State.ACTIVE: _finish()
		State.RECOVERY: _enter(State.READY, 0.0)

# Основа всех ловушек. У каждой — один и тот же жизненный цикл:
#   IDLE (ждёт) -> WARNING (предупреждает) -> ACTIVE (бьёт) -> RECOVERY (пауза) -> IDLE
# У взламываемых есть ещё DISABLED: Глитч остановил механизм.
# Конкретная ловушка наследует этот класс и отвечает на вопрос "задета ли точка?".
extends Node3D
class_name Hazard

signal warning_started
signal activated
signal hit(player: Player)
signal deactivated

enum State { IDLE, WARNING, ACTIVE, RECOVERY, DISABLED }

const HIT_INTERVAL := 1.0   # одного игрока — не чаще раза в секунду

var hazard_id := "hazard"
var warning_time := 1.0
var active_time := 0.5
var recovery_time := 0.0
var damage := 10.0
var push := 0.0             # отбрасывание от центра ловушки, м/с
var stun := 0.0
var drops_item := false
var hackable := false
var warn_sound := "warn"
var active_sound := ""

var state := State.IDLE
var running := true         # false — раунд не идёт, ловушка спит
var _time_left := 0.0
var _last_hit: Dictionary[int, float] = {}   # номер игрока -> когда задели
var _clock := 0.0


func _ready() -> void:
	add_to_group("hazards")
	_build()
	if hackable:
		add_to_group("hackable")


# ---------------------------------------------------------------------------
#  [ПЕРЕОПРЕДЕЛИТЬ]
# ---------------------------------------------------------------------------
func _build() -> void:
	pass


# Внутри ли зоны эта точка?
func _contains(_point: Vector3) -> bool:
	return false


func _on_warning() -> void:
	pass


func _on_active() -> void:
	pass


func _on_stop() -> void:   # закончили бить (или нас прервали)
	pass


func _on_tick(_delta: float) -> void:
	pass


# ---------------------------------------------------------------------------
#  Жизненный цикл
# ---------------------------------------------------------------------------
func trigger() -> bool:
	if state != State.IDLE or not running:
		return false
	_enter(State.WARNING)
	return true


# Доля пройденного предупреждения, 0..1.
func progress() -> float:
	return clampf(1.0 - _time_left / warning_time, 0.0, 1.0) if state == State.WARNING else 0.0


func is_dangerous() -> bool:
	return state == State.WARNING or state == State.ACTIVE


# Опасно ли (сейчас или вот-вот) стоять в этой точке? Этим пользуются боты.
func threatens(point: Vector3) -> bool:
	return is_dangerous() and _contains(point)


func reset() -> void:
	if state == State.ACTIVE or state == State.WARNING:
		_on_stop()
	state = State.IDLE
	_time_left = 0.0
	_last_hit.clear()


# Глитч: механизм замирает. Если он предупреждал или бил, то после паузы
# снова ПРЕДУПРЕЖДАЕТ, а не бьёт сразу.
var _after_pause := State.IDLE


func pause(time: float) -> void:
	if not hackable or not running:
		return
	if state != State.DISABLED:
		_after_pause = State.WARNING if is_dangerous() else State.IDLE
		if is_dangerous():
			_on_stop()
	state = State.DISABLED
	_time_left = time
	Sfx.play("power_down", -5.0, 0.05)
	Fx.pixels(global_position + Vector3(0, 1, 0), Color(0.4, 1, 0.8))


func _enter(new_state: State) -> void:
	state = new_state
	match state:
		State.WARNING:
			_time_left = warning_time
			Telemetry.log_event("hazard_warning", null, {"hazard": hazard_id})
			Sfx.play(warn_sound, -8.0)
			warning_started.emit()
			_on_warning()
		State.ACTIVE:
			_time_left = active_time
			if active_sound != "":
				Sfx.play(active_sound, -4.0, 0.05)
			activated.emit()
			_on_active()
		State.RECOVERY:
			_time_left = recovery_time
			deactivated.emit()
			_on_stop()
		State.IDLE:
			_time_left = 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	if not running:
		return
	_on_tick(delta)
	if state == State.ACTIVE:
		_hit_everyone()
	if state == State.IDLE:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	match state:
		State.WARNING: _enter(State.ACTIVE)
		State.ACTIVE: _enter(State.RECOVERY)
		State.RECOVERY: _enter(State.IDLE)
		State.DISABLED: _enter(_after_pause)


func _hit_everyone() -> void:
	for player: Player in get_tree().get_nodes_in_group("players"):
		if not player.alive or absf(player.global_position.y - global_position.y) > 1.5:
			continue
		if not _contains(player.global_position):
			continue
		# Одно попадание не засчитываем дважды.
		if _clock - _last_hit.get(player.player_index, -99.0) < HIT_INTERVAL:
			continue
		_last_hit[player.player_index] = _clock
		var away := player.global_position - global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else player.facing * -1.0
		if player.take_hazard(hazard_id, damage, away * push, stun, drops_item):
			hit.emit(player)

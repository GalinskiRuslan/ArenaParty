# Мини-игра "Монеты": за отведённое время собрать больше всех.
# Толкнул соперника — он рассыпал часть монет. Упал в воду — потерял и ждёт.
extends Minigame

const COIN_SCENE := preload("res://scenes/coin.tscn")

@export_group("Монеты")
@export var round_time := 40.0          # длина раунда в секундах
@export var spawn_interval := 0.6       # как часто падает новая монета
@export var max_coins := 12             # больше этого на арене не бывает
@export_range(0, 1) var ruby_chance := 0.1
@export var ruby_value := 3
@export var drop_on_push := 2           # сколько монет рассыпает получивший удар
@export var lose_in_water := 3          # сколько теряет упавший в воду
@export var hurry_time := 10.0          # за сколько секунд до конца музыка ускоряется
@export var overtime_limit := 15.0      # сколько ждать решающую монету при ничьей

var coins := [0, 0, 0, 0]
var counters: Array[Label3D] = []       # числа над головами
var time_left := 0.0
var running := false                    # идёт ли время
var overtime := false
var _spawn_timer := 0.0
var _last_second := 0

@onready var clock_label: Label = $UI/Clock


# Очковый режим: упавший возвращается. Притягивать можно обычные монеты.
func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.respawn = true
	result.pullable_groups = ["coins"]
	result.item_weights = {"wood": 1.5, "bomb": 2.0, "ice": 2.0}
	return result


func _item_point() -> Vector3:
	return _random_point()  # не внутри камня


func arena_id() -> String:
	return "coins"


func skill_ready(op: String, player: Player, spec: Dictionary) -> bool:
	if op == "magnet":
		return _coins_near(player, spec.radius).size() > 0
	return true


func skill_bot_wants(op: String, player: Player, spec: Dictionary) -> bool:
	return op != "magnet" or _coins_near(player, spec.radius).size() >= 2


func _coins_near(player: Player, radius: float) -> Array:
	return get_tree().get_nodes_in_group("coins").filter(func(coin: Coin) -> bool:
		return coin.can_be_pulled() and coin.global_position.distance_to(player.global_position) <= radius)


func skill_op(op: String, player: Player, spec: Dictionary, _point: Vector3, target: Player) -> bool:
	match op:
		"magnet":
			for coin: Coin in _coins_near(player, spec.radius):
				coin.pull_to(player)
			Sfx.play("pull", -4.0)
			return true
		"steal":
			if target == null or not running or overtime:
				return false
			var amount := mini(spec.amount, coins[target.player_index])
			if amount == 0:
				return false
			_change_coins(target, -amount)
			_change_coins(player, amount)
			Fx.beam(target.global_position + Vector3(0, 1.2, 0), player.global_position + Vector3(0, 1.2, 0), Color(1, 0.85, 0.3))
			Fx.popup(player.global_position + Vector3(0, 2.9, 0), "+%d" % amount, Color(1, 0.85, 0.3))
			Sfx.play("coin", -4.0)
			return true
	return false


func _music() -> String:
	return "coins"


func _intro_text() -> String:
	return "МОНЕТЫ\nСобери больше всех"


func _go_text() -> String:
	return "Собирай!"


func _extra_score(index: int) -> String:
	return "  монет: %d" % coins[index]


func _prepare_round() -> void:
	coins = [0, 0, 0, 0]
	running = false
	overtime = false
	time_left = round_time
	_spawn_timer = 0.0
	_last_second = 0
	for coin in get_tree().get_nodes_in_group("coins"):
		coin.queue_free()

	counters.clear()
	for p in players:
		p.bot_goal = _bot_goal            # боты здесь ищут монеты, а не дерутся
		p.was_pushed.connect(_on_player_pushed)
		counters.append(_make_counter(p))
	_update_clock()


# Остров с пальмами посреди лагуны.
func _decorate() -> void:
	ArenaArt.polish($WorldEnvironment, 0.45, 1.15)
	$Arena/Mesh.material_override = ArenaArt.floor_material(Color(0.42, 0.72, 0.34), Color(0.33, 0.6, 0.3), 2)
	var sand := ArenaArt.disc($Arena, base_radius + 0.9, ArenaArt.floor_material(Color(0.95, 0.85, 0.6), Color(0.88, 0.75, 0.5), 2, 0.6), 0.3)
	sand.scale.y = 20.0
	sand.position.y = 0.05
	$Water.material_override = ArenaArt.water_material(Color(0.04, 0.42, 0.55), Color(0.2, 0.75, 0.75), base_radius + 0.7)
	$Water.position.y = -0.9
	for i in 5:
		var angle := PI * 0.72 + i * 0.42
		var spot := Vector3(sin(angle), 0, cos(angle)) * (base_radius + 3.4 + (i % 2) * 1.6)
		var islet := ArenaArt.ball(self, spot + Vector3(0, -0.9, 0), 1.7, Color(0.93, 0.82, 0.56), 0.5)
		islet.name = "Islet%d" % i
		ArenaArt.palm(self, spot + Vector3(0, -0.2, 0), 2.4 + (i % 3) * 0.5)
	for i in 9:
		var angle := TAU * i / 9.0 + 0.3
		var spot := Vector3(sin(angle), 0, cos(angle)) * (base_radius + 1.6 + (i % 3) * 1.2)
		ArenaArt.rock(self, spot + Vector3(0, -1.2, 0), 0.5 + (i % 3) * 0.2, Color(0.5, 0.48, 0.5))
	for rock in get_tree().get_nodes_in_group("rocks"):
		rock.get_node("Mesh").material_override = ArenaKit.toon(Color(0.52, 0.52, 0.56))
	ArenaArt.motes(self, Color(1, 1, 0.8), Vector3(9, 3, 8), 30, Vector3(0.4, 0.1, 0))


func _on_go() -> void:
	running = true
	for i in 5:
		_drop_coin_from_sky()


# ---------------------------------------------------------------------------
#  Время
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not running or round_over:
		return

	if time_left > hurry_time and time_left - delta <= hurry_time:
		Music.hurry(true)  # сработает один раз — в момент перехода через границу
	time_left -= delta
	_update_clock()

	if overtime:
		if time_left <= 0.0:
			running = false
			_finish_round(null)  # решающую монету так никто и не взял
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval
		if _coins_on_arena() < max_coins:
			_drop_coin_from_sky()

	if time_left <= 0.0:
		_on_time_up()


func _update_clock() -> void:
	var seconds := ceili(maxf(time_left, 0.0))  # ceili — округлить вверх до целого
	clock_label.text = str(seconds)
	var hurry := seconds <= 5 or overtime
	clock_label.modulate = Color(1, 0.4, 0.35) if hurry else Color.WHITE
	# Последние 5 секунд тикают — один раз на каждую новую секунду.
	if running and not overtime and seconds <= 5 and seconds > 0 and seconds != _last_second:
		_last_second = seconds
		Sfx.play("beep", -8.0)


func _on_time_up() -> void:
	var best := _leaders()
	if best.size() == 1:
		running = false
		_finish_round(best[0])
		return

	# Ничья: остаётся одна решающая монета в центре.
	overtime = true
	time_left = overtime_limit
	for coin in get_tree().get_nodes_in_group("coins"):
		coin.queue_free()
	_show_big_message("Решающая монета!")
	_clear_message_later(2.0)
	Sfx.play("go", -4.0)
	_add_coin(1).fall_to(Vector3.ZERO)


# Игроки, у которых больше всего монет (их может быть несколько).
func _leaders() -> Array[Player]:
	var top: int = coins.max()
	var result: Array[Player] = []
	for p in players:
		if coins[p.player_index] == top:
			result.append(p)
	return result


# ---------------------------------------------------------------------------
#  Монеты
# ---------------------------------------------------------------------------
func _add_coin(value: int) -> Coin:
	var coin := COIN_SCENE.instantiate() as Coin
	coin.value = value
	coin.collected.connect(_on_coin_collected)
	add_child(coin)
	return coin


func _drop_coin_from_sky() -> void:
	var value := ruby_value if randf() < ruby_chance else 1
	_add_coin(value).fall_to(_random_point())


# Случайное место на арене, не у самого края и не внутри камня.
func _random_point() -> Vector3:
	for attempt in 20:
		# sqrt нужен, чтобы точки ложились ровно, а не кучковались в центре.
		var distance := sqrt(randf()) * (base_radius - 1.8)
		var angle := randf() * TAU
		var point := Vector3(cos(angle), 0, sin(angle)) * distance
		if _is_free(point):
			return point
	return Vector3.ZERO


func _is_free(point: Vector3) -> bool:
	for rock: Node3D in get_tree().get_nodes_in_group("rocks"):
		var offset := rock.global_position - point
		offset.y = 0.0
		if offset.length() < 1.5:
			return false
	return true


func _coins_on_arena() -> int:
	return get_tree().get_nodes_in_group("coins").size()


func _on_coin_collected(coin: Coin, player: Player) -> void:
	if round_over:
		return
	_change_coins(player, coin.value)
	player.end_protection()  # подбор снимает защиту после возрождения
	Telemetry.log_event("item_collected", player, {"item": "coin", "value": coin.value})
	Sfx.play("ruby" if coin.value > 1 else "coin", -9.0, 0.05)
	Fx.sparkle(coin.global_position, Color(1, 0.3, 0.45) if coin.value > 1 else Color(1, 0.85, 0.3))

	if overtime:
		var best := _leaders()
		if best.size() == 1:
			running = false
			# call_deferred — закончить раунд чуть позже: сейчас мы внутри
			# расчёта физики, а победителя, возможно, придётся переставить.
			_finish_round.call_deferred(best[0])
		else:
			# Взял тот, кто не был лидером, и теперь лидеров снова несколько.
			_drop_overtime_coin.call_deferred()


func _drop_overtime_coin() -> void:
	_add_coin(1).fall_to(_random_point())


func _change_coins(player: Player, amount: int) -> void:
	var i := player.player_index
	coins[i] = maxi(coins[i] + amount, 0)
	counters[i].text = str(coins[i])
	# Число над головой подпрыгивает.
	var tween := counters[i].create_tween()
	counters[i].scale = Vector3.ONE * 1.6
	tween.tween_property(counters[i], "scale", Vector3.ONE, 0.25)
	_update_score()


func _on_player_pushed(player: Player) -> void:
	if not running or round_over or overtime:
		return
	var amount := mini(drop_on_push, coins[player.player_index])
	if amount == 0:
		return
	_change_coins(player, -amount)
	Sfx.play("coin_drop", -8.0, 0.1)
	for i in amount:
		# Разлетаются вокруг, но не дальше края арены.
		var angle := randf() * TAU
		var target := player.global_position + Vector3(cos(angle), 0, sin(angle)) * randf_range(1.5, 2.8)
		target.y = 0.0
		target = target.limit_length(base_radius - 1.2)
		if not _is_free(target):
			target = _random_point()
		_add_coin(1).scatter(player.global_position + Vector3(0, 1.5, 0), target)


# ---------------------------------------------------------------------------
#  Игроки
# ---------------------------------------------------------------------------
func _on_player_fell(player: Player) -> void:
	if round_over:
		return
	if not overtime:
		_change_coins(player, -lose_in_water)

	var my_round := round_id
	await get_tree().create_timer(CombatRules.RESPAWN_DELAY).timeout
	if my_round == round_id and not round_over and not player.alive:
		player.respawn(spawn_point(player.player_index) + Vector3(0, 4, 0), CombatRules.SPAWN_PROTECTION)


# Куда бежать боту. Выбирает одну из двух ближайших монет:
# так боты не сбиваются в одну толпу и оставляют шанс человеку.
func _bot_goal(bot: Player) -> Vector3:
	var list := get_tree().get_nodes_in_group("coins")
	if list.is_empty():
		return Vector3.ZERO
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return bot.global_position.distance_to(a.global_position) \
			< bot.global_position.distance_to(b.global_position))
	var choice := mini(randi() % 2, list.size() - 1)
	return list[choice].global_position


# Label3D — текст прямо в 3D-мире. Billboard = всегда повёрнут к камере.
func _make_counter(player: Player) -> Label3D:
	var label := Label3D.new()
	label.text = "0"
	label.font_size = 96
	label.outline_size = 24
	label.pixel_size = 0.008
	label.modulate = player.color.lightened(0.4)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true  # видно даже сквозь камни
	label.position = Vector3(0, 2.8, 0)
	player.add_child(label)
	return label

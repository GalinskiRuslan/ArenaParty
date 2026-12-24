# Общая основа всех мини-игр: создаёт игроков, ведёт отсчёт 3-2-1, показывает
# сообщения и счёт, заканчивает раунд и матч. Сам по себе ни к чему не прикреплён.
#
# Конкретная мини-игра пишет в своём скрипте "extends Minigame" и получает всё это
# готовым. Ей остаётся переопределить функции с пометкой [ПЕРЕОПРЕДЕЛИТЬ] —
# это называется НАСЛЕДОВАНИЕ.
extends Node3D
class_name Minigame

# preload загружает сцену заранее. Потом из неё можно "штамповать" копии.
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ITEM_SCENE := preload("res://scenes/item.tscn")

@export var round_restart_delay := 3.0
@export var match_end_delay := 4.0
@export var countdown_step := 0.8  # сколько секунд держится каждая цифра отсчёта
@export var intro_time := 2.2      # сколько держится вступление (название и цель)

@export_group("Ящики")
@export var item_interval := 6.0
@export var max_items := 3
@export var bonus_interval := 15.0   # как часто падает синий ящик с бонусом
@export var max_bonus_crates := 2

var players: Array[Player] = []
var round_over := false
var match_over := false
# Номер текущего раунда. Нужен, чтобы "старые" отложенные действия
# (await) поняли, что раунд уже сменился (например, нажали R), и ничего не делали.
var round_id := 0
var base_radius := 7.0      # радиус арены в начале раунда (берётся из редактора)
var rules: ArenaRules        # что разрешено на этой арене
var _item_timer := 0.0
var _bonus_timer := 0.0
var rng := RandomNumberGenerator.new()  # случайность этого раунда, со своим зерном
# Под ареной бездна, а не вода: падение без брызг.
var void_below := false

@onready var message_label: Label = $UI/Message
@onready var score_label: Label = $UI/Score
@onready var panels: Array[Node] = $UI/Panels.get_children()


func _ready() -> void:
	base_radius = _arena_radius()
	rules = _rules()
	Music.play(_music())
	_setup()
	_decorate()
	_start_round()


# ---------------------------------------------------------------------------
#  [ПЕРЕОПРЕДЕЛИТЬ] — эти функции каждая мини-игра пишет по-своему.
#  "pass" значит "ничего не делать".
# ---------------------------------------------------------------------------

# Один раз при загрузке сцены.
func _setup() -> void:
	pass


# Имя арены для книги умений (skill_book.gd). Пусто — вторых умений нет.
func arena_id() -> String:
	return ""


# Украшения: вода, камни, свет. На правила не влияют.
func _decorate() -> void:
	pass


# Особые действия умений: каждая арена выполняет свои (чинит плитки, крадёт монеты).
# skill_ready — есть ли смысл применять. skill_op — сделать. Вернуть true, если вышло.
func skill_ready(_op: String, _player: Player, _spec: Dictionary) -> bool:
	return true


func skill_op(_op: String, _player: Player, _spec: Dictionary, _point: Vector3, _target: Player) -> bool:
	return false


func skill_bot_wants(op: String, player: Player, spec: Dictionary) -> bool:
	return skill_ready(op, player, spec) and randf() < 0.15


# Перед каждым раундом, до отсчёта. Игроки уже созданы.
func _prepare_round() -> void:
	pass


# Прозвучало "поехали!", игроки разморожены.
func _on_go() -> void:
	pass


# Кто-то упал в воду.
func _on_player_fell(_player: Player) -> void:
	pass


# Правила арены: выживание или очки, есть ли ящики, что можно притягивать.
func _rules() -> ArenaRules:
	var result := ArenaRules.new()
	result.item_weights = {"wood": 3.0, "heavy": 2.0, "bomb": 2.0, "ice": 1.5}
	return result


# Куда упадёт новый ящик.
func _item_point() -> Vector3:
	var angle := randf() * TAU
	return Vector3(cos(angle), 0, sin(angle)) * sqrt(randf()) * base_radius * 0.5


# Сколько ящиков может лежать одновременно.
func _items_limit() -> int:
	return max_items


# Какая музыка играет (название из music.gd).
func _music() -> String:
	return "sumo"


# Радиус арены. Берём прямо из формы коллизии: поменяете размер
# в редакторе — боты и точки появления подстроятся сами.
func _arena_radius() -> float:
	return ($Arena/CollisionShape3D.shape as CylinderShape3D).radius


# Может ли победитель танцевать прямо здесь (не летит ли он в воду)?
func _is_safe_place(pos: Vector3) -> bool:
	return pos.y > -0.3


# Если нет — куда его переставить.
func _prepare_safe_place() -> Vector3:
	return Vector3(0, 0.1, 0)


# Вступление перед отсчётом: название и цель. Пусто — без вступления.
func _intro_text() -> String:
	return ""


# Что написать после отсчёта.
func _go_text() -> String:
	return "Поехали!"


# Добавка к строке игрока в таблице счёта, например "  монет: 5".
func _extra_score(_index: int) -> String:
	return ""


# ---------------------------------------------------------------------------
#  Раунд
# ---------------------------------------------------------------------------
func _start_round() -> void:
	# Удаляем игроков прошлого раунда.
	for p in players:
		p.queue_free()  # queue_free = "удали узел в конце кадра"
	players.clear()
	for group in ["items", "puddles", "decoys", "bonuses", "skill_objects", "weapons"]:
		for node in get_tree().get_nodes_in_group(group):
			node.remove_from_group(group)
			node.queue_free()
	rng.seed = randi()
	_item_timer = 4.0
	_bonus_timer = bonus_interval
	round_over = false
	round_id += 1
	Music.hurry(false)

	# Godot считает узлы по очереди, и у первого или последнего может быть крошечное
	# преимущество. Каждый раунд очередь случайная — в среднем всё честно.
	var order := [0, 1, 2, 3]
	order.shuffle()

	for i in 4:
		var p := PLAYER_SCENE.instantiate() as Player
		p.setup(i, i >= Game.human_players, Game.PLAYER_COLORS[i], base_radius,
			Game.hero_data(Game.hero_choice[i]), rules)

		# Расставляем по кругу и разворачиваем лицом к центру.
		p.position = spawn_point(i) + Vector3(0, 0.1, 0)
		p.facing = -spawn_point(i).normalized()

		# Подписываемся на сигнал "упал": когда он сработает,
		# Godot вызовет нашу функцию _on_player_fell.
		p.process_physics_priority = order[i]
		p.fell.connect(_on_player_fell)

		add_child(p)  # только теперь игрок появляется в мире
		p.setup_skill(SkillBook.find(arena_id(), p.data.id))
		players.append(p)
		panels[i].bind(p)

	Telemetry.start_match(name, Game.hero_choice, rng.seed)
	_prepare_round()
	_update_score()
	_run_countdown()


func spawn_point(index: int) -> Vector3:
	var angle := TAU * index / 4.0 + PI / 4.0
	return Vector3(cos(angle), 0.0, sin(angle)) * base_radius * 0.55


# Отсчёт 3-2-1. Функция с await работает "растянуто во времени":
# показала цифру, подождала, показала следующую — а игра всё это время идёт.
func _run_countdown() -> void:
	var my_round := round_id

	if _intro_text() != "":
		_show_big_message(_intro_text() + "\n" + Game.controls_hint())
		await get_tree().create_timer(intro_time).timeout
		if my_round != round_id:
			return

	for number in [3, 2, 1]:
		_show_big_message(str(number))
		Sfx.play("beep", -6.0)
		await get_tree().create_timer(countdown_step).timeout
		if my_round != round_id:
			return  # пока ждали, начался новый раунд — этот отсчёт больше не нужен

	_show_big_message(_go_text())
	Sfx.play("go", -4.0)
	for p in players:
		p.frozen = false
		if not p.is_bot and p.skill:
			Fx.popup(p.global_position + Vector3(0, 3.0, 0), "%s: %s" % [Game.key_name(p.player_index, "special"), p.skill.title()], p.data.theme_color)
	_on_go()
	_clear_message_later(1.0)


# Раунд окончен. winner = null значит "ничья".
func _finish_round(winner: Player) -> void:
	if round_over:
		return
	round_over = true
	Music.hurry(false)
	for p in players:
		p.frozen = true  # все замирают, победитель танцует
		p.defeated = p != winner

	if winner:
		if not winner.alive or not _is_safe_place(winner.global_position):
			winner.respawn(_prepare_safe_place())
		winner.celebrate()
		var index := winner.player_index
		Game.scores[index] += 1
		if Game.scores[index] >= Game.wins_needed():
			match_over = true
			_show_big_message("%s\nвыиграл матч!" % Game.player_name(index))
			Sfx.play("match_win", -3.0)
			Music.duck(3.0)
		else:
			_show_big_message("Раунд за: %s" % Game.player_name(index))
			Sfx.play("round_win", -3.0)
			Music.duck(1.0)
	else:
		_show_big_message("Ничья!")
	_update_score()
	Telemetry.log_event("match_ended", winner, {"scores": Game.scores})
	# print() выводит текст во вкладку Output внизу редактора — главный помощник в отладке.
	print("Конец раунда: ", message_label.text.replace("\n", " "), " Счёт: ", Game.scores)

	# await "ставит функцию на паузу", пока не сработает таймер,
	# при этом игра продолжает идти.
	var my_round := round_id
	await get_tree().create_timer(match_end_delay if match_over else round_restart_delay).timeout
	if my_round != round_id:
		return  # игрок уже нажал R и раунд сменился
	if match_over:
		Game.go_to_menu()
	elif not Game.go_to_next_minigame():
		_start_round()  # следующая игра — та же самая, сцену менять не нужно


# ---------------------------------------------------------------------------
#  Надписи и кнопки
# ---------------------------------------------------------------------------
# Показывает текст и делает "прыжок" надписи: из большой в обычную.
func _show_big_message(text: String) -> void:
	message_label.text = text
	message_label.pivot_offset = message_label.size / 2.0  # масштабировать от центра
	var tween := create_tween()
	message_label.scale = Vector2(1.8, 1.8)
	tween.tween_property(message_label, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Убрать надпись через несколько секунд, если её ещё не сменила другая.
func _clear_message_later(seconds: float) -> void:
	var text := message_label.text
	var my_round := round_id
	await get_tree().create_timer(seconds).timeout
	if my_round == round_id and message_label.text == text:
		message_label.text = ""


func _update_score() -> void:
	score_label.text = "Матч до %d побед\nR — заново, M — звук, Esc — в меню" % Game.wins_needed()
	for i in panels.size():
		panels[i].extra_text = _extra_score(i)


# Под этой ареной бездна? static — можно спросить из любого узла: Minigame.is_void(self).
static func is_void(node: Node) -> bool:
	var scene := node.get_tree().current_scene
	return scene is Minigame and scene.void_below


# Ящики: падают с неба, если правила арены разрешают.
func _physics_process(delta: float) -> void:
	if rules.item_weights.is_empty() or round_over or players.is_empty() or players[0].frozen:
		return
	_item_timer -= delta
	if _item_timer <= 0.0:
		_item_timer = item_interval
		var loose := _count_items(func(item: Item) -> bool: return rules.item_weights.has(item.data.id))
		if loose < _items_limit():
			_drop_crate(rules.pick_item(rng))

	# Синий ящик с бонусом — по своему расписанию и не больше двух сразу.
	if rules.bonus_weights.is_empty():
		return
	_bonus_timer -= delta
	if _bonus_timer <= 0.0:
		_bonus_timer = bonus_interval
		if _count_items(func(item: Item) -> bool: return item.data.id == "bonus") < max_bonus_crates:
			_drop_crate("bonus")


func _count_items(filter: Callable) -> int:
	return get_tree().get_nodes_in_group("items").filter(filter).size()


# Ящик не падает игроку на голову: ищем место подальше от всех.
func _drop_crate(id: String) -> void:
	for attempt in 12:
		var point := _item_point()
		if _is_point_free(point):
			spawn_item(id, point + Vector3(0, 8, 0))
			return


func _is_point_free(point: Vector3) -> bool:
	for p in players:
		var offset := p.global_position - point
		if p.alive and Vector2(offset.x, offset.z).length() < 1.6:
			return false
	for item: Item in get_tree().get_nodes_in_group("items"):
		if item.flat_distance(point) < 0.9:
			return false
	return true


func spawn_item(id: String, pos: Vector3) -> Item:
	var item := ITEM_SCENE.instantiate() as Item
	item.setup(Game.item_data(id))
	item.broken.connect(_on_item_broken)
	add_child(item)
	item.global_position = pos
	Telemetry.log_event("item_spawned", null, {"item": id})
	return item


# Из сломанного синего ящика выпадает один бонус.
func _on_item_broken(item: Item) -> void:
	if item.data.effect == ItemData.Effect.BONUS and not round_over:
		spawn_bonus(rules.pick_bonus(rng), item.global_position)


func spawn_bonus(id: String, pos: Vector3) -> Bonus:
	var bonus := Bonus.new()
	bonus.setup(Game.bonus_data(id))
	add_child(bonus)
	bonus.global_position = pos
	return bonus


# _unhandled_input получает нажатия, которые никто другой не обработал.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and not match_over:
			_start_round()
		elif event.physical_keycode == KEY_ESCAPE:
			Game.go_to_menu()

# Глобальный скрипт (Autoload). Godot создаёт его ОДИН раз при запуске игры
# и не удаляет при смене сцен. Поэтому здесь хранится всё, что должно
# "пережить" переход меню -> арена -> меню: настройки и счёт матча.
#
# Он зарегистрирован в Project Settings -> Globals -> Autoload под именем "Game",
# поэтому из любого скрипта можно написать Game.human_players или Game.go_to_menu().
extends Node

const MENU_SCENE := "res://scenes/menu.tscn"
const SELECT_SCENE := "res://scenes/select.tscn"
const ARENAS_SCENE := "res://scenes/arena_select.tscn"
const HELP_SCENE := "res://scenes/help.tscn"

# Виды ящиков. Паспорт каждого лежит в data/items/<имя>.tres
const ITEM_IDS: Array[String] = ["wood", "heavy", "bonus", "bomb", "ice", "fragile", "snowball", "capsule", "gold_capsule",
	"cargo", "steel", "dynamite", "volatile"]
# Бонусы из синих ящиков: data/bonuses/<имя>.tres
const BONUS_IDS: Array[String] = ["speed", "shield", "impulse", "medkit"]

# Герои. Паспорт каждого лежит в data/heroes/<имя>.tres
const HERO_IDS: Array[String] = ["glitch", "bolt", "volt", "flask", "bit", "mira", "fox", "grom"]

# Список мини-игр. Чтобы добавить новую, допишите сюда строку.
const MINIGAMES := [
	{"name": "Бои", "scene": "res://scenes/fight.tscn", "id": "fight"},
	{"name": "Монеты", "scene": "res://scenes/coins.tscn", "id": "coins"},
	{"name": "Шаткий пол", "scene": "res://scenes/tiles.tscn", "id": "tiles"},
	{"name": "Орбита", "scene": "res://scenes/orbit.tscn", "id": "orbit"},
	# long — длинный раунд (2.5–3 минуты), поэтому матч на этой арене до 2 побед.
	{"name": "Перегрузка", "scene": "res://scenes/overload.tscn", "id": "overload", "long": true},
	{"name": "Последняя льдина", "scene": "res://scenes/ice.tscn", "id": "ice", "long": true},
	{"name": "Безумный завод", "scene": "res://scenes/factory.tscn", "id": "factory", "long": true},
]

const PLAYER_COLORS := [
	Color(0.9, 0.2, 0.2),   # красный
	Color(0.2, 0.5, 0.95),  # синий
	Color(0.25, 0.8, 0.3),  # зелёный
	Color(0.95, 0.8, 0.15), # жёлтый
]
const COLOR_NAMES := ["красный", "синий", "зелёный", "жёлтый"]

# --- Настройки, которые выбираются в меню ---
var human_players := 1   # сколько людей (остальные — боты)
var wins_to_win := 3     # до скольких побед идёт матч
# Номер игры из MINIGAMES. Номер сразу за последней значит "вперемешку".
var selected_game := MINIGAMES.size()

# Кто каким героем играет (люди выбирают на экране выбора, ботам — случайно).
var hero_choice: Array[String] = ["glitch", "bolt", "volt", "bit"]

# --- Состояние текущего матча ---
var scores := [0, 0, 0, 0]
var current_game := 0    # какая мини-игра идёт сейчас


func _ready() -> void:
	_setup_inputs()


# Экран выбора арены (из меню по кнопке "Играть").
func go_to_arenas() -> void:
	get_tree().change_scene_to_file(ARENAS_SCENE)


func go_to_select() -> void:
	get_tree().change_scene_to_file(SELECT_SCENE)


func go_to_help() -> void:
	get_tree().change_scene_to_file(HELP_SCENE)


func item_data(id: String) -> ItemData:
	return load("res://data/items/%s.tres" % id)


func bonus_data(id: String) -> BonusData:
	return load("res://data/bonuses/%s.tres" % id)


# Сколько побед нужно. На длинной арене (если выбрана она одна) — не больше двух.
func wins_needed() -> int:
	return mini(wins_to_win, max_wins())


func max_wins() -> int:
	return 2 if not is_mixed() and MINIGAMES[selected_game].has("long") else 5


func hero_data(id: String) -> CharacterData:
	return load("res://data/heroes/%s.tres" % id)


# Ботам достаются случайные герои, которых ещё никто не взял.
func _pick_bot_heroes() -> void:
	var free := HERO_IDS.duplicate()
	for i in human_players:
		free.erase(hero_choice[i])
	free.shuffle()
	for i in range(human_players, 4):
		hero_choice[i] = free.pop_back()


func start_match() -> void:
	scores = [0, 0, 0, 0]
	_pick_bot_heroes()
	# change_scene_to_file удаляет текущую сцену и загружает новую.
	# Autoload (этот скрипт) при этом остаётся жить.
	current_game = randi() % MINIGAMES.size() if is_mixed() else selected_game
	get_tree().change_scene_to_file(MINIGAMES[current_game].scene)


func is_mixed() -> bool:
	return selected_game >= MINIGAMES.size()


# Вызывается после каждого раунда. В режиме "вперемешку" загружает следующую
# мини-игру по кругу и возвращает true. Иначе вернёт false: остаёмся здесь же.
func go_to_next_minigame() -> bool:
	if not is_mixed() or MINIGAMES.size() < 2:
		return false
	current_game = (current_game + 1) % MINIGAMES.size()
	print("Следующая игра: ", MINIGAMES[current_game].name)
	get_tree().change_scene_to_file(MINIGAMES[current_game].scene)
	return true


func go_to_menu() -> void:
	print("Переход в меню")
	get_tree().change_scene_to_file(MENU_SCENE)


func player_name(index: int) -> String:
	return "Игрок %d (%s)" % [index + 1, COLOR_NAMES[index]]


# ---------------------------------------------------------------------------
#  Управление. Обычно его настраивают в Project Settings -> Input Map,
#  но для 4 игроков с геймпадами проще создать действия кодом.
#  Действия называются p1_left, p1_right, p1_up, p1_down, p1_push и т.д.
#  Перенесено сюда из main.gd: настроить ввод нужно один раз на всю игру.
# ---------------------------------------------------------------------------
const KEYBOARD_LAYOUTS := [
	{"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "push": KEY_SPACE, "ability": KEY_E, "special": KEY_Q, "guard": KEY_F, "grab": KEY_SHIFT, "jump": KEY_C},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "push": KEY_ENTER, "ability": KEY_BACKSPACE, "special": KEY_BACKSLASH, "guard": KEY_SLASH, "grab": KEY_SHIFT, "jump": KEY_CTRL},
]
# Shift и Ctrl есть слева и справа. Первому игроку — левый, второму — правый.
const KEY_SIDES := [KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT]


# Как называется кнопка игрока — для подсказок на экране.
func key_name(index: int, action: String) -> String:
	if index >= KEYBOARD_LAYOUTS.size():
		return {"push": "A", "ability": "X", "special": "Y", "guard": "B", "grab": "RB", "jump": "LB"}.get(action, "?")
	if action == "grab":
		return "Shift" if index == 0 else "Правый Shift"
	if action == "jump" and index == 1:
		return "Правый Ctrl"
	return OS.get_keycode_string(KEYBOARD_LAYOUTS[index][action])


# Подсказка перед раундом про прыжок и ящики: клавиши обоих игроков и кнопка геймпада.
func controls_hint() -> String:
	return "%s / %s / %s — поднять и бросить ящик\n%s / %s / %s — прыжок" % [
		key_name(0, "grab"), key_name(1, "grab"), key_name(2, "grab"),
		key_name(0, "jump"), key_name(1, "jump"), key_name(2, "jump")]


func _setup_inputs() -> void:
	for i in 4:
		var prefix := "p%d_" % (i + 1)
		for action in ["left", "right", "up", "down", "push", "ability", "special", "guard", "grab", "jump"]:
			if not InputMap.has_action(prefix + action):
				InputMap.add_action(prefix + action, 0.25)

		# Клавиатура — только для первых двух игроков.
		if i < KEYBOARD_LAYOUTS.size():
			var layout: Dictionary = KEYBOARD_LAYOUTS[i]
			for action in layout:
				var key_event := InputEventKey.new()
				key_event.physical_keycode = layout[action]
				if layout[action] == KEY_SHIFT or layout[action] == KEY_CTRL:
					key_event.location = KEY_SIDES[i]
				InputMap.action_add_event(prefix + action, key_event)

		# Геймпад номер i -> игрок i+1. Левый стик, крестовина и кнопка A.
		_add_axis(prefix + "left", i, JOY_AXIS_LEFT_X, -1.0)
		_add_axis(prefix + "right", i, JOY_AXIS_LEFT_X, 1.0)
		_add_axis(prefix + "up", i, JOY_AXIS_LEFT_Y, -1.0)
		_add_axis(prefix + "down", i, JOY_AXIS_LEFT_Y, 1.0)
		_add_button(prefix + "left", i, JOY_BUTTON_DPAD_LEFT)
		_add_button(prefix + "right", i, JOY_BUTTON_DPAD_RIGHT)
		_add_button(prefix + "up", i, JOY_BUTTON_DPAD_UP)
		_add_button(prefix + "down", i, JOY_BUTTON_DPAD_DOWN)
		_add_button(prefix + "push", i, JOY_BUTTON_A)
		_add_button(prefix + "ability", i, JOY_BUTTON_X)
		_add_button(prefix + "special", i, JOY_BUTTON_Y)
		_add_button(prefix + "guard", i, JOY_BUTTON_B)
		_add_button(prefix + "grab", i, JOY_BUTTON_RIGHT_SHOULDER)
		_add_button(prefix + "jump", i, JOY_BUTTON_LEFT_SHOULDER)


func _add_axis(action: String, device: int, axis: JoyAxis, direction: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis
	ev.axis_value = direction
	InputMap.action_add_event(action, ev)


func _add_button(action: String, device: int, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	InputMap.action_add_event(action, ev)

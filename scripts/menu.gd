# Главное меню. Корневой узел — Control: это базовый тип для всего интерфейса
# (кнопки, надписи, панели). В отличие от Node3D, у Control есть
# прямоугольник на экране, якоря (anchors) и отступы.
extends Control

# "%Имя" — обращение к узлу с "уникальным именем" (в редакторе: правая кнопка
# по узлу -> "Доступ по уникальному имени"). Удобно тем, что путь не важен:
# узел можно переложить в другой контейнер, и код не сломается.
@onready var title: Label = %Title
@onready var play_button: Button = %PlayButton
@onready var players_button: Button = %PlayersButton
@onready var wins_button: Button = %WinsButton
@onready var music_button: Button = %MusicButton
@onready var sfx_button: Button = %SfxButton


func _ready() -> void:
	Music.play("menu")
	_refresh_texts()
	# Фокус — "какая кнопка сейчас выбрана". Без него клавиатура и геймпад
	# не смогут управлять меню, только мышь.
	play_button.grab_focus()

	# Звуки кнопок: щелчок при нажатии, тихий тик при переходе на кнопку.
	# Подключаем после grab_focus(), чтобы меню не тикало при открытии.
	for button: Button in find_children("*", "Button", true, false):
		button.pressed.connect(func() -> void: Sfx.play("click", -6.0))
		button.focus_entered.connect(func() -> void: Sfx.play("tick", -10.0))

	_animate_title()


# --- Эти функции подключены к сигналу pressed у кнопок (см. вкладку Узел -> Сигналы) ---

# "Играть" — сначала выбор арены, потом героев.
func _on_play_pressed() -> void:
	Game.go_to_arenas()


func _on_players_pressed() -> void:
	# % — остаток от деления: 0,1,2,3,4,0,1,... — число "ходит по кругу".
	Game.human_players = (Game.human_players + 1) % 5
	_refresh_texts()


func _on_wins_pressed() -> void:
	# 1..5 по кругу, а на длинной арене 1..2.
	Game.wins_to_win = Game.wins_needed() % Game.max_wins() + 1
	_refresh_texts()


func _on_music_pressed() -> void:
	Music.set_music_volume(_next_volume(Music.music_volume))
	_refresh_texts()


func _on_sfx_pressed() -> void:
	Music.set_sfx_volume(_next_volume(Music.sfx_volume))
	_refresh_texts()


# 0% -> 20% -> ... -> 100% -> 0%. Считаем в целых процентах:
# дробные числа копят крошечные ошибки (0.1 + 0.2 = 0.30000000000000004).
func _next_volume(value: float) -> float:
	var percent := roundi(value * 100.0) + 20
	return 0.0 if percent > 100 else percent / 100.0


func _on_help_pressed() -> void:
	Game.go_to_help()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _refresh_texts() -> void:
	music_button.text = "Музыка %d%%" % roundi(Music.music_volume * 100.0)
	sfx_button.text = "Звуки %d%%" % roundi(Music.sfx_volume * 100.0)

	var humans := Game.human_players
	if humans == 0:
		players_button.text = "Только боты (демо)"
	else:
		players_button.text = "Людей: %d  ·  Ботов: %d" % [humans, 4 - humans]

	if Game.wins_needed() == 1:
		wins_button.text = "Матч до 1 победы"
	else:
		wins_button.text = "Матч до %d побед" % Game.wins_needed()


# Заголовок плавно "дышит". Контейнеры расставляют узлы не сразу,
# а в конце кадра — поэтому ждём один кадр, чтобы узнать размер надписи.
func _animate_title() -> void:
	await get_tree().process_frame
	title.pivot_offset = title.size / 2.0
	var tween := create_tween().set_loops()  # set_loops() без числа = бесконечно
	tween.tween_property(title, "scale", Vector2(1.06, 1.06), 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(title, "scale", Vector2.ONE, 0.9) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

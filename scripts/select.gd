# Экран выбора героя. Каждый человек двигает свою рамку своими кнопками.
extends Control

const COLUMNS := 4

# Для каждого человека: какой герой под рамкой и подтверждён ли выбор.
var cursor: Array[int] = []
var ready_flags: Array[bool] = []
var starting := false

var _cards: Array[PanelContainer] = []
var _tags: Array[Label] = []
var _slots: Array[Label] = []
var _model: Node3D = null
var _shown := -1

@onready var grid: GridContainer = %Grid
@onready var slots: HBoxContainer = %Slots
@onready var info: RichTextLabel = %Info
@onready var turntable: Node3D = %Turntable


func _ready() -> void:
	Music.play("menu")
	if Game.human_players == 0:
		# Играют только боты: выбирать некому. call_deferred — после загрузки сцены.
		Game.start_match.call_deferred()
		return

	for i in Game.HERO_IDS.size():
		_add_card(i)
	for i in 4:
		var label := Label.new()
		label.custom_minimum_size = Vector2(170, 90)
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Game.PLAYER_COLORS[i].lightened(0.3))
		slots.add_child(label)
		_slots.append(label)
	for i in Game.human_players:
		# Вспоминаем прошлый выбор.
		cursor.append(Game.HERO_IDS.find(Game.hero_choice[i]))
		ready_flags.append(false)
	_show_hero(cursor[0])
	_refresh()


func _add_card(index: int) -> void:
	var hero := Game.hero_data(Game.HERO_IDS[index])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(165, 200)
	var column := VBoxContainer.new()
	card.add_child(column)

	var portrait := TextureRect.new()
	portrait.texture = hero.portrait
	portrait.custom_minimum_size = Vector2(145, 132)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	column.add_child(portrait)

	var title := Label.new()
	title.text = hero.display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", hero.theme_color.lightened(0.25))
	column.add_child(title)

	var tag := Label.new()  # кто сейчас выбрал эту карточку
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 14)
	column.add_child(tag)
	_tags.append(tag)

	card.gui_input.connect(_on_card_input.bind(index))
	grid.add_child(card)
	_cards.append(card)


# Мышь управляет выбором первого игрока: клик — выбрать, второй клик — подтвердить.
func _on_card_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if ready_flags[0]:
			return
		if cursor[0] == index:
			_confirm(0)
		else:
			_move_cursor(0, index)


func _process(delta: float) -> void:
	turntable.rotation.y += delta * 0.8
	if starting:
		return
	for i in cursor.size():
		var prefix := "p%d_" % (i + 1)
		if ready_flags[i]:
			if Input.is_action_just_pressed(prefix + "ability"):
				ready_flags[i] = false
				Sfx.play("tick", -8.0)
				_refresh()
			continue
		var column := cursor[i] % COLUMNS
		var row := cursor[i] / COLUMNS
		if Input.is_action_just_pressed(prefix + "left"):
			_move_cursor(i, row * COLUMNS + posmod(column - 1, COLUMNS))
		elif Input.is_action_just_pressed(prefix + "right"):
			_move_cursor(i, row * COLUMNS + posmod(column + 1, COLUMNS))
		elif Input.is_action_just_pressed(prefix + "up") or Input.is_action_just_pressed(prefix + "down"):
			_move_cursor(i, posmod(cursor[i] + COLUMNS, Game.HERO_IDS.size()))
		elif Input.is_action_just_pressed(prefix + "push"):
			_confirm(i)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.go_to_arenas()  # назад — снова к выбору арены


func _move_cursor(player: int, index: int) -> void:
	cursor[player] = index
	Sfx.play("tick", -8.0)
	_show_hero(index)
	_refresh()


func _confirm(player: int) -> void:
	ready_flags[player] = true
	Game.hero_choice[player] = Game.HERO_IDS[cursor[player]]
	Sfx.play("click", -4.0)
	if _model:
		Player.find_animator(_model).play("win", 0.1)
	_refresh()
	if not ready_flags.has(false):
		starting = true
		await get_tree().create_timer(0.8).timeout
		Game.start_match()


func _refresh() -> void:
	for i in _cards.size():
		var hero := Game.hero_data(Game.HERO_IDS[i])
		var box := StyleBoxFlat.new()
		box.bg_color = hero.theme_color.darkened(0.65)
		box.set_corner_radius_all(8)
		box.set_content_margin_all(8)
		box.set_border_width_all(4)
		box.border_color = Color(0, 0, 0, 0)
		var names := PackedStringArray()
		for p in cursor.size():
			if cursor[p] == i:
				box.border_color = Game.PLAYER_COLORS[p]
				names.append("Игрок %d%s" % [p + 1, " ✓" if ready_flags[p] else ""])
		_tags[i].text = ", ".join(names)
		_cards[i].add_theme_stylebox_override("panel", box)
	for i in 4:
		if i < cursor.size():
			var state := "готов!" if ready_flags[i] else "выбирает..."
			_slots[i].text = "Игрок %d\n%s\n%s" % [i + 1, Game.hero_data(Game.HERO_IDS[cursor[i]]).display_name, state]
		else:
			_slots[i].text = "Бот\nслучайный герой"


func _show_hero(index: int) -> void:
	if index == _shown:
		return
	_shown = index
	var hero := Game.hero_data(Game.HERO_IDS[index])
	if _model:
		_model.queue_free()
	var materials: Array[ShaderMaterial] = []
	_model = Player.make_model(hero, materials)
	turntable.add_child(_model)
	turntable.rotation.y = PI
	Player.find_animator(_model).play("idle")

	var color := hero.theme_color.lightened(0.25).to_html(false)
	info.text = "[font_size=26][b][color=#%s]%s — %s[/color][/b][/font_size]   [color=#9aa]%s[/color]\n" % [color, hero.display_name, hero.title, hero.role]
	info.text += "HP %d · скорость %.1f · масса ×%.2f · удар ×%.2f\n" % [hero.max_hp, hero.move_speed, hero.mass_factor, hero.attack_force]
	info.text += "Скорость %s   Сила %s\nЗащита %s   Контроль %s\n\n" % [_dots(hero.rating_speed, color), _dots(hero.rating_power, color), _dots(hero.rating_defence, color), _dots(hero.rating_control, color)]
	info.text += "[b]%s[/b] (%d с): %s\n" % [hero.ability_name, hero.ability_cooldown, hero.ability_text]
	info.text += _skill_text(hero, color)
	info.text += "[b]Пассивно:[/b] %s" % hero.passive_text


# Второе умение: если арена выбрана — подробно, если игры вперемешку — списком.
func _skill_text(hero: CharacterData, color: String) -> String:
	if not Game.is_mixed():
		var spec := SkillBook.find(Game.MINIGAMES[Game.selected_game].id, hero.id)
		return "[color=#%s][b]%s[/b][/color] (%s, %d с): %s\n" % [color, spec.name, SkillBook.ARENA_NAMES[Game.MINIGAMES[Game.selected_game].id], spec.cd, spec.text]
	var names := PackedStringArray()
	for arena in SkillBook.ARENAS:
		names.append("%s — [color=#%s]%s[/color]" % [SkillBook.ARENA_NAMES[arena], color, SkillBook.find(arena, hero.id).name])
	return "[b]Второе умение:[/b] " + ", ".join(names) + "\n"


func _dots(value: int, color: String) -> String:
	return "[color=#%s]%s[/color][color=#445]%s[/color]" % [color, "■".repeat(value), "■".repeat(5 - value)]

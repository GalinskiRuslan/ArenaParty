# Экран выбора арены: карточки с картинками всех мини-игр.
# Выбрали арену — весь матч идёт только на ней. "Вперемешку" — каждый раунд новая.
# Весь экран собран кодом: так проще сделать одинаковые карточки в цикле.
extends Control

# Короткое описание каждой арены (ключ — id из Game.MINIGAMES).
const BLURBS := {
	"fight": "Ринг со стенами: серии ударов, блок и перекат.",
	"coins": "Остров с монетами: собери больше всех.",
	"tiles": "Плитки рушатся под ногами — не стой на месте.",
	"orbit": "Станция в космосе: динамитом выбивай пол из-под соперников.",
	"overload": "Ток в полу, волны реактора и излучатели.",
	"ice": "Скользкая льдина трескается и тонет.",
	"factory": "Носи капсулы в свой контейнер, берегись пресса.",
	"mixed": "Каждый раунд — новая арена.",
}
const CARD_SIZE := Vector2(290, 262)

var _buttons: Array[Button] = []


func _ready() -> void:
	Music.play("menu")
	var background := ColorRect.new()
	background.color = Color(0.16, 0.36, 0.62)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var title := Label.new()
	title.text = "Выбор арены"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1, 0.86, 0.35))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
	title.add_theme_constant_override("outline_size", 10)
	title.position = Vector2(40, 16)
	add_child(title)

	# GridContainer сам раскладывает карточки по 4 в ряд.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.position = Vector2(40, 88)
	add_child(grid)
	for i in Game.MINIGAMES.size() + 1:  # +1 — карточка "Вперемешку"
		_add_card(grid, i)

	var hint := Label.new()
	hint.text = "Стрелки + Enter или геймпад: крестовина + A.  Esc — назад"
	hint.add_theme_font_size_override("font_size", 16)
	hint.position = Vector2(40, 668)
	add_child(hint)

	var back := Button.new()
	back.text = "Назад"
	back.add_theme_font_size_override("font_size", 22)
	back.position = Vector2(1080, 652)
	back.custom_minimum_size = Vector2(160, 48)
	back.pressed.connect(_back)
	add_child(back)

	# Фокус сразу на арене, выбранной в прошлый раз: Enter — и дальше.
	_buttons[clampi(Game.selected_game, 0, _buttons.size() - 1)].grab_focus()
	for button: Button in find_children("*", "Button", true, false):
		button.focus_entered.connect(func() -> void: Sfx.play("tick", -10.0))


func _add_card(grid: GridContainer, index: int) -> void:
	var mixed := index >= Game.MINIGAMES.size()
	var id: String = "mixed" if mixed else Game.MINIGAMES[index].id
	var button := Button.new()
	button.custom_minimum_size = CARD_SIZE
	# Рамка: обычная — тонкая, у выбранной (фокус или мышь) — толстая жёлтая.
	button.add_theme_stylebox_override("normal", _frame(Color(0.1, 0.14, 0.26), Color(0.45, 0.55, 0.75), 2))
	button.add_theme_stylebox_override("hover", _frame(Color(0.14, 0.2, 0.36), Color(1, 0.86, 0.35), 4))
	button.add_theme_stylebox_override("focus", _frame(Color(0, 0, 0, 0), Color(1, 0.86, 0.35), 5))
	button.add_theme_stylebox_override("pressed", _frame(Color(0.2, 0.26, 0.42), Color(1, 0.95, 0.6), 5))
	button.pressed.connect(_choose.bind(index))
	grid.add_child(button)
	_buttons.append(button)

	# Содержимое карточки. MOUSE_FILTER_IGNORE — чтобы клик доставался кнопке, а не картинке.
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	column.add_theme_constant_override("separation", 4)
	button.add_child(column)

	var picture := TextureRect.new()
	picture.texture = load("res://models/ui/arena_%s.png" % id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = Vector2(CARD_SIZE.x - 16, 154)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)

	var name_label := Label.new()
	name_label.text = "Вперемешку" if mixed else Game.MINIGAMES[index].name
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", Color(1, 0.86, 0.35))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(name_label)

	var text := Label.new()
	text.text = BLURBS[id]
	if not mixed and Game.MINIGAMES[index].has("long"):
		text.text += " Долгая: матч до 2 побед."
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(CARD_SIZE.x - 16, 0)
	text.add_theme_font_size_override("font_size", 14)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(text)


func _frame(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(10)
	box.draw_center = fill.a > 0.0
	return box


# Выбрали: запоминаем и идём выбирать героев. Матч будет только на этой арене.
func _choose(index: int) -> void:
	Sfx.play("click", -6.0)
	Game.selected_game = index
	Game.go_to_select()


func _back() -> void:
	Sfx.play("click", -6.0)
	Game.go_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()

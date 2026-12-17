# Справка по ящикам. Список строится сам из файлов data/items:
# добавите новый вид ящика — он появится и здесь.
extends Control

@onready var list: GridContainer = %List
@onready var skills: GridContainer = %Skills
@onready var tab_button: Button = %TabButton


func _ready() -> void:
	for id in Game.ITEM_IDS:
		var item := Game.item_data(id)
		_add_card(item.display_name, item.description, item.color, item.icon)
	for id in Game.BONUS_IDS:
		var bonus := Game.bonus_data(id)
		_add_card("Бонус: " + bonus.display_name, bonus.description, bonus.color, bonus.icon)
	for id in Weapon.KIND_IDS:
		var weapon: Dictionary = Weapon.KINDS[id]
		_add_card("Оружие: " + weapon.name, "Орбита. " + weapon.text + " Поднять — кнопка подъёма рядом с ним.",
			weapon.color.lightened(0.2), load("res://models/items/w_%s_icon.png" % id))
	_fill_skills()
	tab_button.pressed.connect(_switch)
	%BackButton.pressed.connect(_back)
	%BackButton.grab_focus()


func _add_card(card_name: String, description: String, color: Color, picture: Texture2D) -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = color.darkened(0.75)
	frame.border_color = color
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(8)
	frame.set_content_margin_all(8)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", frame)
	card.custom_minimum_size = Vector2(292, 118)
	list.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = picture
	icon.custom_minimum_size = Vector2(60, 60)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var title := Label.new()
	title.text = card_name
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", color.lightened(0.35))
	column.add_child(title)
	var text := Label.new()
	text.text = description
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 13)
	column.add_child(text)


# Вторая страница: таблица умений, строка — герой, столбец — арена.
func _switch() -> void:
	Sfx.play("click", -6.0)
	skills.visible = not skills.visible
	list.get_parent().visible = not skills.visible  # список ящиков лежит в прокрутке
	$Hint.visible = not skills.visible
	$Title.text = "Умения на аренах" if skills.visible else "Ящики"
	tab_button.text = "Ящики" if skills.visible else "Умения"


func _fill_skills() -> void:
	_add_cell("", Color.WHITE, "", 70)
	for arena in SkillBook.ARENAS:
		_add_cell(SkillBook.ARENA_NAMES[arena], Color(1, 0.86, 0.35), "", 160)
	for id in Game.HERO_IDS:
		var hero := Game.hero_data(id)
		_add_cell(hero.display_name, hero.theme_color.lightened(0.3), "", 70)
		for arena in SkillBook.ARENAS:
			var spec := SkillBook.find(arena, id)
			_add_cell(spec.name, hero.theme_color.lightened(0.35), spec.text, 160)


func _add_cell(title: String, color: Color, body: String, width: int) -> void:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.custom_minimum_size = Vector2(width, 0)
	label.add_theme_font_size_override("normal_font_size", 11)
	label.add_theme_font_size_override("bold_font_size", 13)
	label.text = "[b][color=#%s]%s[/color][/b]" % [color.to_html(false), title]
	if body != "":
		label.text += "\n" + body
	skills.add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()


func _back() -> void:
	Sfx.play("click", -6.0)
	Game.go_to_menu()

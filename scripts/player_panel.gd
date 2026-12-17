# Плашка игрока внизу экрана: портрет, здоровье, перезарядка, победы.
extends PanelContainer
class_name PlayerPanel

var player: Player
var extra_text := ""

var _portrait: TextureRect
var _name: Label
var _hp: ProgressBar
var _cooldown: ProgressBar
var _skill: ProgressBar
var _guard: ProgressBar
var _info: Label


# Собираем плашку кодом: рамка -> [портрет | столбик с полосками].
func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(72, 72)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	row.add_child(_portrait)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 3)
	row.add_child(column)

	_name = _make_label(16)
	column.add_child(_name)
	_hp = _make_bar(Color(0.35, 0.85, 0.4), 14)
	column.add_child(_hp)
	_cooldown = _make_bar(Color(0.4, 0.75, 1.0), 7)
	column.add_child(_cooldown)
	_skill = _make_bar(Color(1.0, 0.85, 0.4), 7)
	column.add_child(_skill)
	_guard = _make_bar(Color(0.75, 0.85, 0.95), 4)
	column.add_child(_guard)
	_info = _make_label(14)
	column.add_child(_info)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.clip_text = true
	return label


func _make_bar(color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	bar.max_value = 1.0
	bar.step = 0.0
	bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.55)))
	bar.add_theme_stylebox_override("fill", _box(color))
	return bar


func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box


# Привязать плашку к персонажу (каждый раунд персонажи новые).
func bind(new_player: Player) -> void:
	player = new_player
	_portrait.texture = player.data.portrait
	var who := "Бот" if player.is_bot else "Игрок %d" % (player.player_index + 1)
	_name.text = "%s · %s" % [who, player.data.display_name]
	var frame := _box(Color(0.08, 0.09, 0.14, 0.85))
	frame.border_color = player.color
	frame.set_border_width_all(3)
	frame.set_content_margin_all(6)
	add_theme_stylebox_override("panel", frame)


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var share := player.hp / player.data.max_hp
	_hp.value = share if player.alive else 0.0
	# Чем меньше здоровья, тем краснее полоска.
	(_hp.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(0.9, 0.3, 0.25).lerp(Color(0.35, 0.85, 0.4), share)
	var ready := player.ability.readiness()
	_cooldown.value = ready
	(_cooldown.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = \
		player.data.theme_color if ready >= 1.0 else player.data.theme_color.darkened(0.45)
	_skill.visible = player.skill != null
	if player.skill:
		_skill.value = player.skill.readiness()
		(_skill.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(1.0, 0.85, 0.4) if _skill.value >= 1.0 else Color(0.5, 0.42, 0.25)
	_guard.visible = player.rules.combat
	_guard.value = player.guard_meter / CombatRules.GUARD_MAX
	_info.text = "★".repeat(Game.scores[player.player_index]) + extra_text
	# Действующие усиления: "скорость 3с".
	for kind: String in player.buffs:
		_info.text += "  %s %dс" % [{"speed": "скорость", "shield": "щит", "light": "лёгкость", "shock": "ток", "skates": "коньки", "steady": "шипы", "porter": "курьер"}.get(kind, kind), ceili(player.buffs[kind].left)]
	modulate.a = 1.0 if player.alive else 0.5

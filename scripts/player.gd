# Персонаж: движение, удар, здоровье, эффекты, анимация и мозг бота.
# Прикреплён к корневому узлу сцены player.tscn.
#
# Сам персонаж НЕ знает, какой он герой: все числа и модель берёт из data
# (CharacterData), а способность — это отдельный дочерний узел (Ability).
#
# CharacterBody3D — тело, которое двигается кодом (а не физикой само по себе)
# и умеет корректно сталкиваться со стенами и полом через move_and_slide().
extends CharacterBody3D
class_name Player

signal fell(player: Player)        # выбыл: упал в воду или закончилось здоровье
signal was_pushed(player: Player)  # "меня ударили"
signal hp_changed(player: Player)

const TOON_SHADER := preload("res://models/toon.gdshader")
const OUTLINE_SHADER := preload("res://models/outline.gdshader")

const MODEL_ZOOM := 1.1
const FALL_LIMIT := -6.0  # ниже этой высоты считаем, что игрок выбыл
const WATER_LEVEL := -4.0 # высота воды: здесь брызги и всплеск

var data: CharacterData        # паспорт героя
var ability: Ability           # его активная способность
var skill: ArenaSkill = null   # второе умение — своё на каждой арене
var powers: Array[Ability] = [] # обе способности вместе
var rules: ArenaRules          # правила текущей арены

var player_index := 0
var is_bot := false
var color := Color.WHITE       # цвет ИГРОКА (кольцо под ногами), а не героя
var arena_radius := 7.0
var arena_half := Vector2.ZERO # у прямоугольной арены — половина её размеров
var alive := true
var frozen := true  # пока true — персонаж не слушается управления (идёт отсчёт)

var facing := Vector3.FORWARD      # куда смотрит (FORWARD в Godot = -Z)
var walk_velocity := Vector3.ZERO  # собственное движение
var knockback := Vector3.ZERO      # внешняя скорость от ударов
var lunge := Vector3.ZERO          # короткий выпад при ударе
var hit_cooldown := 0.0

# То, что "хочет" сделать персонаж в этом кадре.
# Заполняется либо из клавиатуры/геймпада, либо мозгом бота.
var move_dir := Vector3.ZERO
var wants_push := false
var wants_ability := false
var wants_skill := false
var wants_guard := false       # держит блок (только в боях)
var wants_dodge := false
var wants_grab := false        # кнопка подъёма: поднять предмет или бросить его
var wants_jump := false        # кнопка прыжка
var _grab_buffer := 0.0        # нажал чуть раньше, чем подошёл, — нажатие не пропадает

# --- Бой: серия ударов, блок, перекат ---
var strike_kind := ""          # чем бьём сейчас: "" — обычный удар, "light", "finish"
var _strike_spec: Dictionary = {}
var _combo_step := 0
var _combo_left := 0.0         # сколько ещё можно продолжить серию
var _push_buffer := 0.0        # нажали чуть раньше срока — запомним
var guarding := false
var guard_meter := CombatRules.GUARD_MAX
var dodge_left := 0.0
var _dodge_dir := Vector3.ZERO
var _dodge_cooldown := 0.0
var down_left := 0.0           # сбит с ног
var _juggle := 0               # сколько ударов подряд пропустил
var _juggle_left := 0.0
var hidden_left := 0.0         # невидимость
var _shock_hits: Dictionary[int, float] = {}

# --- Здоровье и эффекты ---
var hp := 100.0
var last_attacker: Player = null
var last_hazard := ""             # какая ловушка задела последней (для статистики)
var stun_left := 0.0
var stun_immunity := 0.0
var protection_left := 0.0         # защита после возрождения
var grip_loss := 0.0               # потеря сцепления (0..0.5) от луж
var _slows: Array[Dictionary] = [] # действующие замедления: {power, left}
var _windup_left := -1.0           # замах: сколько осталось до удара
# Временные усиления из ящиков: вид -> {power, left, color}
var buffs: Dictionary[String, Dictionary] = {}
var _aura_timer := 0.0

var held_item: Item = null         # ящик в руках
var weapon: Weapon = null          # монтировка, труба или дубинка
var _lift_item: Item = null        # ящик, который сейчас поднимаем
var _throwing := false             # идёт замах для броска
var _pickup_block := 0.0           # пока больше нуля, подбирать нельзя

var _action_prefix := ""

# --- Переменные анимации ---
var celebrating := false     # танцует после победы в раунде
var defeated := false        # грустит после проигранного раунда
var _action_anim_left := 0.0 # сколько секунд ещё играть разовую анимацию
var _last_anim := ""
var _lean_now := Vector2.ZERO
var _last_local := Vector3.ZERO
var _fall_speed := 0.0
var _was_on_floor := true    # стоял ли на полу в прошлом кадре (чтобы поймать приземление)
var _squash_tween: Tween
var _materials: Array[ShaderMaterial] = []
var _flash := 0.0
var _splashed := false       # всплеск уже был (чтобы не повторять каждый кадр)
var _step_timer := 0.0       # сколько осталось до следующего звука шага

# --- Переменные бота ---
var _bot_target: Node3D = null
var _bot_think_timer := 0.0
var _bot_wobble := Vector3.ZERO
# Callable — "функция, положенная в переменную". Мини-игра может дать боту
# свою цель (например, "беги к монете"). Пусто — бот просто дерётся.
var bot_goal := Callable()
var bot_goal_point := Vector3.ZERO
var bot_think_time := Vector2(0.3, 0.8)  # как часто думает: от и до, секунд
var bot_wobble_scale := 0.6              # насколько неточно бежит к цели
var _bot_ability_timer := 1.0
var _bot_dodges := true    # решил ли уворачиваться в этот раз (боты не идеальны)
# Ещё две функции от арены: "опасно ли в этой точке" и "куда шагнуть по пути к цели".
var bot_danger := Callable()
var bot_path := Callable()
# Насколько бот драчлив: 1 — всё время лезет в драку, 0.3 — чаще гуляет и собирает
# предметы. На больших аренах с ловушками без этого бой кончался за 15 секунд.
var bot_aggression := 1.0
var bot_attack_chance := 0.07  # шанс ударить в каждый шаг физики, когда враг рядом
var bot_roam := Callable()     # где погулять, если драться не хочется
var bot_item_reach := Vector2(3.0, 7.0)  # за ящиком идёт: в драке / в спокойную минуту, метров
var _bot_engaged := true
var _bot_item_target: Node3D = null   # за каким ящиком или оружием идёт
var _bot_guard_left := 0.0
var _bot_mood_timer := 0.0
var _bot_roam_point := Vector3.ZERO
var _bot_alarmed := false      # заметил опасность под ногами
var _bot_reaction := 0.0       # сколько ещё "соображает", прежде чем убегать
var _bot_escape := Vector3.ZERO
var _bot_escape_timer := 0.0
var _bot_way := Vector3.ZERO
var _bot_way_timer := 0.0
var _bot_stuck := 0.0          # сколько времени бежит, но не двигается
var _bot_sidestep := 0.0
var _bot_side := Vector3.ZERO

var animator: AnimationPlayer
var _skeleton: Skeleton3D
# Дерево анимаций: внизу "ноги" (бег, стойка...), сверху разовые действия.
var _tree: AnimationTree
var _base_anim := ""                 # что сейчас делают ноги
var _action_name := ""               # какое разовое действие идёт
var _push_alt := false               # следующий обычный удар — другой рукой
var _action_total := 0.0
var _action_full := false            # действие всем телом (иначе только верх)
var _upper_clip: AnimationNodeAnimation
var _full_clip: AnimationNodeAnimation
var _look: LookAtModifier3D
var _look_target: Marker3D
# Visual — "подставка" под 3D-модель. Наклоняем и сплющиваем только её:
# это картинка, а физика (CollisionShape3D) остаётся ровной.
@onready var visual: Node3D = $Visual
@onready var ring: MeshInstance3D = $Ring
@onready var collision: CollisionShape3D = $CollisionShape3D


# Вызывается менеджером игры ДО добавления в сцену.
func setup(index: int, bot: bool, col: Color, radius: float, hero: CharacterData, arena: ArenaRules) -> void:
	player_index = index
	is_bot = bot
	color = col
	arena_radius = radius
	data = hero
	rules = arena
	hp = data.max_hp
	_action_prefix = "p%d_" % (index + 1)  # "p1_", "p2_" ... имена действий ввода


# _ready() — вызывается один раз, когда узел и все его дети готовы.
func _ready() -> void:
	# Не считать других игроков "движущейся платформой": иначе того, кто стоит у кого-то
	# на голове, подбрасывает в небо, когда нижний резко переставлен.
	platform_floor_layers = 0
	collision_mask = Item.WORLD_MASK | Item.SOLID_LAYER  # пол, стены и твёрдые ящики
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	add_to_group("players")  # группы — удобный способ найти все похожие узлы

	var model := make_model(data, _materials)
	visual.add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	animator = find_animator(model)
	_setup_look()
	_build_animation_tree()
	_play("idle")

	# Способность: создаём узел и вешаем на него скрипт героя.
	var node := Node.new()
	node.set_script(data.ability_script)
	node.name = "Ability"
	ability = node as Ability
	ability.setup(self)
	add_child(ability)
	powers.append(ability)

	# Кольцо под ногами: цвет игрока. По герою игрока уже не отличить.
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = color
	ring.material_override = ring_material

	rotation.y = atan2(-facing.x, -facing.z)


# Умение арены. Пустой словарь — на этой арене его нет.
func setup_skill(spec: Dictionary) -> void:
	if spec.is_empty():
		return
	skill = ArenaSkill.new()
	skill.name = "Skill"
	skill.spec = spec
	skill.setup(self)
	add_child(skill)
	powers.append(skill)


# Скелет модели: к его костям крепится оружие.
func skeleton() -> Skeleton3D:
	return _skeleton


# Голова поворачивается к ближайшему сопернику. LookAtModifier3D — готовый узел
# Godot: после анимации он доворачивает выбранную кость к цели, плавно и
# не дальше заданного угла. Цель — невидимая точка, которую мы двигаем сами.
func _setup_look() -> void:
	_look_target = Marker3D.new()
	_look_target.top_level = true   # не крутится вместе с героем
	add_child(_look_target)
	_look = LookAtModifier3D.new()
	_look.bone_name = "Head"
	_look.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z   # модели смотрят в +Z
	_look.primary_rotation_axis = Vector3.AXIS_Y
	_look.use_angle_limitation = true
	_look.symmetry_limitation = true
	_look.primary_limit_angle = deg_to_rad(110.0)   # влево-вправо до 55°
	_look.secondary_limit_angle = deg_to_rad(50.0)  # вверх-вниз до 25°
	_look.duration = 0.25
	_look.influence = 0.0
	_skeleton.add_child(_look)
	_look.target_node = _look.get_path_to(_look_target)


func _update_look(delta: float) -> void:
	# Во время падений, кувырков и танцев голова слушается только анимации.
	var calm := alive and down_left <= 0.0 and dodge_left <= 0.0 and knockback.length() < 3.0 \
		and not celebrating and not defeated and global_position.y > -0.3
	var point := global_position + facing * 4.0 + Vector3(0, 1.4, 0)
	var best := 9.0
	for other in enemies():
		var offset := other.global_position - global_position
		offset.y = 0.0
		# Только того, кто впереди или сбоку: за спину не оборачиваемся.
		if offset.length() < best and facing.dot(offset.normalized()) > -0.2 and other.hidden_left <= 0.0:
			best = offset.length()
			point = other.global_position + Vector3(0, 1.4, 0)
	_look_target.global_position = _look_target.global_position.lerp(point, minf(8.0 * delta, 1.0))
	_look.influence = move_toward(_look.influence, 0.8 if calm else 0.0, 4.0 * delta)


# Мини-игра, в которой мы находимся.
func arena() -> Minigame:
	return get_parent() as Minigame


# Вопросы сразу к обеим способностям. any() — "есть ли хоть одна, для которой да".
func _blocks_movement() -> bool:
	return down_left > 0.0 or powers.any(func(p: Ability) -> bool: return p.blocks_movement())


func _blocks_attack() -> bool:
	return powers.any(func(p: Ability) -> bool: return p.blocks_attack())


# Стоит как скала (Якорь): отбросить нельзя.
func holds_ground() -> bool:
	return powers.any(func(p: Ability) -> bool: return p.blocks_knockback())


# Создать модель героя с материалами. static — функцию можно вызвать без
# персонажа: Player.make_model(...). Так делают двойник Миры и экран выбора.
static func make_model(hero: CharacterData, materials: Array[ShaderMaterial]) -> Node3D:
	var model := hero.model_scene.instantiate() as Node3D
	# Герои на 10% крупнее своей физической формы: так их лучше видно издалека.
	model.scale = Vector3.ONE * hero.model_scale * MODEL_ZOOM
	model.position.y = hero.model_offset * MODEL_ZOOM
	model.rotation.y = PI  # модели смотрят в +Z, а "вперёд" в Godot — это -Z

	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("color_texture", hero.color_texture)
	# next_pass — нарисовать модель ещё раз другим материалом: это контур.
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	mat.next_pass = outline
	materials.append(mat)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat

	var anim := find_animator(model)
	for looped in ["idle", "stance", "run", "fly", "win", "lose", "hurt", "carry_idle", "carry_run", "anchor", "guard", "dash"]:
		anim.get_animation(looped).loop_mode = Animation.LOOP_LINEAR
	return model


static func find_animator(model: Node3D) -> AnimationPlayer:
	return model.find_children("*", "AnimationPlayer", true, false)[0]


# _physics_process(delta) вызывается каждый шаг физики (по умолчанию 60 раз/сек).
# delta — сколько секунд прошло с прошлого шага (~0.0167). Умножая на delta,
# мы делаем движение одинаковым при любой частоте кадров.
func _physics_process(delta: float) -> void:
	if not alive:
		return
	_update_effects(delta)

	# 1. Решаем, что хотим сделать.
	move_dir = Vector3.ZERO
	wants_push = false
	wants_ability = false
	wants_skill = false
	wants_guard = false
	wants_dodge = false
	wants_grab = false
	wants_jump = false
	if not frozen and stun_left <= 0.0:
		if is_bot:
			_bot_think(delta)
		else:
			_read_player_input()
	# Кнопка подъёма с ящиком в руках — бросок. Без ящика — запомнить на 0.2 с:
	# ящик или оружие рядом заберёт это нажатие.
	_grab_buffer -= delta
	if wants_grab:
		if held_item:
			wants_push = true
		else:
			_grab_buffer = 0.2

	# 2. Способность может запретить двигаться и бить (рывок, якорь, замах).
	if wants_ability:
		ability.try_use()
	if wants_skill and skill:
		skill.try_use()
	_update_guard(delta)
	if _blocks_movement():
		move_dir = Vector3.ZERO
	if _blocks_attack():
		wants_push = false

	# 3. Поворачиваемся по направлению движения.
	# Во время замаха направление удара уже выбрано и не меняется.
	if move_dir.length() > 0.1 and _windup_left < 0.0 and not guarding:
		facing = move_dir.normalized()
	var target_angle := atan2(-facing.x, -facing.z)
	rotation.y = lerp_angle(rotation.y, target_angle, minf(15.0 * delta, 1.0))

	# 4. Удар: нажатие -> замах -> попадание.
	_update_attack(delta)

	# 5. Движение, анимация, звуки.
	_move(delta)
	_animate(delta)
	_step_sounds(delta)

	# 6. Упали с арены?
	if global_position.y < WATER_LEVEL and not _splashed:
		_splashed = true
		if Minigame.is_void(self):
			Sfx.play("tile_fall", -4.0, 0.1)  # бездна: просто улетает вниз
		else:
			Sfx.play("splash", -2.0, 0.1)
			Fx.splash(Vector3(global_position.x, WATER_LEVEL, global_position.z))
		Fx.shake(0.2)
	if global_position.y < FALL_LIMIT:
		_eliminate("fall")


# ---------------------------------------------------------------------------
#  Движение
# ---------------------------------------------------------------------------
func _move(delta: float) -> void:
	# Разгон и торможение. На скользком полу (grip_loss) они намного медленнее:
	# ноги слушаются хуже, и героя заносит, как на льду.
	var loss := minf(grip_loss * data.grip_loss_factor, CombatRules.MAX_GRIP_LOSS)
	var accel := data.acceleration * (1.0 - loss)
	if loss > 0.0:
		# Лужа скользит сильнее, чем ровный лёд арены.
		accel *= 0.2 if grip_loss > rules.base_grip_loss else 0.3
	walk_velocity = walk_velocity.move_toward(move_dir * current_speed(), accel * delta)
	if _jump_left >= 0.0:  # в прыжке на арене, где его длина ограничена
		var fastest := rules.jump_length / (2.0 * sqrt(2.0 * JUMP_HEIGHT / CombatRules.GRAVITY))
		walk_velocity = walk_velocity.limit_length(minf(fastest, _jump_left / delta))
		_jump_left -= walk_velocity.length() * delta

	for power in powers:  # рывок задаёт скорость сам
		var forced := power.forced_velocity()
		if forced != Vector3.ZERO:
			walk_velocity = forced
	if dodge_left > 0.0:
		walk_velocity = _dodge_dir * CombatRules.DODGE_SPEED

	velocity.x = walk_velocity.x + knockback.x + lunge.x
	velocity.z = walk_velocity.z + knockback.z + lunge.z
	if not is_on_floor():
		velocity.y -= CombatRules.GRAVITY * delta
	else:
		# Конвейер под ногами везёт сам по себе.
		var belt := Conveyor.velocity_at(get_tree(), global_position)
		velocity.x += belt.x
		velocity.z += belt.z

	knockback *= exp(-CombatRules.KNOCKBACK_DECAY * delta)
	if knockback.length() < 0.25:
		knockback = Vector3.ZERO
	lunge = lunge.move_toward(Vector3.ZERO, 30.0 * delta)
	_update_jump(delta)
	move_and_slide()
	if is_on_floor():
		_jump_left = -1.0  # приземлились — ограничение прыжка снято


# Прыжок по кнопке. Нажатие чуть раньше приземления тоже засчитывается.
const JUMP_HEIGHT := 1.2      # метров: хватает на один ящик, на два друг на друге — нет
const JUMP_BUFFER := 0.15
var _jump_buffer := 0.0
var _jump_left := -1.0        # сколько метров ещё можно пролететь; меньше нуля — не ограничено


func _update_jump(delta: float) -> void:
	_jump_buffer -= delta
	if wants_jump or is_bot and _bot_wants_jump():
		_jump_buffer = JUMP_BUFFER
	if _jump_buffer <= 0.0 or not is_on_floor() or not _can_jump():
		return
	_jump_buffer = 0.0
	velocity.y = sqrt(2.0 * CombatRules.GRAVITY * JUMP_HEIGHT)
	if rules.jump_length > 0.0:
		_jump_left = rules.jump_length
	_play_jump()


func _can_jump() -> bool:
	if frozen or stun_left > 0.0 or down_left > 0.0 or dodge_left > 0.0 or guarding:
		return false
	return not lifting() and not holds_ground() and not _blocks_movement()


# Боты прыгают, когда упираются на бегу в ящик, на который можно запрыгнуть.
func _bot_wants_jump() -> bool:
	if move_dir.length() < 0.3:
		return false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as StaticBody3D
		var crate := body.get_parent() as Item if body else null
		if crate == null or absf(hit.get_normal().y) > 0.4:
			continue
		if hit.get_normal().dot(-move_dir.normalized()) < 0.5:
			continue  # ящик сбоку, а бежим мы не в него
		var rise := crate.global_position.y + crate.data.size.y * 0.5 - global_position.y
		if rise > 0.05 and rise < JUMP_HEIGHT - 0.1:
			return true
	return false


# Анимация прыжка: присед, толчок, поджатые ноги. Клип растягивается под время в воздухе
# (взлёт до верхней точки и падение обратно).
func _play_jump() -> void:
	_squash(Vector3(0.9, 1.15, 0.9))
	Fx.dust(global_position, 5)
	Sfx.play("dash", -16.0, 0.2)
	if _windup_left >= 0.0:
		return  # идёт замах удара или броска — его анимацию не перебиваем
	var air := 2.0 * velocity.y / CombatRules.GRAVITY
	var anim := "jump_carry" if held_item else "leap"
	play_action(anim, animator.get_animation(anim).length / air)


# Прыжок с ношей: ноги как в обычном прыжке, а руки и корпус держат ящик над головой.
# Такого клипа в модели нет, поэтому собираем его из двух готовых.
func _make_carry_jump() -> void:
	var library := animator.get_animation_library("")
	if library.has_animation("jump_carry"):
		return  # библиотека общая у всех копий одного героя
	var clip := animator.get_animation("leap").duplicate(true) as Animation
	var carry := animator.get_animation("carry_idle")
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if not path.get_concatenated_subnames() in UPPER_BONES:
			continue
		var from := carry.find_track(path, clip.track_get_type(i))
		if from < 0:
			continue
		var pose = carry.track_get_key_value(from, 0)
		while clip.track_get_key_count(i) > 0:
			clip.track_remove_key(i, 0)
		clip.track_insert_key(i, 0.0, pose)
	library.add_animation("jump_carry", clip)


func current_speed() -> float:
	var base := data.move_speed
	# Ресурсы завода несут все с одной скоростью: иначе на Заводе решает скорость героя, а не игра.
	if held_item and held_item.data.fixed_carry_speed > 0.0:
		base = held_item.data.fixed_carry_speed
	var result := base * (1.0 - total_slow()) * (1.0 + buff_power("speed"))
	if _windup_left >= 0.0:
		result *= 0.5            # во время замаха бежать труднее
	if held_item and not buffs.has("porter") and held_item.data.fixed_carry_speed <= 0.0:
		result *= carry_factor(held_item)
	if _lift_item:
		result = 0.0             # поднимает ящик: стоит на месте, а не едет с поднятыми руками
	if guarding:
		result *= 0.4
	if knockback.length() > 2.0:
		result *= 0.5            # пока несёт, управление слабее
	return result


func _read_player_input() -> void:
	# get_vector сразу собирает 4 кнопки (или стик) в вектор длиной до 1.
	var input := Input.get_vector(
		_action_prefix + "left", _action_prefix + "right",
		_action_prefix + "up", _action_prefix + "down")
	# Экран 2D (x, y) -> мир 3D (x, z). "Вверх" на экране = вглубь, то есть -Z.
	move_dir = Vector3(input.x, 0.0, input.y)
	wants_push = Input.is_action_just_pressed(_action_prefix + "push")
	wants_ability = Input.is_action_just_pressed(_action_prefix + "ability")
	wants_skill = Input.is_action_just_pressed(_action_prefix + "special")
	wants_guard = Input.is_action_pressed(_action_prefix + "guard")
	# Нажали блок на бегу — это перекат.
	wants_dodge = Input.is_action_just_pressed(_action_prefix + "guard") and move_dir.length() > 0.3
	wants_grab = Input.is_action_just_pressed(_action_prefix + "grab")
	wants_jump = Input.is_action_just_pressed(_action_prefix + "jump")


# ---------------------------------------------------------------------------
#  Базовый удар
# ---------------------------------------------------------------------------
func _update_attack(delta: float) -> void:
	hit_cooldown -= delta
	if _windup_left >= 0.0:
		_windup_left -= delta
		if _windup_left < 0.0:
			if _throwing:
				_release_throw()
			elif not _strike_spec.is_empty():
				_strike()
		return
	_combo_left -= delta
	_push_buffer -= delta
	if wants_push:
		_push_buffer = CombatRules.PUSH_BUFFER if rules.combat else 0.001
	if _push_buffer <= 0.0 and not wants_push or hit_cooldown > 0.0 or guarding or dodge_left > 0.0:
		return
	_push_buffer = 0.0
	end_protection()
	hidden_left = 0.0   # удар раскрывает невидимку
	if held_item:
		_start_throw()
		return
	Sfx.play("push", -8.0, 0.12)
	if rules.combat:
		_start_combo()
	elif weapon:
		_strike_spec = weapon.strike_spec()
		hit_cooldown = _strike_spec.cooldown
		_windup_left = _strike_spec.windup
		play_action(_strike_spec.anim, weapon.anim_speed())
	else:
		hit_cooldown = CombatRules.HIT_COOLDOWN
		_strike_spec = CombatRules.PUSH_STRIKE.duplicate()
		_strike_spec.damage *= rules.fist_damage_scale
		_windup_left = _strike_spec.windup
		# Удары чередуются: правой — левой (у Вольт и Миры — ногами).
		_push_alt = not _push_alt
		play_action("push_b" if _push_alt else "push")


# Бросок. Каждый герой бросает по-своему: Гром долго замахивается из-за головы,
# Мира швыряет мгновенно, Вольт крутится на месте, Фласк кидает навесом.
# Анимацию ускоряем так, чтобы ящик вылетел ровно в конце замаха.
const THROW_ANIMS := {"toss": ["throw", 0.144], "heave": ["throw_heave", 0.3], "lob": ["throw_lob", 0.36],
	"spin": ["throw_spin", 0.275], "shove": ["throw_shove", 0.18]}


func _start_throw() -> void:
	var anim: Array = THROW_ANIMS[data.throw_style]
	_throwing = true
	_windup_left = data.throw_windup
	hit_cooldown = maxf(CombatRules.HIT_COOLDOWN * 0.6, data.throw_windup + 0.25)
	play_action(anim[0], anim[1] / maxf(data.throw_windup, 0.05))
	Sfx.play("charge", -16.0, 0.2)


func _release_throw() -> void:
	_throwing = false
	if not is_instance_valid(held_item):
		return
	Sfx.play("push", -6.0, 0.12)
	_throw_item()


# Насколько медленнее идёт с этим ящиком. Сильному тяжёлое не так мешает.
func carry_factor(item: Item) -> float:
	var slow := (1.0 - item.data.carry_speed) * item.data.mass / data.carry_strength
	return 1.0 - clampf(slow, 0.0, 0.45)


# Сколько секунд поднимать этот ящик: свой темп героя, Фокс ещё на 20% быстрее,
# тяжёлый ящик дольше — слабым намного дольше, чем сильным.
func lift_duration(item: Item) -> float:
	# Ресурсы завода поднимают все одинаково: иначе гонку за капсулой выигрывает тот, кто быстрее поднимает.
	if item.data.fixed_lift_time > 0.0:
		return item.data.fixed_lift_time * data.pickup_time_factor
	var heavy := maxf(item.data.mass - 1.0, 0.0) * 0.8 / data.carry_strength
	return data.lift_time * data.pickup_time_factor * (1.0 + heavy)


# Начал поднимать: наклон и подъём ящика над головой, в темпе этого героя.
func start_lift(item: Item) -> void:
	_lift_item = item
	var clip := animator.get_animation("lift").length
	play_action("lift", clip / lift_duration(item))


func stop_lift(item: Item) -> void:
	if _lift_item == item:
		_lift_item = null
		# Подъём прервали (отошёл, ударили, ящик забрали) — не доигрывать его:
		# иначе герой бежит дальше с поднятыми руками, а ящика нет.
		if _action_name == "lift" and held_item == null:
			_stop_action()


func lifting() -> bool:
	return is_instance_valid(_lift_item)


# Дальность броска этого ящика (для ботов): та же формула полёта, что в item.gd.
func throw_range(item: Item) -> float:
	var speed := Item.THROW_SPEED * data.throw_power / sqrt(item.data.mass)
	var up := data.throw_arc
	# Летит с высоты груди (1.4 м) и падает на высоте 0.5 м; в полёте гравитация вдвое слабее.
	# Путь по высоте: up * t - GRAVITY/4 * t² = -0.9. Решаем квадратное уравнение.
	var fall := CombatRules.GRAVITY * 0.25
	var time := (up + sqrt(up * up + 4.0 * fall * 0.9)) / (2.0 * fall)
	return 0.6 + speed * time


# Серия: три удара подряд, если успевать нажимать. Третий сбивает с ног.
func _start_combo() -> void:
	if _combo_left <= 0.0:
		_combo_step = 0
	_strike_spec = CombatRules.COMBO[_combo_step]
	_combo_step = (_combo_step + 1) % CombatRules.COMBO.size()
	_combo_left = _strike_spec.windup + _strike_spec.cooldown + CombatRules.COMBO_WINDOW
	hit_cooldown = _strike_spec.windup + _strike_spec.cooldown
	_windup_left = _strike_spec.windup
	play_action(_strike_spec.anim)


func _strike() -> void:
	lunge = facing * _strike_spec.lunge  # короткий выпад вперёд
	_squash(Vector3(0.95, 0.95, 1.15))
	Fx.slash(global_position, facing, _strike_spec.range, _strike_spec.sector, data.theme_color, _strike_spec.kind == "finish")
	strike_kind = _strike_spec.kind
	var hits := attack_sector(_strike_spec.range, _strike_spec.sector, _strike_spec.damage, _strike_spec.force)
	strike_kind = ""
	if _strike_spec.has("weapon") and is_instance_valid(weapon):
		weapon.use_once()
	Telemetry.log_event("attack", self, {"hits": hits, "strike": _strike_spec.anim})
	if hits == 0 and rules.combat and _strike_spec.kind == "finish":
		_combo_step = 0


# ---------------------------------------------------------------------------
#  Блок и перекат (только там, где правила арены разрешают бой)
# ---------------------------------------------------------------------------
func _update_guard(delta: float) -> void:
	_dodge_cooldown -= delta
	dodge_left -= delta
	_juggle_left -= delta
	if _juggle_left <= 0.0:
		_juggle = 0
	if down_left > 0.0:
		down_left -= delta
		if down_left <= 0.0:
			protection_left = maxf(protection_left, CombatRules.GETUP_PROTECTION)
	if not rules.combat or frozen or stun_left > 0.0:
		guarding = false
		return
	if wants_dodge and _dodge_cooldown <= 0.0 and is_on_floor() and _windup_left < 0.0 and not held_item and not _blocks_movement():
		_dodge_cooldown = CombatRules.DODGE_COOLDOWN
		dodge_left = CombatRules.DODGE_TIME
		_dodge_dir = move_dir.normalized()
		facing = _dodge_dir
		end_protection()
		play_action("dodge")
		Sfx.play("dash", -10.0, 0.2)
		Fx.dust(global_position, 6)
	guarding = wants_guard and dodge_left <= 0.0 and _windup_left < 0.0 and not held_item and not _blocks_attack()
	if not guarding:
		guard_meter = minf(guard_meter + CombatRules.GUARD_REGEN * delta, CombatRules.GUARD_MAX)


# Заблокирован ли удар, летящий в этом направлении? Блок держит только спереди.
func _try_guard(direction: Vector3, damage: float) -> bool:
	if not guarding or direction.dot(facing) > -0.2:
		return false
	guard_meter -= damage * 1.6
	Sfx.play("metal", -6.0, 0.15)
	Fx.hit(global_position + Vector3(0, 1.2, 0) + facing * 0.5, Color(0.7, 0.9, 1.0))
	knockback = direction * 1.6
	if guard_meter > 0.0:
		take_damage(damage * CombatRules.GUARD_CHIP)
		return true
	guard_meter = 0.0
	guarding = false
	Fx.popup(global_position + Vector3(0, 2.9, 0), "Блок пробит!", Color(1, 0.5, 0.3))
	Sfx.play("shield_break", -3.0)
	_force_stun(CombatRules.GUARD_BREAK_STUN)
	return true


# Оглушение в бою: без паузы невосприимчивости, иначе серия бы не получалась.
# От бесконечных серий спасает счётчик: после шести ударов герой падает.
func _force_stun(time: float) -> void:
	stun_left = maxf(stun_left, time * data.stun_time_factor)
	_windup_left = -1.0
	_throwing = false
	for power in powers:
		power.interrupt()


func knock_down() -> void:
	if down_left > 0.0:
		return
	down_left = CombatRules.DOWN_TIME
	_juggle = 0
	_force_stun(CombatRules.DOWN_TIME)
	play_action("knockdown")


func vanish(time: float) -> void:
	hidden_left = time


# Ударить всех врагов в секторе перед собой. Возвращает, скольких задели.
# Этим же пользуется Ударная волна Болта, только с другими числами.
func attack_sector(attack_range: float, sector: float, damage: float, modifier: float) -> int:
	var hits := 0
	var human_involved := not is_bot
	# cos половины сектора: dot() с ним сравнивается напрямую, без углов.
	var limit := cos(deg_to_rad(sector * 0.5))

	for decoy: Decoy in get_tree().get_nodes_in_group("decoys"):
		if decoy.owner_player != self and _in_sector(decoy.global_position, attack_range, limit):
			decoy.pop()

	for item: Item in get_tree().get_nodes_in_group("items"):
		if item != held_item and _in_sector(item.global_position, attack_range + 0.2, limit):
			item.take_hit(self, facing, damage)

	for wall: Destructible in get_tree().get_nodes_in_group("destructibles"):
		# Бьём по ближайшей к нам точке барьера, а не по его середине.
		if _in_sector(wall.closest_point(global_position), attack_range, limit):
			wall.take_hit(self, damage, "attack")

	for other in enemies():
		if not _in_sector(other.global_position, attack_range, limit) or not can_see(other):
			continue
		var direction := other.global_position - global_position
		direction.y = 0.0
		direction = direction.normalized() if direction.length() > 0.01 else facing
		human_involved = human_involved or not other.is_bot
		if other.receive_hit(self, direction, damage, modifier):
			hits += 1

	if hits > 0:
		Sfx.play("hit", -5.0, 0.12)
		Fx.shake(0.18)
		# Стоп-кадр — только если участвует человек: иначе драки ботов
		# в стороне будут постоянно притормаживать игру.
		if human_involved:
			Fx.hit_stop()
	return hits


func _in_sector(point: Vector3, attack_range: float, limit: float) -> bool:
	var to_point := point - global_position
	if absf(to_point.y) > 1.5:
		return false
	to_point.y = 0.0
	var dist := to_point.length()
	if dist > attack_range:
		return false
	return dist < 0.3 or facing.dot(to_point / dist) >= limit


# Нет ли между нами стены? За барьером или ледяным блоком можно укрыться.
func can_see(other: Player) -> bool:
	var up := Vector3(0, 0.6, 0)
	return Item.cast_ray(self, global_position + up, other.global_position + up).is_empty()


func enemies() -> Array[Player]:
	var result: Array[Player] = []
	for node in get_tree().get_nodes_in_group("players"):
		var other := node as Player
		if other != self and other.alive:
			result.append(other)
	return result


# Нас ударили. Возвращает true, если удар прошёл.
func receive_hit(attacker: Player, direction: Vector3, damage: float, modifier: float) -> bool:
	if not alive or frozen or protection_left > 0.0:
		return false
	if dodge_left > 0.08:
		return false  # перекатился
	block_pickup(0.3)  # удар прерывает подбор
	if _try_guard(direction, damage):
		return true
	if _absorb_hit(attacker):
		return false

	last_attacker = attacker
	Fx.hit(global_position + Vector3(0, 1.3, 0) - direction * 0.4, attacker.data.theme_color)
	_flash = 1.0
	if not holds_ground():
		knockback = direction * CombatRules.impulse(attacker.data, data, modifier) * (1.0 - buff_power("steady"))
		velocity.y = 2.5 if attacker.strike_kind != "light" else 1.2  # маленький подскок — так удар лучше "чувствуется"
		lunge = Vector3.ZERO
		_squash(Vector3(0.8, 1.25, 0.8))
		_react_to(attacker.strike_kind)
		lose_item(attacker)

	Telemetry.log_event("hit", attacker, {"target": player_index, "target_id": data.id, "damage": damage, "modifier": modifier})
	was_pushed.emit(self)
	take_damage(damage)
	return true


# Как тело отвечает на удар.
func _react_to(kind: String) -> void:
	match kind:
		"light":
			_juggle += 1
			_juggle_left = 1.2
			if _juggle >= CombatRules.MAX_JUGGLE:
				knock_down()
			else:
				_force_stun(CombatRules.LIGHT_STUN)
		"finish":
			Fx.shake(0.3)
			knock_down()
		_:
			apply_stun(CombatRules.STUN_TIME)


# Слабый урон без отбрасывания и оглушения (кислота, касание током).
func receive_chip(attacker: Player, damage: float) -> void:
	if not alive or frozen or protection_left > 0.0:
		return
	last_attacker = attacker
	_flash = 0.5
	Telemetry.log_event("hit", attacker, {"target": player_index, "target_id": data.id, "damage": damage, "modifier": 0.0})
	take_damage(damage)


# Взрыв. Отличия от удара: задевает и того, кто бросил, а сила не зависит от героя.
# attacker = null — взрыв ничей.
func receive_blast(attacker: Player, direction: Vector3, damage: float, modifier: float) -> bool:
	if not alive or frozen or protection_left > 0.0:
		return false
	# Щит ловит только ВРАЖЕСКИЙ удар: от своей бомбы и от ничьей не спасёт.
	var by_enemy := attacker != null and attacker != self
	block_pickup(0.3)
	if by_enemy and _absorb_hit(attacker):
		return false
	if by_enemy:
		last_attacker = attacker
	_flash = 1.0
	if not holds_ground():
		if modifier > 0.0:
			knockback = direction * CombatRules.BASE_IMPULSE * modifier / data.mass_factor * data.knockback_resistance
			velocity.y = 3.0
			apply_stun(CombatRules.STUN_TIME)
			lose_item(attacker)
		lunge = Vector3.ZERO
		_squash(Vector3(0.8, 1.25, 0.8))
	Telemetry.log_event("blast", attacker, {"target": player_index, "target_id": data.id, "damage": damage})
	was_pushed.emit(self)
	take_damage(damage)
	return true


# Щит: сначала способность (Бит), потом бонус из ящика. Второй зря не тратится.
func _absorb_hit(attacker: Player) -> bool:
	if ability.absorb_hit(attacker):
		return true
	if not buffs.has("shield"):
		return false
	Sfx.play("shield_break", -4.0, 0.05)
	Fx.hit(global_position + Vector3(0, 1.2, 0), buffs["shield"].color)
	Fx.pulse(global_position, 1.6, buffs["shield"].color)
	buffs.erase("shield")
	return true


# Ловушка арены. От неё НЕ спасают ни щиты, ни защита после возрождения:
# обязательные события арены важнее способностей. Якорь держит на месте, но не лечит.
func take_hazard(hazard_id: String, damage: float, push := Vector3.ZERO, stun := 0.0, drops_item := false) -> bool:
	if not alive or frozen:
		return false
	Telemetry.log_event("hazard_hit", self, {"hazard": hazard_id, "damage": damage})
	_flash = 1.0
	block_pickup(0.3)
	if push != Vector3.ZERO and not holds_ground():
		knockback = push / data.mass_factor * data.knockback_resistance
		velocity.y = 3.0
		lunge = Vector3.ZERO
	if stun > 0.0:
		apply_stun(minf(stun, CombatRules.MAX_HAZARD_STUN))
	if drops_item:
		drop_item()
	_squash(Vector3(1.2, 0.7, 1.2))
	last_hazard = hazard_id
	was_pushed.emit(self)
	take_damage(damage)
	return true


func heal(amount: float) -> void:
	hp = minf(hp + amount, data.max_hp)
	hp_changed.emit(self)


# Усиление. Такое же второй раз не складывается, а обновляет время.
func add_buff(kind: String, power: float, time: float, buff_color: Color) -> void:
	buffs[kind] = {"power": power, "left": time, "color": buff_color}


func buff_power(kind: String) -> float:
	return buffs[kind].power if buffs.has(kind) else 0.0


func take_damage(damage: float) -> void:
	hp = maxf(hp - damage, 0.0)
	hp_changed.emit(self)
	if hp <= 0.0 and alive:
		Fx.knock_out(global_position, data.theme_color)
		Sfx.play("knock_out", -3.0)
		Fx.shake(0.35)
		_eliminate("hp")


# ---------------------------------------------------------------------------
#  Эффекты: оглушение, замедление, защита
# ---------------------------------------------------------------------------
func apply_stun(time: float) -> void:
	if stun_left > 0.0 or stun_immunity > 0.0:
		return
	stun_left = time * data.stun_time_factor
	_windup_left = -1.0   # замах сбивается
	_throwing = false
	for power in powers:
		power.interrupt()


func apply_slow(power: float, time: float) -> void:
	_slows.append({"power": power, "left": time * data.slow_time_factor})


# Замедления не складываются: действует самое сильное, и не больше 50%.
func total_slow() -> float:
	var strongest := 0.0
	for slow in _slows:
		strongest = maxf(strongest, slow.power)
	return minf(strongest, CombatRules.MAX_SLOW)


func end_protection() -> void:
	protection_left = 0.0


func _update_effects(delta: float) -> void:
	if stun_left > 0.0:
		stun_left -= delta
		if stun_left <= 0.0:
			stun_immunity = CombatRules.STUN_IMMUNITY
	else:
		stun_immunity -= delta
	protection_left -= delta
	_pickup_block -= delta
	hidden_left -= delta
	for slow in _slows:
		slow.left -= delta
	_slows = _slows.filter(func(slow: Dictionary) -> bool: return slow.left > 0.0)
	_update_buffs(delta)

	grip_loss = rules.base_grip_loss  # весь пол арены может быть скользким
	for puddle: Puddle in get_tree().get_nodes_in_group("puddles"):
		if puddle.affects(self):
			grip_loss = maxf(grip_loss, puddle.power)  # лужи не складываются
	for zone: SkillZone in get_tree().get_nodes_in_group("slippery"):
		if zone.affects(self):
			grip_loss = maxf(grip_loss, zone.power)
	if buffs.has("skates"):
		grip_loss = 0.0

	# Вспышка при ударе, голубизна при замедлении, мигание при защите.
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	for mat in _materials:
		mat.set_shader_parameter("flash", _flash)
		mat.set_shader_parameter("tint", Color(0.35, 0.8, 1.0, 0.4) if total_slow() > 0.0 else Color(0, 0, 0, 0))
	visual.visible = (protection_left <= 0.0 or fmod(protection_left, 0.2) > 0.08) and hidden_left <= 0.0


func _update_buffs(delta: float) -> void:
	for kind: String in buffs.keys():
		buffs[kind].left -= delta
		if buffs[kind].left <= 0.0:
			buffs.erase(kind)
	if buffs.has("shock"):
		_shock_touch(delta)
	# Пока усиление действует, за героем тянутся искры его цвета.
	_aura_timer -= delta
	if _aura_timer <= 0.0 and not buffs.is_empty():
		_aura_timer = 0.25
		for kind: String in buffs:
			Fx.sparkle(global_position + Vector3(0, 0.6, 0), buffs[kind].color)


# Заряд Вольт: касание бьёт током, каждого — не чаще раза в секунду.
func _shock_touch(delta: float) -> void:
	for key: int in _shock_hits.keys():
		_shock_hits[key] -= delta
	for enemy in enemies():
		if _shock_hits.get(enemy.player_index, 0.0) <= 0.0 and global_position.distance_to(enemy.global_position) < 1.1:
			_shock_hits[enemy.player_index] = 1.0
			enemy.receive_chip(self, buff_power("shock"))
			Sfx.play("zap", -8.0, 0.1)
			Fx.hit(enemy.global_position + Vector3(0, 1.2, 0), Color(1, 0.95, 0.4))


# ---------------------------------------------------------------------------
#  Предметы
# ---------------------------------------------------------------------------
# Подбирать можно со свободными руками, не оглушённым и не сразу после удара.
func can_pick_up() -> bool:
	return alive and not frozen and stun_left <= 0.0 and held_item == null and _pickup_block <= 0.0


# Оружие подбирается сразу, как только подошёл, если его ещё нет.
func can_pick_weapon() -> bool:
	return alive and not frozen and stun_left <= 0.0 and weapon == null and _pickup_block <= 0.0


# Нажал ли кнопку подъёма только что. take — "забрать" нажатие, чтобы одно
# нажатие не подняло сразу и ящик, и оружие.
func grab_requested(take := false) -> bool:
	var pressed := _grab_buffer > 0.0
	if pressed and take:
		_grab_buffer = 0.0
	return pressed


# Сильное оглушение: например, в героя врезался скользящий ящик.
func stun_hard(time: float) -> void:
	if not alive or protection_left > 0.0:
		return
	_force_stun(time)
	lose_item(null)


func block_pickup(time: float) -> void:
	_pickup_block = maxf(_pickup_block, time)


# Ближайший предмет, который этот игрок может взять. Подбирают именно его.
func nearest_pickup() -> Item:
	var best: Item = null
	var best_score := INF
	for item: Item in get_tree().get_nodes_in_group("items"):
		if not item.is_on_ground() or item.is_armed() or not item.data.carryable:
			continue
		if item.reserved_by != null and item.reserved_by != self:
			continue
		var height := item.global_position.y - global_position.y
		var distance := item.flat_distance(global_position)
		if distance > Item.PICKUP_RADIUS or absf(height) >= Item.PICK_REACH:
			continue  # далеко или слишком высоко в стопке
		var score := distance - height * 0.3  # из стопки берём верхний ящик
		if score < best_score:
			best_score = score
			best = item
	return best


func _throw_item() -> void:
	var item := held_item
	held_item = null
	item.throw(self, facing)


# Летящий взрывной ящик сам не ранит (урон будет от взрыва), но предмет из рук выбивает.
# От этого спасают те же вещи, что и от удара: защита, перекат, Якорь и щит.
func knock_item(attacker: Player) -> void:
	if not alive or frozen or protection_left > 0.0 or dodge_left > 0.08:
		return
	if holds_ground() or buffs.has("shield") or powers.any(func(p: Ability) -> bool: return p.is_shielding()):
		return
	block_pickup(0.3)  # и подъём, если как раз нагибались за ящиком
	_squash(Vector3(1.15, 0.85, 1.15))
	lose_item(attacker)


# Выронить ящик от удара. Динамит при этом не падает тихо, а взрывается на нас.
func lose_item(attacker: Player) -> void:
	if is_instance_valid(held_item) and held_item.data.impact_explode:
		_cancel_throw()
		held_item.burst_on(self, attacker)
		return
	drop_item()


func drop_item() -> void:
	if is_instance_valid(held_item):
		held_item.drop()
	held_item = null
	_cancel_throw()


# Ящика в руках больше нет — замах для броска тоже отменяется
# (иначе по окончании замаха сработал бы пустой удар).
func _cancel_throw() -> void:
	if _throwing:
		_throwing = false
		_windup_left = -1.0


# ---------------------------------------------------------------------------
#  Анимация. Движения рук и ног записаны в .glb героя и проигрываются узлом
#  AnimationPlayer. Код лишь выбирает, что играть, и добавляет наклоны всего тела.
# ---------------------------------------------------------------------------
func _animate(delta: float) -> void:
	_action_anim_left -= delta
	if _action_anim_left <= 0.0:
		_action_name = ""
	_cut_action_tail()
	_choose_animation()
	_update_look(delta)

	# Отбросило — заваливаемся туда, куда летим. knockback задан в координатах мира,
	# а наклон нужен относительно самого персонажа, поэтому переводим:
	# basis.inverse() * вектор = "этот же вектор глазами персонажа".
	var local_knock := basis.inverse() * knockback
	var target_rotation := Vector3(local_knock.z * 0.08, 0.0, -local_knock.x * 0.08)

	# Плавно догоняем цель, а не прыгаем к ней.
	visual.rotation = visual.rotation.lerp(target_rotation, minf(18.0 * delta, 1.0))
	_lean(delta)

	# Только что приземлились — сплющиваемся.
	if is_on_floor() and not _was_on_floor:
		_squash(Vector3(1.15, 0.8, 1.15))
		if _fall_speed > 6.0 and _action_anim_left <= 0.0 and not held_item:  # с ношей руки не опускаем
			play_action("land")
		if not frozen:  # в начале раунда все чуть-чуть падают на арену — там без звука
			Sfx.play("land", -12.0, 0.15)
			Fx.dust(global_position, 8)
	_was_on_floor = is_on_floor()
	_fall_speed = -velocity.y
	ring.visible = is_on_floor() and (hidden_left <= 0.0 or not is_bot)


# Наклон корпуса: вперёд при разгоне, назад при торможении, вбок в повороте.
# Одна и та же анимация бега от этого выглядит живой.
func _lean(delta: float) -> void:
	var local := basis.inverse() * walk_velocity
	var accel := (local - _last_local) / maxf(delta, 0.001)
	_last_local = local
	var target := Vector2(clampf(accel.z * 0.006, -0.22, 0.22), clampf(accel.x * -0.006, -0.2, 0.2))
	_lean_now = _lean_now.lerp(target, minf(9.0 * delta, 1.0))
	visual.rotation.x += _lean_now.x * 0.35
	visual.rotation.z += _lean_now.y * 0.35


# Звук шага и облачко пыли. Анимация бега длится 0.5 с и в ней два шага.
func _step_sounds(delta: float) -> void:
	if move_dir.length() < 0.1 or not is_on_floor():
		_step_timer = 0.1
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.25 / maxf(current_speed() / 6.0, 0.4)
		Sfx.play("step", -20.0, 0.2)
		Fx.dust(global_position, 2)


# Проверяем по порядку: чем выше условие, тем оно важнее.
# Такая схема называется "конечный автомат": персонаж всегда ровно в одном состоянии.
func _choose_animation() -> void:
	var special := ""
	for power in powers:
		if power.looped_animation() != "":
			special = power.looped_animation()
	if celebrating:
		_play("win")
	elif defeated:
		_play("lose")
	elif down_left > 0.0:
		# Упал на спину, а под конец встаёт.
		if down_left > CombatRules.GETUP_TIME:
			_play("knockdown")
		elif _last_anim != "getup":
			_play("getup")
	elif knockback.length() > 3.5 or global_position.y < -0.3:
		_play("fly")      # отбросило или падаем в воду
	elif special != "":
		_play(special)    # например, Якорь Грома
	elif guarding:
		_play("guard")
	elif lifting():
		_play("carry_idle")  # подъём доигран, ящик уже над головой
	elif stun_left > 0.0:
		_play("hurt")
	elif move_dir.length() > 0.1:
		# Ноги двигаются в такт настоящей скорости.
		_play("carry_run" if held_item else "run", clampf(walk_velocity.length() / 6.0, 0.4, 1.4))
	else:
		_play("carry_idle" if held_item else ("stance" if rules.combat and not frozen else "idle"))


# ---------------------------------------------------------------------------
#  Дерево анимаций (AnimationTree). Раньше каждое движение играло всем телом:
#  пока шёл удар или бросок, ноги стояли, и герой ехал по полу с поднятыми
#  руками. Теперь анимация собрана из слоёв, как в больших играх:
#
#     ноги (бег/стойка) -> [верх тела: удар, бросок] -> [всё тело: кувырок, подъём] -> экран
#
#  OneShot — узел "сыграть один раз поверх". У верхнего стоит фильтр: он
#  управляет только костями корпуса, рук и головы, а ноги продолжают бежать.
# ---------------------------------------------------------------------------
const BASE_ANIMS: Array[String] = ["idle", "stance", "run", "carry_idle", "carry_run", "fly", "hurt",
	"guard", "anchor", "dash", "win", "lose", "knockdown", "getup"]
const FULL_BODY: Array[String] = ["dodge", "knockdown", "getup", "land", "leap", "lift", "jump_carry"]
const UPPER_BONES: Array[String] = ["Spine", "Chest", "Head", "UpperArmL", "ForeArmL", "UpperArmR", "ForeArmR"]
const KICKERS: Array[String] = ["volt", "mira"]     # бьют ногами: их удары — всем телом
const KICKS: Array[String] = ["push", "push_b", "combo1", "combo3"]


func _build_animation_tree() -> void:
	_make_carry_jump()
	var blend := AnimationNodeBlendTree.new()
	# Ноги: переключатель между зацикленными анимациями с плавным переходом.
	var base := AnimationNodeTransition.new()
	base.xfade_time = 0.15
	base.input_count = BASE_ANIMS.size()
	for i in BASE_ANIMS.size():
		base.set_input_name(i, BASE_ANIMS[i])
		var clip := AnimationNodeAnimation.new()
		clip.animation = BASE_ANIMS[i]
		blend.add_node("clip_" + BASE_ANIMS[i], clip)
	blend.add_node("base", base)
	for i in BASE_ANIMS.size():
		blend.connect_node("base", i, "clip_" + BASE_ANIMS[i])
	blend.add_node("base_speed", AnimationNodeTimeScale.new())
	blend.connect_node("base_speed", 0, "base")

	# Верх тела поверх ног.
	_upper_clip = AnimationNodeAnimation.new()
	var upper := _one_shot(0.06, 0.2)
	upper.filter_enabled = true
	for path in _upper_paths():
		upper.set_filter_path(path, true)
	_add_layer(blend, "upper", _upper_clip, upper, "base_speed")
	# Всё тело поверх всего.
	_full_clip = AnimationNodeAnimation.new()
	_add_layer(blend, "full", _full_clip, _one_shot(0.05, 0.15), "upper")
	blend.connect_node("output", 0, "full")

	_tree = AnimationTree.new()
	_tree.tree_root = blend
	animator.get_parent().add_child(_tree)   # рядом с AnimationPlayer: пути к костям те же
	_tree.anim_player = _tree.get_path_to(animator)
	animator.stop()


func _one_shot(fade_in: float, fade_out: float) -> AnimationNodeOneShot:
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = fade_in
	shot.fadeout_time = fade_out
	return shot


func _add_layer(blend: AnimationNodeBlendTree, layer: String, clip: AnimationNodeAnimation, shot: AnimationNodeOneShot, under: String) -> void:
	blend.add_node(layer + "_clip", clip)
	blend.add_node(layer + "_speed", AnimationNodeTimeScale.new())
	blend.connect_node(layer + "_speed", 0, layer + "_clip")
	blend.add_node(layer, shot)
	blend.connect_node(layer, 0, under)
	blend.connect_node(layer, 1, layer + "_speed")


# Пути дорожек костей верха тела — берём прямо из анимации бега.
func _upper_paths() -> Array[NodePath]:
	var result: Array[NodePath] = []
	var clip := animator.get_animation("run")
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if path.get_concatenated_subnames() in UPPER_BONES:
			result.append(path)
	return result


# Ноги: зацикленная анимация. Повторный вызов с той же анимацией ничего не сбрасывает.
func _play(anim: String, anim_speed := 1.0) -> void:
	if _action_anim_left <= 0.0:
		_last_anim = anim
	if anim != _base_anim:
		_base_anim = anim
		_tree.set("parameters/base/transition_request", anim)
	_tree.set("parameters/base_speed/scale", anim_speed)


# Разовая анимация: удар, бросок, умение. На бегу — только верх тела,
# стоя на месте (и для кувырков, подъёма, ударов ногой) — всем телом.
func play_action(anim: String, anim_speed := 1.0) -> void:
	_last_anim = anim
	_action_name = anim
	_action_total = animator.get_animation(anim).length / anim_speed
	_action_anim_left = _action_total
	var standing := move_dir.length() < 0.1 and walk_velocity.length() < 1.5
	_action_full = anim in FULL_BODY or standing or (data.id in KICKERS and anim in KICKS)
	var layer := "full" if _action_full else "upper"
	var other := "upper" if _action_full else "full"
	(_full_clip if _action_full else _upper_clip).animation = anim
	_tree.set("parameters/%s_speed/scale" % layer, anim_speed)
	_tree.set("parameters/%s/request" % other, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


# Плавно прекратить разовое действие.
func _stop_action() -> void:
	_action_anim_left = 0.0
	_action_name = ""
	for layer in ["upper", "full"]:
		_tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


# Удар или бросок уже случился, а герой бежит дальше — не ждать, пока руки
# медленно вернутся по анимации: плавно отпускаем их к бегу.
func _cut_action_tail() -> void:
	if _action_anim_left <= 0.0 or _action_name in FULL_BODY or move_dir.length() < 0.1:
		return
	var done := 1.0 - _action_anim_left / maxf(_action_total, 0.01)
	if done > (0.55 if _action_full else 0.7):
		_stop_action()


# Победный танец: вызывает minigame.gd, когда игрок выиграл раунд.
func celebrate() -> void:
	celebrating = true
	frozen = true              # больше не управляется, чтобы не упал на радостях
	_stop_action()
	facing = Vector3.BACK      # BACK = +Z, то есть лицом к камере
	knockback = Vector3.ZERO
	Fx.confetti(global_position + Vector3(0, 1.5, 0))


# Squash & stretch: резко меняем пропорции и пружинисто возвращаем обратно.
func _squash(shape: Vector3) -> void:
	if _squash_tween:
		_squash_tween.kill()  # прошлая анимация ещё идёт — отменяем, чтобы не спорили
	_squash_tween = create_tween()
	_squash_tween.tween_property(visual, "scale", shape, 0.06)
	_squash_tween.tween_property(visual, "scale", Vector3.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _eliminate(reason: String) -> void:
	alive = false
	visible = false
	# Тело больше не должно мешать: иначе на арене останется невидимая стена.
	collision.set_deferred("disabled", true)
	drop_item()
	if is_instance_valid(weapon):
		weapon.drop()
	weapon = null
	for power in powers:
		power.interrupt(true)
	Telemetry.log_event("player_eliminated", self, {"reason": reason, "hazard": last_hazard,
		"by": last_attacker.data.id if is_instance_valid(last_attacker) else ""})
	fell.emit(self)  # сообщаем всем подписчикам: "я выбыл"


# Вернуться в игру после поражения (в тех мини-играх, где это можно).
func respawn(pos: Vector3, protection := 0.0) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	walk_velocity = Vector3.ZERO
	knockback = Vector3.ZERO
	lunge = Vector3.ZERO
	hp = data.max_hp
	stun_left = 0.0
	_slows.clear()
	buffs.clear()
	_windup_left = -1.0
	down_left = 0.0
	hidden_left = 0.0
	protection_left = protection
	last_attacker = null
	last_hazard = ""
	_pickup_block = 0.0
	_splashed = false
	_was_on_floor = false
	collision.set_deferred("disabled", false)
	visible = true
	alive = true
	hp_changed.emit(self)


# Есть ли пол под этой точкой? Пускаем луч вниз.
func has_floor_at(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3(0, 0.8, 0), point + Vector3(0, -0.8, 0))
	query.collision_mask = Item.WORLD_MASK  # ящик — не пол арены
	for p in get_tree().get_nodes_in_group("players"):
		query.exclude += [p.get_rid()]  # игроки — не пол
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------------------
#  Мозг бота. Очень простой: подойти к ближайшему врагу и ударить
#  (или бежать к цели, которую дала мини-игра),
#  а если стоишь у края — сначала отойти к центру.
#  Поверх этого — осторожность: уйти из опасной зоны и не забегать в неё.
# ---------------------------------------------------------------------------
func _bot_think(delta: float) -> void:
	# Боты "думают" не каждый кадр, а раз в bot_think_time — так они
	# выглядят живее и не реагируют мгновенно (иначе их не победить).
	_bot_think_timer -= delta
	_bot_way_timer -= delta
	if _bot_think_timer <= 0.0:
		_bot_think_timer = randf_range(bot_think_time.x, bot_think_time.y)
		_bot_dodges = randf() < 0.65
		_bot_target = _find_nearest_enemy()
		_bot_wobble = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.5
		if bot_goal.is_valid():
			bot_goal_point = bot_goal.call(self)

	_bot_ability_timer -= delta
	if _bot_ability_timer <= 0.0:
		_bot_ability_timer = randf_range(0.15, 0.35)  # проверяет не каждый кадр
		wants_ability = ability.is_ready() and is_on_floor() and ability.bot_wants()
		wants_skill = skill != null and not wants_ability and skill.is_ready() and is_on_floor() and skill.bot_wants()

	_bot_update_mood(delta)
	_bot_decide_move()
	_bot_decide_attack()
	_bot_grab()
	if rules.combat:
		_bot_fight(delta)
	_bot_unstick(delta)
	_bot_avoid(delta)


# Стоит у ящика или оружия — нажать кнопку подъёма (не мгновенно: есть "реакция").
# Нажимает только у того предмета, за которым шёл (или мимо которого идёт
# к своей цели вплотную), — а не у каждого ящика на пути.
func _bot_grab() -> void:
	if held_item or lifting() or randf() > 0.25:
		return
	var item := nearest_pickup()
	if item and not item.is_armed() and (item == _bot_item_target or bot_goal.is_valid() and item.flat_distance(global_position) < 0.9):
		wants_grab = true
		return
	if weapon == null and is_instance_valid(_bot_item_target) and _bot_item_target is Weapon:
		var found: Weapon = _bot_item_target
		if found.state == Weapon.State.WORLD and found.global_position.distance_to(global_position) < Weapon.PICK_RADIUS + 0.2:
			wants_grab = true


# Настроение: пару секунд дерётся, пару секунд занят своими делами.
func _bot_update_mood(delta: float) -> void:
	if bot_aggression >= 1.0 or not bot_roam.is_valid():
		return
	_bot_mood_timer -= delta
	if _bot_mood_timer <= 0.0:
		_bot_mood_timer = randf_range(1.5, 3.5)
		_bot_engaged = randf() < bot_aggression
		_bot_roam_point = bot_roam.call(self)


# Сколько метров от точки до края арены.
func edge_distance(point: Vector3) -> float:
	if arena_half != Vector2.ZERO:
		return minf(arena_half.x - absf(point.x), arena_half.y - absf(point.z))
	return arena_radius - Vector2(point.x, point.z).length()


# Направление к точке. Если арена умеет искать путь — в обход препятствий.
func _direction_to(point: Vector3) -> Vector3:
	var target := point
	if bot_path.is_valid():
		if _bot_way_timer <= 0.0:
			_bot_way_timer = 0.2
			_bot_way = bot_path.call(global_position, point)
		target = _bot_way
	var to_target := target - global_position
	to_target.y = 0.0
	return to_target.normalized()


func _bot_decide_move() -> void:
	var flat_pos := Vector3(global_position.x, 0.0, global_position.z)

	# Слишком близко к краю — бежим к центру. На маленькой арене запас меньше,
	# иначе боты только и делают, что жмутся в середине.
	var margin := 0.8 if arena_half != Vector2.ZERO else minf(1.5, arena_radius * 0.22)
	if edge_distance(flat_pos) < margin and not bot_goal.is_valid() or edge_distance(flat_pos) < 0.3:
		move_dir = -flat_pos.normalized()
		return

	# Рядом горит фитиль — бежать.
	for item: Item in get_tree().get_nodes_in_group("items"):
		var from_item := global_position - item.global_position
		from_item.y = 0.0
		if item.is_armed() and from_item.length() < item.data.radius + 0.6:
			# С поправкой к центру: отступать в воду не лучше, чем взорваться.
			move_dir = (from_item.normalized() - flat_pos * (1.0 / maxf(arena_radius, 1.0))).normalized()
			return

	# Враг замахнулся способностью — отойти.
	if _bot_dodges:
		for enemy in enemies():
			if enemy.powers.any(func(p: Ability) -> bool: return p.threatens(global_position)):
				var away := global_position - enemy.global_position
				away.y = 0.0
				# Чуть в сторону: из конуса быстрее выйти вбок.
				var side := enemy.facing.cross(Vector3.UP)
				move_dir = (away.normalized() + side * signf(side.dot(away)) * 1.2).normalized()
				return

	if bot_goal.is_valid():
		var to_goal := bot_goal_point - global_position
		to_goal.y = 0.0
		if to_goal.length() > 0.3:
			move_dir = (_direction_to(bot_goal_point) + _bot_wobble * bot_wobble_scale).normalized()
		return

	# Рядом бонус — взять. Рядом ящик — подобрать (а бонусный разбить).
	var bonus := _nearest_bonus(4.0 if _bot_engaged else 9.0)
	if bonus:
		move_dir = _direction_to(bonus.global_position)
		return
	_bot_item_target = null
	if weapon == null and not held_item:
		var found := _nearest_weapon(4.0 if _bot_engaged else 8.0)
		if found:
			_bot_item_target = found
			move_dir = _direction_to(found.global_position)
			return
	var item := _nearest_item(bot_item_reach.x if _bot_engaged else bot_item_reach.y) if not held_item else null
	if item:
		_bot_item_target = item
		var to_item := item.global_position - global_position
		to_item.y = 0.0
		if item.data.effect == ItemData.Effect.BONUS and to_item.length() < 1.1:
			facing = to_item.normalized()
			wants_push = hit_cooldown <= 0.0
		elif to_item.length() > 0.4:
			move_dir = _direction_to(item.global_position)
		return

	if not _bot_engaged:
		var to_roam := _bot_roam_point - global_position
		to_roam.y = 0.0
		if to_roam.length() > 0.6:
			move_dir = (_direction_to(_bot_roam_point) + _bot_wobble * 0.5).normalized()
		else:
			_bot_mood_timer = minf(_bot_mood_timer, 0.2)
		return

	if not is_instance_valid(_bot_target):
		move_dir = _bot_wobble
		return
	var to_target := _bot_target.global_position - global_position
	to_target.y = 0.0
	if held_item and held_item.is_area() and to_target.length() < held_item.data.radius + 0.6:
		# В руках заряд — отойти на безопасное расстояние (с поправкой к центру).
		move_dir = (-to_target.normalized() - flat_pos * (1.5 / arena_radius)).normalized()
	elif to_target.length() > 0.95:
		move_dir = (_direction_to(_bot_target.global_position) + _bot_wobble).normalized()
	else:
		facing = to_target.normalized()  # уже вплотную — просто смотрим на врага


func _bot_decide_attack() -> void:
	if not is_instance_valid(_bot_target) or hit_cooldown > 0.0 or _windup_left >= 0.0:
		return
	if not held_item and _bot_kick_crate():
		return
	if held_item and held_item.data.points > 0:
		return  # капсулу не бросаем — её надо донести
	var to_enemy := _bot_target.global_position - global_position
	to_enemy.y = 0.0
	var dist := to_enemy.length()
	if dist < 0.05:
		return
	var direction := to_enemy / dist
	if held_item:
		# Бросок: довернуться к цели и кинуть.
		# Взрывной ящик вплотную бросаем неохотно: заденет самих.
		var too_close := held_item.is_area() and dist < held_item.data.radius + 0.4
		# В мини-играх с другой целью ящик только мешает — избавиться от него.
		var reach := throw_range(held_item) * 1.1
		# Навесом (Фласк) ящик пролетает над головой близкого врага — бросать издалека.
		too_close = too_close or data.throw_arc > 3.0 and dist < 3.2 and not bot_goal.is_valid()
		if (dist < reach or bot_goal.is_valid()) and randf() < (0.015 if too_close else 0.03):
			facing = direction
			wants_push = true
	elif dist < (weapon.spec.range if weapon else CombatRules.HIT_RANGE) - 0.1 and randf() < bot_attack_chance * (1.0 if _bot_engaged else 0.3):
		# Враг в зоне удара: повернуться к нему и бить.
		# Случайность — это "время реакции", чтобы бота можно было опередить.
		facing = direction
		move_dir = Vector3.ZERO
		wants_push = true


# Ящик лежит между ботом и врагом почти на одной линии — пнуть его во врага.
func _bot_kick_crate() -> bool:
	if bot_goal.is_valid() or randf() > 0.06:
		return false
	for item: Item in get_tree().get_nodes_in_group("items"):
		if not item.is_free() or not item.data.carryable or item.data.points > 0 or item.is_area():
			continue
		var to_item := item.global_position - global_position
		to_item.y = 0.0
		var line := _bot_target.global_position - item.global_position
		line.y = 0.0
		if to_item.length() < 1.3 and line.length() < 7.0 and to_item.normalized().dot(line.normalized()) > 0.85:
			facing = to_item.normalized()
			move_dir = Vector3.ZERO
			wants_push = true
			return true
	return false


# Бой: продолжать серию, иногда закрываться блоком или уходить перекатом.
func _bot_fight(delta: float) -> void:
	_bot_guard_left -= delta
	if _bot_guard_left > 0.0:
		wants_guard = true
		wants_push = false
		if is_instance_valid(_bot_target):
			move_dir = Vector3.ZERO
			facing = _flat_direction(_bot_target.global_position)
		return
	if not is_instance_valid(_bot_target):
		return
	var distance := bot_target_distance()
	# Попал — дожимает серию (но не всегда).
	if _combo_left > 0.0 and _combo_step > 0 and hit_cooldown <= 0.0 and distance < 1.9 and randf() < 0.16:
		facing = _flat_direction(_bot_target.global_position)
		wants_push = true
	for enemy in enemies():
		if enemy._windup_left < 0.0 or global_position.distance_to(enemy.global_position) > 2.0:
			continue
		if enemy.facing.dot(_flat_direction(enemy.global_position) * -1.0) < 0.5:
			continue
		if randf() < 0.02 and guard_meter > 12.0:
			_bot_guard_left = randf_range(0.35, 0.8)
		elif randf() < 0.012 and _dodge_cooldown <= 0.0:
			var away := _flat_direction(enemy.global_position) * -1.0
			move_dir = away.rotated(Vector3.UP, randf_range(-1.2, 1.2))
			wants_dodge = true
			_update_guard(0.0)


func _flat_direction(point: Vector3) -> Vector3:
	var offset := point - global_position
	offset.y = 0.0
	return offset.normalized() if offset.length() > 0.01 else facing


# Бежит, но стоит на месте — упёрся. Шагнуть вбок, а барьер сломать.
func _bot_unstick(delta: float) -> void:
	if _bot_sidestep > 0.0:
		_bot_sidestep -= delta
		move_dir = _bot_side
		return
	if move_dir.length() < 0.1 or get_real_velocity().length() > 0.8 or _windup_left >= 0.0:
		_bot_stuck = 0.0
		return
	_bot_stuck += delta
	if _bot_stuck < 0.5:
		return
	_bot_stuck = 0.0
	var limit := cos(deg_to_rad(45.0))
	for wall: Destructible in get_tree().get_nodes_in_group("destructibles"):
		if _in_sector(wall.closest_point(global_position), CombatRules.HIT_RANGE, limit):
			wants_push = held_item == null or held_item.data.points == 0
			return
	_bot_side = move_dir.rotated(Vector3.UP, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
	_bot_sidestep = 0.45


# Осторожность. Бот замечает опасность не сразу — у него есть время реакции.
func _bot_avoid(delta: float) -> void:
	if not bot_danger.is_valid() or not is_on_floor():
		return
	if bot_danger.call(global_position):
		if not _bot_alarmed:
			_bot_alarmed = true
			# Обычно реагирует быстро, но иногда зевает.
			_bot_reaction = randf_range(0.15, 0.5) if randf() < 0.88 else randf_range(0.8, 1.4)
			_bot_escape_timer = 0.0
		_bot_reaction -= delta
		if _bot_reaction <= 0.0:
			_bot_escape_timer -= delta
			if _bot_escape_timer <= 0.0:
				_bot_escape_timer = 0.15
				_bot_escape = _find_safe_point()
			move_dir = _bot_escape - global_position
			move_dir.y = 0.0
			move_dir = move_dir.normalized()
		return
	_bot_alarmed = false
	if move_dir.length() < 0.1 or _step_is_safe(move_dir):
		return
	for angle: float in [0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var turned := move_dir.rotated(Vector3.UP, angle)
		if _step_is_safe(turned):
			move_dir = turned
			return
	move_dir = Vector3.ZERO


func _step_is_safe(direction: Vector3) -> bool:
	# На льду смотрим дальше: сразу там не остановиться.
	var point := global_position + direction * 1.1 + walk_velocity * (0.35 if grip_loss > 0.0 else 0.0)
	return not bot_danger.call(point) and has_floor_at(point)


func _find_safe_point() -> Vector3:
	var start := randf() * TAU
	for radius: float in [1.4, 2.6, 3.8, 5.0]:
		for i in 12:
			var point := global_position + Vector3.FORWARD.rotated(Vector3.UP, start + TAU * i / 12.0) * radius
			if not bot_danger.call(point) and has_floor_at(point) and has_floor_at((point + global_position) * 0.5):
				return point
	return Vector3.ZERO


func bot_target_distance() -> float:
	if not is_instance_valid(_bot_target):
		return INF
	return global_position.distance_to(_bot_target.global_position)


func _nearest_item(max_distance: float) -> Item:
	var best: Item = null
	for item: Item in get_tree().get_nodes_in_group("items"):
		var d := global_position.distance_to(item.global_position)
		# За ящиком у самого края бот не идёт: там легко упасть.
		var close_to_edge := edge_distance(item.global_position) < (1.2 if arena_half != Vector2.ZERO else arena_radius * 0.25)
		if close_to_edge or not item.data.carryable:
			continue
		var mine := item.is_free() or (item.reserved_by == self and not item.is_armed())
		if mine and d < max_distance:
			max_distance = d
			best = item
	return best


func _nearest_weapon(max_distance: float) -> Weapon:
	var best: Weapon = null
	for found: Weapon in get_tree().get_nodes_in_group("weapons"):
		var d := global_position.distance_to(found.global_position)
		if found.state == Weapon.State.WORLD and d < max_distance and edge_distance(found.global_position) > 0.8 \
				and (not bot_danger.is_valid() or not bot_danger.call(found.global_position)):
			max_distance = d
			best = found
	return best


func _nearest_bonus(max_distance: float) -> Bonus:
	var best: Bonus = null
	for bonus: Bonus in get_tree().get_nodes_in_group("bonuses"):
		var d := global_position.distance_to(bonus.global_position)
		if d < max_distance and edge_distance(bonus.global_position) > 0.8 and (bonus.data.id != "medkit" or hp < data.max_hp):
			max_distance = d
			best = bonus
	return best


# Боты тоже попадаются на двойника Миры: для них он такой же враг.
func _find_nearest_enemy() -> Node3D:
	var candidates: Array[Node3D] = []
	candidates.assign(enemies().filter(func(p: Player) -> bool: return p.hidden_left <= 0.0))
	for decoy: Decoy in get_tree().get_nodes_in_group("decoys"):
		if decoy.owner_player != self:
			candidates.append(decoy)
	# Перемешать: при равных расстояниях (на старте) иначе всегда доставалось бы первому.
	candidates.shuffle()
	var best: Node3D = null
	var best_dist := INF
	for other in candidates:
		var d := global_position.distance_to(other.global_position)
		if d < best_dist:
			best_dist = d
			best = other
	return best

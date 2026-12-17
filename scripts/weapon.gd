# Оружие на полу арены: монтировка, труба, дубинка.
# Подобрать — встать рядом и нажать кнопку подъёма. Бьёт сильнее кулака, но слабее
# брошенного ящика и через несколько ударов ломается.
# Пока герой несёт ящик, оружие висит у него за спиной.
#
# FALLING (падает с неба или в дыру) -> WORLD (лежит) -> HELD (в руке) -> сломалось
extends Node3D
class_name Weapon

# Числа оружия. windup — замах, cooldown — пауза между ударами, uses — сколько ударов выдержит.
const KINDS := {
	"crowbar": {"name": "Монтировка", "text": "Быстрая: урон 13, 8 ударов.", "color": Color(0.85, 0.22, 0.18),
		"damage": 13.0, "range": 1.6, "sector": 100.0, "windup": 0.16, "cooldown": 0.6, "force": 1.0, "lunge": 4.0, "uses": 8, "anim": "swing"},
	"pipe": {"name": "Труба", "text": "Длинная: урон 14, бьёт на 2 м, 6 ударов.", "color": Color(0.62, 0.68, 0.74),
		"damage": 14.0, "range": 2.0, "sector": 90.0, "windup": 0.24, "cooldown": 0.85, "force": 1.3, "lunge": 3.0, "uses": 6, "anim": "swing"},
	"club": {"name": "Дубинка", "text": "Тяжёлая: урон 16, сильно отбрасывает, 5 ударов.", "color": Color(0.55, 0.36, 0.2),
		"damage": 16.0, "range": 1.6, "sector": 120.0, "windup": 0.32, "cooldown": 1.0, "force": 1.8, "lunge": 5.0, "uses": 5, "anim": "smash"},
}
const KIND_IDS: Array[String] = ["crowbar", "pipe", "club"]
# В какой момент анимации оружие попадает (секунды от начала клипа).
const HIT_TIME := {"swing": 0.2, "smash": 0.31}
const PICK_RADIUS := 0.95

enum State { FALLING, WORLD, HELD, BROKEN }

var kind := "crowbar"
var spec: Dictionary = {}
var uses_left := 0
var holder: Player = null
var state := State.FALLING
var _model: Node3D            # сама железка
var _glow: MeshInstance3D     # кольцо на полу, чтобы оружие было видно
var _mount: BoneAttachment3D  # "держатель" на кости героя
var _on_back := false
var _fall_speed := 0.0
var _floor_check := 0.0


func setup(weapon_kind: String) -> void:
	kind = weapon_kind
	spec = KINDS[kind]
	uses_left = spec.uses


func _ready() -> void:
	add_to_group("weapons")
	_model = make_model(kind)
	add_child(_model)
	_glow = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.5
	_glow.mesh = torus
	_glow.material_override = Fx.glow_material(spec.color.lightened(0.3), 1.6)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_lie_down()


# ---------------------------------------------------------------------------
#  Модель из простых фигур. Длинная ось — +Y, рукоять в нуле.
# ---------------------------------------------------------------------------
static func make_model(weapon_kind: String) -> Node3D:
	var root := Node3D.new()
	var color: Color = KINDS[weapon_kind].color
	match weapon_kind:
		"crowbar":
			_part(root, _rod(0.032, 0.032, 0.82), Vector3(0, 0.3, 0), Vector3.ZERO, color)
			# Загнутый крюк сверху и лапка снизу.
			_part(root, _rod(0.03, 0.03, 0.22), Vector3(0.07, 0.75, 0), Vector3(0, 0, -1.0), color)
			_part(root, _rod(0.024, 0.012, 0.12), Vector3(0.15, 0.78, 0), Vector3(0, 0, -2.3), color.darkened(0.2))
			_part(root, _rod(0.03, 0.012, 0.14), Vector3(-0.03, -0.14, 0), Vector3(0, 0, 0.45), color.darkened(0.2))
			_part(root, _rod(0.04, 0.04, 0.22), Vector3(0, 0.02, 0), Vector3.ZERO, Color(0.15, 0.15, 0.17))
		"pipe":
			_part(root, _rod(0.055, 0.055, 0.98), Vector3(0, 0.34, 0), Vector3.ZERO, color)
			for y: float in [-0.13, 0.81]:
				_part(root, _rod(0.085, 0.085, 0.07), Vector3(0, y, 0), Vector3.ZERO, color.darkened(0.35))
			_part(root, _rod(0.06, 0.06, 0.06), Vector3(0, 0.5, 0), Vector3.ZERO, Color(0.75, 0.42, 0.2))
		"club":
			_part(root, _rod(0.045, 0.1, 0.78), Vector3(0, 0.3, 0), Vector3.ZERO, color)
			for y: float in [0.5, 0.62]:
				_part(root, _rod(0.095, 0.095, 0.05), Vector3(0, y, 0), Vector3.ZERO, Color(0.5, 0.52, 0.58))
			_part(root, _rod(0.05, 0.05, 0.24), Vector3(0, 0.0, 0), Vector3.ZERO, Color(0.2, 0.14, 0.1))
			var cap := SphereMesh.new()
			cap.radius = 0.1
			cap.height = 0.12
			_part(root, cap, Vector3(0, 0.69, 0), Vector3.ZERO, color.darkened(0.15))
	return root


static func _rod(bottom: float, top: float, length: float) -> CylinderMesh:
	var rod := CylinderMesh.new()
	rod.bottom_radius = bottom
	rod.top_radius = top
	rod.height = length
	rod.radial_segments = 10
	rod.rings = 1
	return rod


static func _part(root: Node3D, shape: Mesh, pos: Vector3, rot: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = ArenaKit.toon(color, 0.012)
	node.position = pos
	node.rotation = rot
	root.add_child(node)


# Лежит на полу: длинной осью вдоль пола.
func _lie_down() -> void:
	_model.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)).rotated(Vector3.UP, randf() * TAU), Vector3(0, 0.08, -0.3))
	_glow.visible = true


# ---------------------------------------------------------------------------
#  Лежит и падает
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	match state:
		State.FALLING: _fall(delta)
		State.WORLD: _world(delta)


func _fall(delta: float) -> void:
	_fall_speed += CombatRules.GRAVITY * delta
	var floor_y := Item.floor_height(self, global_position)
	global_position.y -= _fall_speed * delta
	if global_position.y <= floor_y and floor_y > -50.0:
		global_position.y = floor_y
		_fall_speed = 0.0
		state = State.WORLD
		Sfx.play("metal", -12.0, 0.15)
	elif global_position.y < Player.FALL_LIMIT:
		_remove()


func _world(delta: float) -> void:
	_glow.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08)
	# Пол исчез (взрыв) — падаем в дыру.
	_floor_check -= delta
	if _floor_check <= 0.0:
		_floor_check = 0.15
		if Item.floor_height(self, global_position) < global_position.y - 0.3:
			state = State.FALLING
			return
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		if player.can_pick_weapon() and Vector2(offset.x, offset.z).length() < PICK_RADIUS and absf(offset.y) < 1.0 \
				and player.grab_requested(true):
			give_to(player)
			return


# ---------------------------------------------------------------------------
#  В руке
# ---------------------------------------------------------------------------
func give_to(player: Player) -> void:
	holder = player
	state = State.HELD
	player.weapon = self
	_glow.visible = false
	Sfx.play("pickup", -6.0, 0.1)
	Fx.popup(player.global_position + Vector3(0, 2.9, 0), spec.name, spec.color.lightened(0.3))
	Telemetry.log_event("weapon_picked", player, {"weapon": kind})
	_on_back = false
	_mount_to("ForeArmR")


# Удар для player.gd: те же поля, что у обычного удара в combat_rules.gd.
func strike_spec() -> Dictionary:
	return {"anim": spec.anim, "kind": "", "windup": spec.windup, "cooldown": spec.cooldown,
		"range": spec.range, "sector": spec.sector, "damage": spec.damage, "force": spec.force,
		"lunge": spec.lunge, "weapon": true}


func anim_speed() -> float:
	return HIT_TIME[spec.anim] / spec.windup


# Каждый замах изнашивает оружие.
func use_once() -> void:
	uses_left -= 1
	if uses_left > 0:
		return
	state = State.BROKEN
	Sfx.play("crate_break", -6.0, 0.1)
	Fx.debris(global_position, spec.color)
	if is_instance_valid(holder):
		Fx.popup(holder.global_position + Vector3(0, 2.9, 0), "Сломалась!", Color(1, 0.7, 0.5))
	_remove()


func _process(_delta: float) -> void:
	if state != State.HELD or not is_instance_valid(holder):
		return
	# Пока руки заняты ящиком, оружие за спиной.
	var busy := holder.held_item != null or holder.lifting()
	if busy != _on_back:
		_on_back = busy
		_mount_to("Chest" if busy else "ForeArmR")


# Прикрепить к кости. BoneAttachment3D — узел, который каждый кадр
# повторяет движение выбранной кости скелета: так оружие идёт за рукой.
func _mount_to(bone_name: String) -> void:
	var skeleton := holder.skeleton()
	var bone := skeleton.find_bone(bone_name)
	# Держатель живёт на скелете хозяина. Сменился хозяин (Лис отобрал) — нужен новый.
	var old_mount := _mount
	if _mount == null or not is_instance_valid(_mount) or _mount.get_parent() != skeleton:
		_mount = BoneAttachment3D.new()
		skeleton.add_child(_mount)
	_mount.bone_name = bone_name
	if get_parent() != _mount:
		get_parent().remove_child(self)
		_mount.add_child(self)
	if old_mount != _mount and is_instance_valid(old_mount):
		old_mount.queue_free()
	var rest := skeleton.get_bone_global_rest(bone)
	var target := _hand_transform(skeleton) if bone_name == "ForeArmR" else _back_transform(skeleton)
	# Кость масштабирована вместе с моделью героя, а оружие должно остаться своего размера.
	var shrink := 1.0 / skeleton.global_transform.basis.get_scale().x
	transform = (rest.affine_inverse() * target).scaled_local(Vector3.ONE * shrink)
	_model.transform = Transform3D.IDENTITY


# Кисть: продолжение предплечья. Оружие смотрит вперёд и чуть вверх.
func _hand_transform(skeleton: Skeleton3D) -> Transform3D:
	var fore := skeleton.get_bone_global_rest(skeleton.find_bone("ForeArmR")).origin
	var upper := skeleton.get_bone_global_rest(skeleton.find_bone("UpperArmR")).origin
	var hand := fore + (fore - upper) * 0.95
	var along := Vector3(0, 0.3, 1).normalized()
	return Transform3D(_basis_along(along), hand)


# Спина: наискосок, как меч в ножнах.
func _back_transform(skeleton: Skeleton3D) -> Transform3D:
	var chest := skeleton.get_bone_global_rest(skeleton.find_bone("Chest")).origin
	var along := Vector3(0.55, 0.85, 0).normalized()
	return Transform3D(_basis_along(along), chest + Vector3(-0.18, -0.25, -0.3))


static func _basis_along(along: Vector3) -> Basis:
	var side := Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.FORWARD
	var z := side.cross(along).normalized()
	var x := along.cross(z).normalized()
	return Basis(x, along, z)


# Хозяин выбыл: оружие падает на пол рядом.
func drop() -> void:
	if state != State.HELD:
		return
	var spot := holder.global_position if is_instance_valid(holder) else global_position
	holder = null
	var arena := get_tree().current_scene
	get_parent().remove_child(self)
	arena.add_child(self)
	if is_instance_valid(_mount):
		_mount.queue_free()
	global_transform = Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.5, 0))
	state = State.FALLING
	_fall_speed = 0.0
	_lie_down()


func _remove() -> void:
	state = State.BROKEN
	if is_instance_valid(holder) and holder.weapon == self:
		holder.weapon = null
	remove_from_group("weapons")
	if is_instance_valid(_mount):
		_mount.queue_free()
	queue_free()

# Бонус, выпавший из синего ящика. Подбирается касанием и действует сразу.
extends Node3D
class_name Bonus

const TOUCH_RADIUS := 0.9
const LIFETIME := 10.0

var data: BonusData
var _left := LIFETIME
var _fall_speed := 3.0
var _wait := 0.35   # маленькая пауза, чтобы было видно, что выпало

var _body: Node3D


func setup(bonus_data: BonusData) -> void:
	data = bonus_data


func _ready() -> void:
	add_to_group("bonuses")
	_body = Node3D.new()
	add_child(_body)
	# Прозрачный шар, внутри — картинка. Sprite3D — плоская картинка в 3D-мире.
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	ball.mesh = sphere
	ball.material_override = Fx.flat_material(Color(data.color, 0.35))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(ball)
	var sprite := Sprite3D.new()
	sprite.texture = data.icon
	sprite.pixel_size = 0.9 / data.icon.get_width()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.render_priority = 1
	_body.add_child(sprite)


func _physics_process(delta: float) -> void:
	_left -= delta
	_wait -= delta
	if _left <= 0.0:
		queue_free()
		return
	_body.position.y = 0.75 + sin(_left * 3.0) * 0.12
	_body.visible = _left > 3.0 or fmod(_left, 0.3) > 0.1  # скоро исчезнет — мигает

	# Подпрыгнул, упал и лежит на полу. Пола нет — падает вниз.
	var floor_y := Item.floor_height(self, global_position)
	_fall_speed -= 12.0 * delta
	global_position.y += _fall_speed * delta
	if global_position.y <= floor_y and _fall_speed < 0.0:
		global_position.y = floor_y
		_fall_speed = 0.0
	if global_position.y < Player.WATER_LEVEL:
		queue_free()
		return
	if _wait > 0.0:
		return

	# Если коснулись сразу двое, достаётся ближайшему.
	var best: Player = null
	var best_distance := TOUCH_RADIUS
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		var distance := Vector2(offset.x, offset.z).length()
		if player.alive and not player.frozen and absf(offset.y) < 1.2 and distance < best_distance:
			best = player
			best_distance = distance
	if best:
		_apply(best)


func _apply(player: Player) -> void:
	remove_from_group("bonuses")
	queue_free()
	player.end_protection()
	var text := data.display_name
	match data.id:
		"medkit":
			player.heal(data.power)
			text = "+%d HP" % data.power
		"speed":
			player.add_buff("speed", data.power, data.duration, data.color)
		"shield":
			# С щитом Бита не суммируется.
			if player.ability.is_shielding():
				text = "Щит уже есть"
			else:
				player.add_buff("shield", 1.0, data.duration, data.color)
		"impulse":
			_give_charge(player)
	Telemetry.log_event("bonus_taken", player, {"bonus": data.id})
	Sfx.play("bonus", -5.0, 0.05)
	Fx.sparkle(player.global_position + Vector3(0, 1.2, 0), data.color)
	Fx.pulse(player.global_position, 1.1, data.color)
	Fx.popup(player.global_position + Vector3(0, 2.9, 0), text, data.color)


# "Импульс" — это предмет: сразу в руки, а если руки заняты — рядом на пол.
func _give_charge(player: Player) -> void:
	var charge := (get_parent() as Minigame).spawn_item("impulse", global_position + Vector3(0, 1.0, 0))
	if player.held_item == null:
		charge.give_to(player)

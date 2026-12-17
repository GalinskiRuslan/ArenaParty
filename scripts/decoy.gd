# Двойник Миры. Не тело, а картинка: сквозь него можно пройти, он не ранит,
# не подбирает монеты и исчезает от первого удара. Слегка мерцает.
extends Node3D
class_name Decoy

var owner_player: Player
var _direction := Vector3.FORWARD
var _left := 3.0
var _trail := 0.0
var _materials: Array[ShaderMaterial] = []


func setup(player: Player, direction: Vector3, duration: float) -> void:
	owner_player = player
	_direction = direction
	_left = duration


func _ready() -> void:
	add_to_group("decoys")
	var model := Player.make_model(owner_player.data, _materials)
	add_child(model)
	Player.find_animator(model).play("run")
	rotation.y = atan2(-_direction.x, -_direction.z)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 or not is_instance_valid(owner_player):
		pop()
		return
	# У края не падает, а разворачивается.
	if not owner_player.has_floor_at(global_position + _direction * 0.8):
		_direction = -_direction
		rotation.y = atan2(-_direction.x, -_direction.z)
	global_position += _direction * owner_player.data.move_speed * delta

	# Мерцание: внимательный соперник отличит копию.
	var blink := 0.12 + 0.18 * absf(sin(_left * 11.0))
	for mat in _materials:
		mat.set_shader_parameter("tint", Color(owner_player.data.theme_color, blink))
	_trail -= delta
	if _trail <= 0.0:
		_trail = 0.12
		Fx.sparkle(global_position + Vector3(0, 0.8, 0), owner_player.data.theme_color)


func pop() -> void:
	if is_queued_for_deletion():
		return
	remove_from_group("decoys")
	Fx.sparkle(global_position + Vector3(0, 1.2, 0), Color(0.7, 0.5, 1.0))
	Sfx.play("pop", -8.0, 0.1)
	queue_free()

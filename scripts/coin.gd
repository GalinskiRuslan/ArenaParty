# Монета. Корень сцены — Area3D: это "зона", сквозь которую можно пройти,
# но которая замечает, кто в неё вошёл (сигнал body_entered).
# Так делают всё, что подбирают: монеты, аптечки, ключи.
extends Area3D
class_name Coin

signal collected(coin: Coin, player: Player)

const HOVER_HEIGHT := 0.7  # на какой высоте монета висит над полом

var value := 1             # сколько очков даёт (рубин — 3)
var _puller: Player = null # кто притягивает (Фокс)
var _tween: Tween

# Pivot: крутим пустой узел Mesh, а диск внутри него стоит на ребре.
@onready var mesh: Node3D = $Mesh
@onready var disc: MeshInstance3D = $Mesh/Disc


func _ready() -> void:
	add_to_group("coins")
	body_entered.connect(_on_body_entered)

	if value > 1:
		# Рубин: та же монета, только крупнее и красная.
		var ruby := StandardMaterial3D.new()
		ruby.albedo_color = Color(0.95, 0.1, 0.3)
		ruby.emission_enabled = true
		ruby.emission = Color(0.6, 0.0, 0.15)
		disc.material_override = ruby
		mesh.scale = Vector3.ONE * 1.5


func _process(delta: float) -> void:
	mesh.rotate_y(3.0 * delta)  # просто крутится
	if is_instance_valid(_puller):
		global_position = global_position.move_toward(_puller.global_position + Vector3(0, 1, 0), 14.0 * delta)


# --- Притяжение Фокса. Рубин — ценный предмет, его притянуть нельзя. ---
func can_be_pulled() -> bool:
	return value == 1 and monitoring and not is_queued_for_deletion()


func pull_to(player: Player) -> void:
	_puller = player
	if _tween:
		_tween.kill()


# Упасть с неба в точку target.
func fall_to(target: Vector3) -> void:
	global_position = target + Vector3(0, 9, 0)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", target + Vector3(0, HOVER_HEIGHT, 0), 0.8) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)  # подпрыгивает внизу


# Вылететь из игрока и приземлиться в точке target.
func scatter(from: Vector3, target: Vector3) -> void:
	# Первые полсекунды монету нельзя подобрать, иначе её тут же
	# поймает тот же самый игрок. monitoring = "замечать ли вошедших".
	monitoring = false
	global_position = from
	var middle := (from + target) * 0.5 + Vector3(0, 2.0, 0)
	_tween = create_tween()
	_tween.tween_property(self, "global_position", middle, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "global_position", target + Vector3(0, HOVER_HEIGHT, 0), 0.28) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(set.bind("monitoring", true))


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player  # "as" даст null, если это не игрок
	if player and player.alive and not player.frozen:
		# Физика сейчас занята расчётом, поэтому отключаемся "в конце кадра".
		set_deferred("monitoring", false)
		collected.emit(self, player)
		queue_free()

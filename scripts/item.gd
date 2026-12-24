# Предмет: ящик, снежок, капсула. Какой именно — решает data (ItemData).
#   Подобрать: постоять рядом 0.4 секунды. Бросить: кнопка удара.
#   Ударить по лежащему: теряет прочность и отлетает, взрывной — загорается.
#
# Состояния: WORLD (лежит) -> RESERVED (кто-то подбирает) -> HELD (в руках) ->
#            THROWN (летит) -> снова WORLD или BROKEN (сломан).
extends Node3D
class_name Item

signal broken(item: Item)

enum State { WORLD, RESERVED, HELD, THROWN, PULLED, BROKEN }

const PICKUP_RADIUS := 1.2
const THROW_SPEED := 11.0
const THROWER_SAFE_TIME := 0.2   # сколько брошенный предмет не задевает бросившего
const SLIDE_FRICTION := 5.0      # как быстро останавливается скользящий ящик
const DANGEROUS_SLIDE := 3.0     # быстрее этой скорости скользящий ящик сбивает с ног
const KICK_SPEED := 9.0          # с какой скоростью ящик отлетает от удара (тяжёлый — медленнее)
const SLIDE_DAMAGE := 0.7        # урон скользящего ящика: 70% от урона броска
const SLIDE_STUN := 0.9          # и оглушение на столько секунд
const MAX_FUSES := 4             # больше зарядов разом не взрывается: остальные ждут
# Лежащий ящик — твёрдый: в него врезаются, на него можно запрыгнуть. Тело ящика живёт
# на отдельном слое 2, а лучи (пол, стены, обзор) смотрят только слой 1 — ящик не мешает им.
const SOLID_LAYER := 2
const WORLD_MASK := 1
const PICK_REACH := 1.5          # насколько выше или ниже своих ног герой дотянется до предмета
const STACK_GAP := 0.25          # ящик считается «под нами», если его крышка не выше нашего дна на столько
const SEPARATE_SPEED := 3.0      # как быстро расходятся ящики, оказавшиеся друг в друге
const BOUNCE := 0.7              # какую долю скорости получает ящик, в который врезались

var data: ItemData
var state := State.WORLD
var velocity := Vector3.ZERO
var hp := 0.0
var holder: Player = null        # кто держит или кто трогал последним
var reserved_by: Player = null   # кто сейчас подбирает
var fuse_left := -1.0            # таймер взрыва: меньше нуля — не горит
var _pickup_progress := 0.0
var _beep_timer := 0.0
var _flight_time := 0.0
var _slide_hits: Array[Player] = []
var _rolling_bomb := false       # динамит, пинком пущенный по полу: взорвётся, как только остановится
var _material: ShaderMaterial
var _timer_label: Label3D = null
var _body: StaticBody3D = null   # твёрдое тело лежащего ящика (null — предмет проходимый)

@onready var box: MeshInstance3D = $Box


# Вызывать ДО добавления в сцену.
func setup(item_data: ItemData) -> void:
	data = item_data
	hp = data.hp


func _ready() -> void:
	add_to_group("items")
	box.mesh = _make_mesh()
	_material = ShaderMaterial.new()
	_material.shader = Player.TOON_SHADER
	if data.texture:
		_material.set_shader_parameter("color_texture", data.texture)
	else:
		_material.set_shader_parameter("tint", Color(data.color, 1.0))
	var outline := ShaderMaterial.new()
	outline.shader = Player.OUTLINE_SHADER
	_material.next_pass = outline
	box.material_override = _material
	if is_solid():
		_make_body()


# Твёрдые только ящики. Капсулы завода, снежки и прочее на полу лежат под ногами.
func is_solid() -> bool:
	return data.shape == ItemData.Shape.BOX and data.points == 0


func _make_body() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 0   # включается только пока ящик лежит на полу
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = data.size
	shape.shape = box_shape
	_body.add_child(shape)
	add_child(_body)


# Стоит ли кто-то там, где окажется твёрдое тело: оно бы рывком вытолкнуло героя.
func _player_inside() -> bool:
	var top := global_position.y + data.size.y * 0.5
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		if player.alive and absf(offset.x) < data.size.x * 0.5 + 0.35 and absf(offset.z) < data.size.z * 0.5 + 0.35 \
				and player.global_position.y < top - 0.05:   # и тот, над чьей головой ящик ещё падает
			return true
	return false


func _make_mesh() -> Mesh:
	match data.shape:
		ItemData.Shape.SPHERE:
			var sphere := SphereMesh.new()
			sphere.radius = data.size.x * 0.5
			sphere.height = data.size.x
			return sphere
		ItemData.Shape.CAPSULE:
			var capsule := CapsuleMesh.new()
			capsule.radius = data.size.x * 0.5
			capsule.height = data.size.y
			return capsule
	var cube := BoxMesh.new()
	cube.size = data.size
	return cube


func is_armed() -> bool:
	return fuse_left >= 0.0


# Взрывается: такой предмет опасен и для своих.
func is_area() -> bool:
	return data.effect == ItemData.Effect.EXPLODE


func is_on_ground() -> bool:
	return state == State.WORLD or state == State.RESERVED


# Свободный: лежит, никем не занят и не горит.
func is_free() -> bool:
	return state == State.WORLD and not is_armed()


func can_be_pulled() -> bool:
	return is_free() and data.pullable and data.carryable


# Притяжение Фокса: летим к герою и сразу попадаем в руки.
func pull_to(player: Player) -> void:
	holder = player
	state = State.PULLED


func throw(player: Player, direction: Vector3) -> void:
	holder = player
	state = State.THROWN
	_flight_time = 0.0
	Telemetry.log_event("item_thrown", player, {"item": data.id})
	# Бросаем с уровня груди: с высоты над головой ящик перелетал бы ближних врагов.
	var chest := player.global_position + Vector3(0, 1.4, 0)
	global_position = chest
	box.position = Vector3.ZERO
	# Сильный бросает быстрее (значит, дальше), Фласк — высоко навесом.
	velocity = direction * THROW_SPEED * player.data.throw_power / sqrt(data.mass) + Vector3(0, player.data.throw_arc, 0)
	_fly_to(chest + direction * 0.6)


func drop() -> void:
	if state == State.BROKEN:
		return
	state = State.WORLD
	velocity = Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1))


func _physics_process(delta: float) -> void:
	if _body:
		# Твёрдый, пока лежит. В руках, в полёте и сломанный — не мешает никому.
		# Если ящик упал прямо на героя (выронили, прилетел), твердеет, только когда тот отойдёт.
		var solid := state == State.WORLD and (_body.collision_layer != 0 or not _player_inside())
		_body.collision_layer = SOLID_LAYER if solid else 0
	match state:
		State.WORLD, State.RESERVED: _ground_tick(delta)
		State.HELD: _held_tick()
		State.THROWN: _thrown_tick(delta)
		State.PULLED: _pulled_tick(delta)
	if state == State.BROKEN:
		return
	if is_armed():
		_fuse_tick(delta)
	if global_position.y < Player.WATER_LEVEL and state != State.BROKEN:
		state = State.BROKEN
		if not Minigame.is_void(self):
			Fx.splash(Vector3(global_position.x, Player.WATER_LEVEL, global_position.z))
		_remove()


# ---------------------------------------------------------------------------
#  Лежит (или скользит после удара)
# ---------------------------------------------------------------------------
func _ground_tick(delta: float) -> void:
	velocity.y -= CombatRules.GRAVITY * delta
	var rest_y := _support_height() + data.size.y * 0.5
	var step := velocity * delta
	# По горизонтали не проходим сквозь стены, а конвейер везёт ещё и сам.
	var slide_step := Vector3(step.x, 0, step.z)
	if global_position.y <= rest_y + 0.05:
		slide_step += Conveyor.velocity_at(get_tree(), global_position) * delta
	var struck := _crate_at(global_position + slide_step, slide_step) if slide_step.length() > 0.001 else null
	if struck:
		_bump(struck)
		slide_step = Vector3.ZERO
	elif slide_step.length() > 0.001 and _wall_ahead(slide_step):
		slide_step = Vector3.ZERO
		velocity.x = 0.0
		velocity.z = 0.0
	global_position += slide_step + Vector3(0, step.y, 0)
	if global_position.y <= rest_y and velocity.y <= 0.0:
		# Стоим на полу, но по горизонтали можем ещё скользить.
		global_position.y = rest_y
		rotation.x = 0.0
		rotation.z = 0.0
		if is_solid():
			rotation.y = snappedf(rotation.y, PI * 0.5)  # ровно по осям: так ящики стоят вплотную
		var slide := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, SLIDE_FRICTION * delta)
		velocity = slide
		_slide_tick(slide)
		if _rolling_bomb and slide.length() < 0.6:
			_detonate()  # докатился, упёрся в стену или в героя — бах сразу
			return
	if state == State.BROKEN:
		return
	_separate(delta)
	if data.touch_trigger:
		_touch_tick()
		return
	_pickup_tick(delta)


# ---------------------------------------------------------------------------
#  Ящики друг с другом. Это не движок физики: каждый ящик — ровная коробка,
#  и мы сами проверяем, пересекаются ли коробки.
# ---------------------------------------------------------------------------
# Лежащие (и падающие) твёрдые ящики, кроме этого.
func _crates() -> Array[Item]:
	var result: Array[Item] = []
	if not is_solid():
		return result  # капсулы и снежки ни с кем не сталкиваются
	for node in get_tree().get_nodes_in_group("items"):
		var other := node as Item
		if other != self and other.is_solid() and other.is_on_ground():
			result.append(other)
	return result


# Пересечёмся ли с ящиком other, если окажемся в точке pos.
func _touching(other: Item, pos: Vector3) -> bool:
	var gap := (other.global_position - pos).abs()
	var reach := (data.size + other.data.size) * 0.5 - Vector3.ONE * 0.02  # касание — ещё не пересечение
	return gap.x < reach.x and gap.y < reach.y and gap.z < reach.z


# Ящик, в который упрёмся, двигаясь в точку pos в сторону motion.
func _crate_at(pos: Vector3, motion: Vector3) -> Item:
	for other in _crates():
		if _touching(other, pos) and motion.dot(other.global_position - global_position) > 0.0:
			return other
	return null


# Высота опоры под ящиком: пол или крышка ящика, над которым оказался наш центр.
func _support_height() -> float:
	var height := floor_height(self, global_position)
	var bottom := global_position.y - data.size.y * 0.5
	for other in _crates():
		var offset := (global_position - other.global_position).abs()
		var top := other.global_position.y + other.data.size.y * 0.5
		if top <= bottom + STACK_GAP and offset.x < other.data.size.x * 0.5 and offset.z < other.data.size.z * 0.5:
			height = maxf(height, top)
	return height


# Ящики оказались друг в друге (например, один съехал с края) — расталкиваемся вбок.
func _separate(delta: float) -> void:
	for other in _crates():
		if not _touching(other, global_position):
			continue
		var offset := global_position - other.global_position
		var depth_x := (data.size.x + other.data.size.x) * 0.5 - absf(offset.x)
		var depth_z := (data.size.z + other.data.size.z) * 0.5 - absf(offset.z)
		var away := Vector3(1.0 if offset.x >= 0.0 else -1.0, 0, 0)
		if depth_z < depth_x:
			away = Vector3(0, 0, 1.0 if offset.z >= 0.0 else -1.0)
		var step := away * minf(minf(depth_x, depth_z), SEPARATE_SPEED * delta)
		if not _wall_ahead(step):
			global_position += step


# Въехали в другой ящик: отдаём ему часть скорости (тяжёлый сдвигается слабее).
func _bump(other: Item) -> void:
	var motion := Vector3(velocity.x, 0, velocity.z)
	var by: Player = holder if is_instance_valid(holder) else null
	if motion.length() > 1.0:
		other.shove(motion * BOUNCE * 2.0 * data.mass / (data.mass + other.data.mass), by)
		Sfx.play("metal" if data.mass > 1.3 else "hit", -10.0, 0.1)
		if other.data.touch_trigger:
			other.trigger(by)
	velocity.x = 0.0 if _rolling_bomb else velocity.x * 0.2
	velocity.z = 0.0 if _rolling_bomb else velocity.z * 0.2


# Нас толкнул другой ящик.
func shove(push: Vector3, by: Player) -> void:
	velocity.x = push.x
	velocity.z = push.z
	holder = by
	_slide_hits.clear()


# Брошенный ящик налетел на лежащий: сверху — ложится на него, сбоку — толкает и отскакивает.
func _hit_crate(other: Item, delta: float) -> void:
	var flight := Vector3(velocity.x, 0, velocity.z)
	var on_top := global_position.y - other.global_position.y > (data.size.y + other.data.size.y) * 0.25
	if on_top:
		global_position.y = other.global_position.y + (other.data.size.y + data.size.y) * 0.5
	else:
		global_position -= velocity * delta  # назад, туда, где ещё не пересекались
		other.shove(flight * BOUNCE * data.mass / (data.mass + other.data.mass),
			holder if is_instance_valid(holder) else null)
	Sfx.play("hit", -8.0, 0.1)
	_impact(null)
	if not on_top and state == State.WORLD:
		velocity = -flight * 0.1


# Гремучий ящик: стоит кому-то наступить рядом — взрыв.
func _touch_tick() -> void:
	if is_armed():
		return
	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position - global_position
		if player.alive and Vector2(offset.x, offset.z).length() < 0.95 and absf(offset.y + 0.4) < 1.2:
			trigger(null)
			return


# Сработать сразу (касание, попавший ящик, удар). by — кому засчитать взрыв.
func trigger(by: Player) -> void:
	if is_armed() or state == State.BROKEN:
		return
	holder = by
	velocity = Vector3.ZERO
	Sfx.play("fuse", -4.0)
	arm(data.fuse)


# Скользящий ящик упирается в стены. Другие ящики считаются отдельно, выше.
func _wall_ahead(slide_step: Vector3) -> bool:
	var direction := slide_step.normalized()
	var query := PhysicsRayQueryParameters3D.create(global_position,
		global_position + direction * (slide_step.length() + data.size.x * 0.5))
	query.collision_mask = WORLD_MASK
	for p in get_tree().get_nodes_in_group("players"):
		query.exclude += [p.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# Тяжёлый ящик, запущенный по полу, сбивает врагов.
func _slide_tick(slide: Vector3) -> void:
	if slide.length() < DANGEROUS_SLIDE or data.throw_damage <= 0.0 or not is_instance_valid(holder):
		_slide_hits.clear()
		return
	if is_area():
		# Взрывной не бьёт сам: въехал в кого-то — замер у его ног, а там и взрыв.
		for player: Player in get_tree().get_nodes_in_group("players"):
			var near := player.global_position - global_position
			if player.alive and player != holder and Vector2(near.x, near.z).length() < 0.8 and absf(near.y) < 1.2:
				player.knock_item(holder)
				velocity = Vector3.ZERO
				return
		return
	for enemy in holder.enemies():
		var offset := enemy.global_position - global_position
		if Vector2(offset.x, offset.z).length() < 0.8 and absf(offset.y) < 1.2 and not _slide_hits.has(enemy):
			_slide_hits.append(enemy)
			if enemy.receive_hit(holder, slide.normalized(), data.throw_damage * SLIDE_DAMAGE, data.force):
				enemy.stun_hard(SLIDE_STUN)
				Fx.popup(enemy.global_position + Vector3(0, 2.6, 0), "Оглушён!", Color(1, 0.9, 0.4))
			Sfx.play("hit", -5.0, 0.12)
			Fx.shake(0.15)
			velocity *= 0.4
	# Въехал в гремучий ящик — взрыв.
	for other: Item in get_tree().get_nodes_in_group("items"):
		if other != self and other.data.touch_trigger and other.is_on_ground() \
				and other.global_position.distance_to(global_position) < 0.85:
			other.trigger(holder)
			velocity = Vector3.ZERO
			return


# Подбор. Предмет РЕЗЕРВИРУЕТСЯ за одним игроком: пока он подбирает, второму
# тот же предмет достаться не может.
func _pickup_tick(delta: float) -> void:
	if is_armed() or not data.carryable:
		_cancel_reserve()
		return
	if state == State.RESERVED and not _can_pick(reserved_by):
		_cancel_reserve()
	if state == State.WORLD:
		_reserve_for_nearest()
	if state != State.RESERVED:
		return
	_pickup_progress += delta
	var lift := reserved_by.lift_duration(self)
	if _pickup_progress >= lift:
		give_to(reserved_by)
		return
	# Картинка ящика сначала лежит (герой нагибается), потом едет вверх над головой.
	var share := clampf((_pickup_progress / lift - 0.45) / 0.55, 0.0, 1.0)
	share = share * share * (3.0 - 2.0 * share)
	box.global_position = global_position.lerp(reserved_by.global_position + Vector3(0, 2.7, 0), share)


func _reserve_for_nearest() -> void:
	var best: Player = null
	var best_distance := PICKUP_RADIUS + 0.001
	for player: Player in get_tree().get_nodes_in_group("players"):
		if not _can_pick(player) or player.nearest_pickup() != self or not player.grab_requested():
			continue
		var distance := flat_distance(player.global_position)
		if distance < best_distance:
			best = player
			best_distance = distance
	if best:
		best.grab_requested(true)  # нажатие израсходовано на этот ящик
		state = State.RESERVED
		reserved_by = best
		_pickup_progress = 0.0
		best.start_lift(self)


func _cancel_reserve() -> void:
	if state == State.RESERVED:
		state = State.WORLD
	if is_instance_valid(reserved_by):
		reserved_by.stop_lift(self)
	reserved_by = null
	_pickup_progress = 0.0
	box.position = Vector3.ZERO


func flat_distance(point: Vector3) -> float:
	var offset := point - global_position
	return Vector2(offset.x, offset.z).length()


func _can_pick(player: Player) -> bool:
	return is_instance_valid(player) and player.can_pick_up() \
		and flat_distance(player.global_position) <= PICKUP_RADIUS \
		and absf(player.global_position.y - global_position.y) < PICK_REACH \
		and Vector2(velocity.x, velocity.z).length() < DANGEROUS_SLIDE


# Отдать в руки. Двойной выдачи быть не может: второй раз сюда не зайдём,
# потому что предмет уже HELD.
func give_to(player: Player) -> void:
	if state == State.HELD or state == State.BROKEN or player.held_item != null:
		return
	holder = player
	player.stop_lift(self)
	reserved_by = null
	_pickup_progress = 0.0
	box.position = Vector3.ZERO
	state = State.HELD
	player.held_item = self
	player.end_protection()
	Telemetry.log_event("item_picked", player, {"item": data.id})
	Sfx.play("pickup", -8.0, 0.1)
	Fx.popup(player.global_position + Vector3(0, 2.9, 0), data.display_name, data.color)


# ---------------------------------------------------------------------------
#  В руках, в полёте, притягивается
# ---------------------------------------------------------------------------
func _held_tick() -> void:
	if not is_instance_valid(holder) or not holder.alive:
		drop()
		return
	global_position = holder.global_position + Vector3(0, 2.7, 0)
	rotation = Vector3(0, holder.rotation.y, 0)


func _thrown_tick(delta: float) -> void:
	_flight_time += delta
	velocity.y -= CombatRules.GRAVITY * 0.5 * delta
	rotation += Vector3(8, 3, 0) * delta
	_fly_to(global_position + velocity * delta)
	if state != State.THROWN:
		return
	for decoy: Decoy in get_tree().get_nodes_in_group("decoys"):
		if decoy.owner_player != holder and _touches(decoy.global_position):
			decoy.pop()
			_impact(null)
			return
	for other: Item in get_tree().get_nodes_in_group("items"):
		if other != self and other.data.touch_trigger and other.is_on_ground() \
				and other.global_position.distance_to(global_position) < 0.8:
			other.trigger(holder if is_instance_valid(holder) else null)
			_impact(null)
			return
	for player: Player in get_tree().get_nodes_in_group("players"):
		# Первые 0.2 секунды предмет не задевает того, кто бросил.
		if player == holder and _flight_time < THROWER_SAFE_TIME:
			continue
		if player.alive and _touches(player.global_position):
			_impact(player)
			return
	if is_solid():
		# Два ящика столкнулись в воздухе — оба падают.
		for node in get_tree().get_nodes_in_group("items"):
			var flying := node as Item
			if flying != self and flying.state == State.THROWN and flying.is_solid() and _touching(flying, global_position):
				Sfx.play("hit", -8.0, 0.1)
				flying._impact(null)
				_impact(null)
				return
		for other in _crates():
			if _touching(other, global_position):
				_hit_crate(other, delta)
				return
	if velocity.y < 0.0 and global_position.y < floor_height(self, global_position) + data.size.y * 0.6:
		_impact(null)


# Передвинуться, но не сквозь стену: луч из старой точки в новую.
func _fly_to(target: Vector3) -> void:
	var hit := cast_ray(self, global_position, target)
	if hit.is_empty() or hit.normal.y > 0.7:  # 0.7 и больше — это пол, им займётся обычная проверка
		global_position = target
		return
	global_position = hit.position - (target - global_position).normalized() * 0.15
	if hit.collider is Destructible:
		hit.collider.take_hit(holder, data.throw_damage, "throw")
	velocity = Vector3.ZERO
	_impact(null)


func _touches(feet: Vector3) -> bool:
	var offset := feet + Vector3(0, 1.0, 0) - global_position
	return Vector2(offset.x, offset.z).length() < 0.75 and absf(offset.y) < 1.2


# Долетел: до игрока или до пола/стены (null).
func _impact(target: Player) -> void:
	var flight := Vector3(velocity.x, 0, velocity.z)
	state = State.WORLD
	if target and not is_area():
		if is_instance_valid(holder):
			target.receive_hit(holder, flight.normalized(), data.throw_damage, data.force)
		Sfx.play("hit", -5.0, 0.12)
		Fx.shake(0.15)
	velocity = flight * (0.1 if target else 0.2)
	if data.mass > 1.3:
		Sfx.play("metal", -6.0, 0.1)
		Fx.shake(0.12)
	if target == null and data.floor_damage > 0 and not is_area():
		var plate := Plate.under(get_tree(), global_position)
		if plate:
			plate.damage(data.floor_damage)
	if is_area():
		velocity = Vector3.ZERO
		if data.impact_explode:
			# Динамит: попал — сразу взрыв. Попал в героя — взрыв прямо на нём,
			# и выбита плита у него под ногами.
			if target:
				global_position = target.global_position + Vector3(0, 0.6, 0)
			_detonate()
		else:
			if target:  # ящик попал в героя — тот роняет то, что держал
				target.knock_item(holder if is_instance_valid(holder) else null)
				Sfx.play("hit", -5.0, 0.12)
			arm(data.fuse)
	else:
		_lose_hp(data.impact_damage, holder if is_instance_valid(holder) else null)


func _pulled_tick(delta: float) -> void:
	if not is_instance_valid(holder) or not holder.alive or holder.held_item:
		drop()
		return
	var target := holder.global_position + Vector3(0, 1.2, 0)
	global_position = global_position.move_toward(target, 14.0 * delta)
	Fx.sparkle(global_position, holder.data.theme_color)
	if global_position.distance_to(target) < 0.4:
		give_to(holder)


# ---------------------------------------------------------------------------
#  Прочность
# ---------------------------------------------------------------------------
# По лежащему предмету ударили.
func take_hit(player: Player, direction: Vector3, damage := CombatRules.HIT_DAMAGE) -> void:
	if not is_on_ground():
		return
	holder = player
	_cancel_reserve()
	player.block_pickup(1.0)  # раз бьёт — значит, подбирать пока не хочет
	_slide_hits.clear()
	if data.touch_trigger:
		trigger(player)
		return
	if is_area():
		if data.impact_explode:
			# Динамит никогда не горит по таймеру: пущенный пинком, он катится по полу
			# и взрывается там, где во что-то врежется или остановится.
			velocity = direction * KICK_SPEED / sqrt(data.mass)
			Fx.dust(global_position - Vector3(0, data.size.y * 0.5, 0), 6)
			_rolling_bomb = true
			return
		if data.kick_fuse > 0.0:
			# Скользит по полу, а фитиль горит kick_fuse секунд.
			velocity = direction * KICK_SPEED / sqrt(data.mass)
			Fx.dust(global_position - Vector3(0, data.size.y * 0.5, 0), 6)
			arm(data.kick_fuse)
			return
		# Поджечь и отправить от себя — главный трюк со взрывным ящиком.
		velocity = direction * 6.0 + Vector3(0, 2.0, 0)
		arm(data.fuse)
		return
	# Ящик от удара скользит по полу и сбивает того, в кого врежется.
	# Ресурсы (капсулы) и декорации только сдвигаются.
	var kickable := data.carryable and data.points == 0 and data.throw_damage > 0.0
	velocity = direction * (KICK_SPEED / sqrt(data.mass) if kickable else 3.0)
	Sfx.play("metal" if data.mass > 1.3 else "hit", -8.0, 0.1)
	if kickable:
		Fx.dust(global_position - Vector3(0, data.size.y * 0.5, 0), 6)
	_lose_hp(damage, player)


# Рядом что-то взорвалось.
func on_blast(center: Vector3, player: Player, damage: float) -> void:
	if not is_on_ground():
		return
	if is_area():
		if not is_armed():
			holder = player
		arm(data.fuse)  # своя полная задержка: цепочка видна и от неё можно уйти
		return
	var away := global_position - center
	away.y = 0.0
	velocity = away.normalized() * 6.0 / data.mass + Vector3(0, 3.0, 0)
	_lose_hp(damage, player)


func _lose_hp(amount: float, player: Player) -> void:
	if data.hp <= 0.0 or state == State.BROKEN:
		return  # неразрушимый или уже сломан
	hp -= amount
	if hp <= 0.0:
		_break(player)
	elif amount > 0.0:
		# Повреждённый темнеет.
		_material.set_shader_parameter("tint", Color(0.1, 0.08, 0.08, 0.35) if data.texture else Color(data.color.darkened(0.3), 1.0))
		Fx.debris(global_position, data.color)


# Сломался. Содержимое выдаётся ровно один раз: второй раз BROKEN не пропустит.
func _break(player: Player) -> void:
	if state == State.BROKEN:
		return
	state = State.BROKEN
	Telemetry.log_event("object_destroyed", player, {"object": data.id})
	Sfx.play("freeze" if data.effect == ItemData.Effect.ICE else "crate_break", -7.0, 0.1)
	Fx.debris(global_position, data.color)
	if data.effect == ItemData.Effect.ICE:
		var puddle := Puddle.new()
		puddle.setup_neutral(data.color, data.radius, data.duration, data.power)
		get_parent().add_child(puddle)
		puddle.global_position = Vector3(global_position.x, maxf(floor_height(self, global_position), -1.0) + 0.03, global_position.z)
	broken.emit(self)  # бонус из синего ящика выдаёт мини-игра
	_remove()


func _remove() -> void:
	if is_instance_valid(holder) and holder.held_item == self:
		holder.held_item = null
	remove_from_group("items")
	queue_free()


# Убрать без следа (доставлен, конец времени).
func consume() -> void:
	state = State.BROKEN
	_remove()


# ---------------------------------------------------------------------------
#  Взрыв
# ---------------------------------------------------------------------------
# Зажечь. Одна активация на предмет: горящий второй раз не поджечь.
func arm(time: float) -> void:
	if is_armed() or state == State.BROKEN:
		return
	var burning := 0
	for other: Item in get_tree().get_nodes_in_group("items"):
		if other.is_armed():
			burning += 1
	fuse_left = time + maxf(burning - MAX_FUSES + 1, 0.0) * 0.4
	_beep_timer = 0.0
	_cancel_reserve()
	if data.countdown:
		_timer_label = Label3D.new()
		_timer_label.font_size = 96
		_timer_label.outline_size = 24
		_timer_label.pixel_size = 0.008
		_timer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_timer_label.no_depth_test = true
		_timer_label.modulate = Color(1, 0.85, 0.3)
		add_child(_timer_label)
		_timer_label.position = Vector3(0, 0.95, 0)


func _fuse_tick(delta: float) -> void:
	fuse_left -= delta
	if fuse_left <= 0.0:
		_detonate()
		return
	if _timer_label:
		_timer_label.text = str(ceili(fuse_left))
		_timer_label.global_rotation = Vector3.ZERO
	# Чем меньше осталось, тем чаще пищит и мигает. Кольцо показывает опасную зону.
	_material.set_shader_parameter("flash", 1.0 if fmod(fuse_left, 0.2) > 0.1 else 0.0)
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_beep_timer = clampf(fuse_left * 0.3, 0.08, 0.35)
		Sfx.play("fuse", -10.0)
		Fx.ring(Vector3(global_position.x, floor_height(self, global_position), global_position.z), data.radius, data.color, _beep_timer)


# Задевает всех в радиусе, и бросившего тоже.
# Динамит в руках, а по герою ударили (или попали ящиком): динамит падает
# на него и взрывается прямо на нём. Радиус маленький, а того, кто ударил,
# взрыв не задевает: иначе бить несущего динамит было бы невыгодно.
const DROPPED_RADIUS := 1.0


func burst_on(carrier: Player, by: Player) -> void:
	if state == State.BROKEN:
		return
	if carrier.held_item == self:
		carrier.held_item = null
	holder = by if is_instance_valid(by) and by != carrier else null
	global_position = carrier.global_position + Vector3(0, 0.5, 0)
	box.position = Vector3.ZERO
	Fx.popup(carrier.global_position + Vector3(0, 2.9, 0), "Бах!", data.color)
	_detonate(DROPPED_RADIUS, by)


func _detonate(radius := -1.0, spare: Player = null) -> void:
	if radius < 0.0:
		radius = data.radius
	var center := global_position
	var owner_player: Player = holder if is_instance_valid(holder) else null
	state = State.BROKEN
	_remove()
	Telemetry.log_event("object_destroyed", owner_player, {"object": data.id})
	Sfx.play("explosion", -2.0, 0.06)
	Fx.explosion(center, radius, data.color)
	Fx.shake(0.45)

	for player: Player in get_tree().get_nodes_in_group("players"):
		var offset := player.global_position + Vector3(0, 0.6, 0) - center
		if not player.alive or offset.length() > radius or player == spare:
			continue
		offset.y = 0.0
		var direction := offset.normalized()
		if direction == Vector3.ZERO:
			direction = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		player.receive_blast(owner_player, direction, data.throw_damage, data.force)

	for decoy: Decoy in get_tree().get_nodes_in_group("decoys"):
		if decoy.global_position.distance_to(center) < radius + 0.6:
			decoy.pop()
	# Взрыв поджигает и ломает соседние предметы, барьеры и плитки пола.
	for other: Item in get_tree().get_nodes_in_group("items"):
		if other.global_position.distance_to(center) < radius + 0.3:
			other.on_blast(center, owner_player, data.throw_damage)
	for wall: Destructible in get_tree().get_nodes_in_group("destructibles"):
		if wall.closest_point(center).distance_to(center) < radius:
			wall.take_hit(owner_player, data.throw_damage, "blast")
	for tile: Tile in get_tree().get_nodes_in_group("tiles"):
		var flat := tile.global_position - center
		flat.y = 0.0
		if flat.length() < radius:
			tile.add_wear(0.5)
	if data.floor_damage > 0:
		Plate.explode(get_tree(), center)


# ---------------------------------------------------------------------------
#  Лучи
# ---------------------------------------------------------------------------
# Луч по стенам и полу: игроков не замечает.
static func cast_ray(node: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = WORLD_MASK  # твёрдые ящики (слой 2) лучом не видны
	for p in node.get_tree().get_nodes_in_group("players"):
		query.exclude += [p.get_rid()]
	return node.get_world_3d().direct_space_state.intersect_ray(query)


# Высота пола под точкой (или очень низко, если пола нет).
static func floor_height(node: Node3D, point: Vector3) -> float:
	var hit := cast_ray(node, point + Vector3(0, 0.3, 0), point + Vector3(0, -20, 0))
	return hit.position.y if hit else -100.0

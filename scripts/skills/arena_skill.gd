# Второе умение героя — своё на каждой арене. Один класс умеет все виды (kind):
# снаряд, рывок, прыжок, лужа, стена... Числа берёт из SkillBook.
extends Ability
class_name ArenaSkill

var spec: Dictionary = {}

var _direction := Vector3.FORWARD
var _start := Vector3.ZERO
var _hit: Array[Player] = []
var _target: Player = null
var _time := 0.0


func _configure() -> void:
	windup_time = spec.get("windup", 0.0)
	match spec.kind:
		"dash": active_time = spec.distance / 13.0 + 0.1
		"leap": active_time = 0.5
		"hook": recovery_time = 0.2


func cooldown_time() -> float:
	return spec.cd


func title() -> String:
	return spec.name


func blocks_movement() -> bool:
	return state == State.ACTIVE and spec.kind in ["dash", "leap"] or state == State.WINDUP and spec.kind in ["blast", "hook"]


func blocks_attack() -> bool:
	return state != State.READY


func forced_velocity() -> Vector3:
	if state != State.ACTIVE:
		return Vector3.ZERO
	match spec.kind:
		"dash": return _direction * 13.0
		"leap": return _direction * spec.distance / 0.5
	return Vector3.ZERO


func looped_animation() -> String:
	return "dash" if state == State.ACTIVE and spec.kind == "dash" else ""


# ---------------------------------------------------------------------------
#  Можно ли применить
# ---------------------------------------------------------------------------
func _can_use() -> bool:
	match spec.kind:
		"hook": return _find_in_front(spec.range) != null
		"blink_behind", "swap": return _nearest(spec.range) != null
		"op": return player.arena().skill_ready(spec.op, player, spec)
	return true


func fail_text() -> String:
	match spec.kind:
		"hook", "blink_behind", "swap": return "Нет цели"
	return "Сейчас не поможет"


func _on_windup() -> void:
	_direction = player.facing
	var color := player.data.theme_color
	match spec.kind:
		"shot", "fan":
			player.play_action("throw")
			Sfx.play("charge", -10.0, 0.1)
		"blast":
			player.play_action("slam")
			Sfx.play("charge", -8.0, 0.05)
			Fx.ring(player.global_position, spec.radius, color, windup_time)
		"zone":
			player.play_action("throw")
			Fx.ring(_spot(), spec.radius, color, windup_time)
		"hook":
			player.play_action("throw")
		"op":
			player.play_action(spec.get("anim", "cast"))
			if spec.has("radius"):
				Fx.ring(_spot(), spec.radius, color, windup_time)
		_:
			player.play_action("cast", 1.3)


# Точка перед героем, куда ляжет лужа или колба.
func _spot() -> Vector3:
	var spot := player.global_position + player.facing * float(spec.get("distance", 0.0))
	spot.y = 0.0
	return spot


# ---------------------------------------------------------------------------
#  Действие
# ---------------------------------------------------------------------------
func _on_activate() -> void:
	_direction = player.facing
	_start = player.global_position
	_hit.clear()
	_time = 0.0
	var color := player.data.theme_color
	match spec.kind:
		"shot": _shoot(_direction)
		"fan":
			for i in spec.count:
				_shoot(_direction.rotated(Vector3.UP, (i - (spec.count - 1) * 0.5) * 0.3))
		"dash":
			Sfx.play("dash", -5.0, 0.08)
		"leap":
			player.play_action("leap")
			player.velocity.y = 6.2
			Sfx.play("push", -4.0, 0.1)
		"blast": _blast()
		"zone": _make_zone()
		"turret": _make_turret()
		"drone": _make_drone()
		"mine": _make_mine()
		"wall": _make_wall()
		"blink": _blink(_direction * spec.distance)
		"blink_behind": _blink_behind()
		"swap": _swap()
		"hook": _hook()
		"vanish":
			player.vanish(spec.time)
			Fx.sparkle(player.global_position + Vector3(0, 1, 0), color)
			Sfx.play("decoy", -5.0)
		"buff":
			player.play_action("cast", 1.6)
			player.add_buff(spec.buff, spec.power, spec.time, color)
			if spec.has("speed"):
				player.add_buff("speed", spec.speed, spec.time, color)
			Sfx.play("bonus", -8.0, 0.1)
			Fx.pulse(player.global_position, 1.2, color)
		"op":
			if player.arena().skill_op(spec.op, player, spec, _spot(), null):
				Fx.pulse(_spot(), spec.get("radius", 1.5), color)


# Нанести эффект умения одному врагу.
func _apply(target: Player, direction: Vector3) -> void:
	if not is_instance_valid(target) or not target.alive:
		return
	var passed := true
	if spec.get("dmg", 0.0) > 0.0 or spec.get("force", 0.0) > 0.0:
		passed = target.receive_hit(player, direction, spec.get("dmg", 0.0), spec.get("force", 0.0))
	elif target.protection_left > 0.0:
		passed = false
	if not passed:
		return
	if spec.has("slow"):
		target.apply_slow(spec.slow[0], spec.slow[1])
	if spec.has("op"):
		player.arena().skill_op(spec.op, player, spec, target.global_position, target)
	Sfx.play("hit", -6.0, 0.12)


func _shoot(direction: Vector3) -> void:
	Sfx.play("push", -5.0, 0.2)
	var shot := SkillShot.new()
	shot.setup(player, direction, spec, _apply)
	player.get_parent().add_child(shot)
	shot.global_position = player.global_position + direction * 0.6 + Vector3(0, 1.1, 0)


func _blast() -> void:
	Sfx.play("shockwave", -4.0, 0.06)
	Fx.pulse(player.global_position, spec.radius, player.data.theme_color)
	Fx.dust(player.global_position, 16)
	Fx.shake(0.28)
	for enemy in player.enemies():
		var away := enemy.global_position - player.global_position
		away.y = 0.0
		if away.length() <= spec.radius and player.can_see(enemy):
			_apply(enemy, away.normalized() if away.length() > 0.05 else player.facing)
	if spec.has("op") and spec.op in ["stomp", "crack_around"]:
		player.arena().skill_op(spec.op, player, spec, player.global_position, null)


func _make_zone() -> void:
	var zone := SkillZone.new()
	zone.setup(player, spec)
	player.get_parent().add_child(zone)
	zone.global_position = _spot() + Vector3(0, 0.03, 0)
	Sfx.play("splat", -5.0, 0.1)


func _make_turret() -> void:
	var turret := SkillTurret.new()
	turret.setup(player, spec)
	player.get_parent().add_child(turret)
	turret.global_position = player.global_position + player.facing * 0.9
	Sfx.play("metal", -8.0, 0.1)


func _make_drone() -> void:
	var drone := SkillDrone.new()
	drone.setup(player, spec)
	player.get_parent().add_child(drone)
	drone.global_position = player.global_position + Vector3(0, 2.4, 0)
	Sfx.play("bonus", -8.0, 0.1)


func _make_mine() -> void:
	var mine := SkillMine.new()
	mine.setup(player, spec, _apply)
	player.get_parent().add_child(mine)
	mine.global_position = player.global_position - player.facing * 0.7
	mine.global_position.y = 0.0
	Sfx.play("pop", -10.0, 0.1)


# Стена не появляется внутри игрока: отодвигаем её, пока место не освободится.
func _make_wall() -> void:
	var size := Vector3(spec.width, 1.3, 0.7)
	for distance: float in [1.4, 1.8, 2.2]:
		var spot := player.global_position + player.facing * distance
		spot.y = 0.0
		if not player.has_floor_at(spot):
			break
		var wall := Destructible.new()
		wall.setup(spec.wall, spec.hp, size, Color(0.55, 0.8, 0.95) if spec.wall == "ice" else Color(0.5, 0.48, 0.46))
		wall.lifetime = spec.time
		wall.rotation.y = atan2(player.facing.x, player.facing.z)
		wall.position = spot
		var free := true
		for other: Player in player.get_tree().get_nodes_in_group("players"):
			if other.alive and wall.local_distance(other.global_position) < 0.5:
				free = false
		if not free:
			wall.free()
			continue
		player.get_parent().add_child(wall)
		wall.rise()
		Sfx.play("anchor", -6.0, 0.1)
		Fx.dust(spot, 14)
		Fx.shake(0.15)
		return
	Fx.popup(player.global_position + Vector3(0, 2.9, 0), "Нет места", Color.WHITE)


func _blink(offset: Vector3) -> void:
	# Ищем самое дальнее место, где есть пол и нет стены на пути.
	for share: float in [1.0, 0.85, 0.7, 0.55, 0.4]:
		var target := player.global_position + offset * share
		var chest := Vector3(0, 0.8, 0)
		if player.has_floor_at(target) and Item.cast_ray(player, player.global_position + chest, target + chest).is_empty():
			_teleport(player, target)
			return


func _teleport(who: Player, target: Vector3) -> void:
	Fx.sparkle(who.global_position + Vector3(0, 1, 0), player.data.theme_color)
	who.global_position = target
	who.velocity = Vector3.ZERO
	who.knockback = Vector3.ZERO
	Fx.sparkle(target + Vector3(0, 1, 0), player.data.theme_color)
	Fx.pulse(target, 1.0, player.data.theme_color)
	Sfx.play("decoy", -5.0, 0.1)


func _blink_behind() -> void:
	var enemy := _nearest(spec.range)
	if enemy == null:
		return
	var spot := enemy.global_position - enemy.facing * 1.0
	if not _can_stand(enemy, spot):
		spot = enemy.global_position + enemy.facing * 1.0
	if not _can_stand(enemy, spot):
		return
	_teleport(player, spot)
	player.facing = (enemy.global_position - spot).normalized()
	player.play_action("combo2")
	_apply(enemy, player.facing)


# Есть пол, и между врагом и этим местом нет стены: иначе можно выскочить за ринг.
func _can_stand(enemy: Player, spot: Vector3) -> bool:
	var chest := Vector3(0, 0.6, 0)
	return player.has_floor_at(spot) and Item.cast_ray(player, enemy.global_position + chest, spot + chest).is_empty()


func _swap() -> void:
	var enemy := _nearest(spec.range)
	if enemy == null or enemy.protection_left > 0.0:
		return
	var mine := player.global_position
	_teleport(player, enemy.global_position)
	_teleport(enemy, mine)
	enemy.apply_stun(0.3)


func _hook() -> void:
	var enemy := _find_in_front(spec.range)
	if enemy == null:
		return
	Fx.beam(player.global_position + Vector3(0, 1.1, 0), enemy.global_position + Vector3(0, 1.1, 0), player.data.theme_color)
	Sfx.play("pull", -4.0, 0.05)
	var to_me := player.global_position - enemy.global_position
	to_me.y = 0.0
	if enemy.receive_hit(player, to_me.normalized(), spec.dmg, 0.01) and not enemy.holds_ground():
		# Ровно столько скорости, чтобы остановиться рядом с нами.
		enemy.knockback = to_me.normalized() * maxf(to_me.length() - 1.3, 0.0) * CombatRules.KNOCKBACK_DECAY * 1.1


func _on_active_tick(delta: float) -> void:
	_time += delta
	match spec.kind:
		"dash": _dash_tick()
		"leap":
			if _time > 0.2 and (player.is_on_floor() or _time >= 0.48):
				_land()


func _dash_tick() -> void:
	Fx.sparkle(player.global_position + Vector3(0, 1, 0), player.data.theme_color)
	for enemy in player.enemies():
		var offset := enemy.global_position - player.global_position
		if not _hit.has(enemy) and Vector2(offset.x, offset.z).length() < 1.1 and absf(offset.y) < 1.3:
			_hit.append(enemy)
			_apply(enemy, _direction.rotated(Vector3.UP, 0.7 if _direction.cross(offset).y > 0.0 else -0.7))
	var passed := player.global_position - _start
	var next := player.global_position + _direction * 0.8
	if Vector2(passed.x, passed.z).length() >= spec.distance or not player.has_floor_at(next) or player.is_on_wall():
		_finish()


func _land() -> void:
	player.velocity.y = 0.0
	_finish()
	player.play_action("land")
	_blast()


func _on_finish() -> void:
	if spec.kind in ["dash", "leap"]:
		player.walk_velocity = Vector3.ZERO


# ---------------------------------------------------------------------------
#  Поиск цели
# ---------------------------------------------------------------------------
func _nearest(max_distance: float) -> Player:
	var best: Player = null
	for enemy in player.enemies():
		var distance := player.global_position.distance_to(enemy.global_position)
		if distance < max_distance and enemy.global_position.y > -0.5:
			max_distance = distance
			best = enemy
	return best


func _find_in_front(max_distance: float) -> Player:
	var best: Player = null
	for enemy in player.enemies():
		var offset := enemy.global_position - player.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > 0.8 and distance < max_distance and player.facing.dot(offset / distance) > 0.82 and player.can_see(enemy):
			max_distance = distance
			best = enemy
	return best


func threatens(point: Vector3) -> bool:
	if state != State.WINDUP or spec.kind != "blast":
		return false
	var offset := point - player.global_position
	return Vector2(offset.x, offset.z).length() < spec.radius + 0.3


# ---------------------------------------------------------------------------
#  Когда умение нужно боту
# ---------------------------------------------------------------------------
func bot_wants() -> bool:
	var distance := player.bot_target_distance()
	match spec.kind:
		"shot", "fan":
			return distance < spec.range * 0.7 and distance > 1.6 and _aim()
		"hook": return _aim() and _find_in_front(spec.range) != null and distance > 2.2
		"dash":
			if player.edge_distance(player.global_position + player.facing * spec.distance) < 0.7:
				return false
			return distance < spec.distance and distance > 1.4 and _aim()
		"leap":
			return distance < spec.distance + 0.8 and distance > 2.0 and _aim() \
				and player.has_floor_at(player.global_position + player.facing * minf(distance, spec.distance))
		"blast": return distance < spec.radius * 0.75
		"zone": return player.hp < player.data.max_hp * 0.6 if spec.has("heal") else distance < 3.4 and _aim()
		"turret": return distance < spec.range * 0.8
		"wall": return distance < 4.0 and distance > 2.0 and randf() < 0.15
		"mine": return randf() < 0.1
		"drone": return true
		"blink": return player.edge_distance(player.global_position + player.facing * 4.0) > 1.0 and randf() < 0.1
		"blink_behind", "swap": return distance < spec.range and randf() < 0.3
		"vanish": return distance < 4.0 and randf() < 0.2 or player.held_item != null
		"buff": return distance < 5.0 or player.bot_goal.is_valid()
		"op": return player.arena().skill_bot_wants(spec.op, player, spec)
	return false


func _aim() -> bool:
	if not is_instance_valid(player._bot_target):
		return false
	var offset := player._bot_target.global_position - player.global_position
	offset.y = 0.0
	if player.bot_goal.is_valid():
		return player.facing.dot(offset.normalized()) > 0.9
	player.facing = offset.normalized()
	return true

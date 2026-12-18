# Фокс — "Притяжение": один свободный предмет рядом прилетает к герою.
# Что можно притягивать, решают правила арены.
extends Ability

const RADIUS := 2.6

var _target: Node3D = null


func _configure() -> void:
	windup_time = 0.15


func _can_use() -> bool:
	_target = _find_target()
	return _target != null and (player.held_item == null or not _target is Item)


func fail_text() -> String:
	return "Нечего притянуть" if player.held_item == null else "Руки заняты"


func _on_windup() -> void:
	player.play_action("cast", 1.4)
	Sfx.play("pull", -6.0, 0.05)
	Fx.ring(player.global_position, RADIUS, player.data.theme_color, 0.2)


func _on_activate() -> void:
	if not is_instance_valid(_target) or not _target.can_be_pulled():
		_target = _find_target()
	if _target:
		Fx.beam(player.global_position + Vector3(0, 1.0, 0), _target.global_position, player.data.theme_color)
		_target.pull_to(player)


func _find_target() -> Node3D:
	var best: Node3D = null
	var best_distance := RADIUS
	for group in player.rules.pullable_groups:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			var distance := player.global_position.distance_to(node.global_position)
			if distance <= best_distance and node.can_be_pulled() and _path_is_clear(node):
				best_distance = distance
				best = node
	return best


# Между героем и предметом не должно быть стены или камня.
func _path_is_clear(node: Node3D) -> bool:
	var from := player.global_position + Vector3(0, 0.7, 0)
	var to := node.global_position
	to.y = maxf(to.y, 0.7)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = Item.WORLD_MASK  # ящики не заслоняют обзор
	for p in get_tree().get_nodes_in_group("players"):
		query.exclude += [p.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func bot_wants() -> bool:
	if player.held_item:
		return false
	var target := _find_target()
	return target != null and player.global_position.distance_to(target.global_position) > 1.3

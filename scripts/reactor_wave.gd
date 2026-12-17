# Волна реактора: круглая зона вокруг центра, отбрасывает наружу.
extends Hazard
class_name ReactorWave

var radius := 5.5
var _zone: HazardZone


func _build() -> void:
	hazard_id = "reactor_wave"
	warning_time = 1.5
	active_time = 0.3
	damage = 10.0      # в документе не указано — наша гипотеза
	push = 7.0
	stun = 0.35
	active_sound = "wave"
	_zone = HazardZone.circle(radius, Color(0.2, 0.9, 1.0))
	add_child(_zone)
	_zone.position.y = 0.06


func _contains(point: Vector3) -> bool:
	var offset := point - global_position
	return Vector2(offset.x, offset.z).length() <= radius


func _on_tick(_delta: float) -> void:
	if state == State.WARNING:
		_zone.show_warning(progress())


func _on_active() -> void:
	_zone.show_active()
	Fx.pulse(global_position, radius, Color(0.3, 0.95, 1.0))
	Fx.shake(0.45)


func _on_stop() -> void:
	_zone.visible = false

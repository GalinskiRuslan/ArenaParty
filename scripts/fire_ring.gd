# Огненное кольцо: всё, что снаружи круга, горит. Круг сжимается.
extends Hazard
class_name FireRing

var start_radius := 8.5
var radius := 8.5
var _speed := 0.0
var _min := 1.6
var _burning := false
var _mesh: MeshInstance3D
var _wall: MeshInstance3D


func _build() -> void:
	hazard_id = "fire_ring"
	damage = 5.0
	warning_time = 1.5
	active_time = 999.0
	active_sound = "explosion"
	_wall = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.2
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 64
	_wall.mesh = tube
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://models/fire.gdshader")
	_wall.material_override = mat
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.position.y = 0.55
	add_child(_wall)
	_wall.visible = false


func ignite(time: float, min_radius: float) -> void:
	radius = start_radius
	_min = min_radius
	_speed = (start_radius - min_radius) / time
	trigger()


func _contains(point: Vector3) -> bool:
	var offset := point - global_position
	return Vector2(offset.x, offset.z).length() > radius


# Боты обходят и то место, которое загорится через секунду.
func threatens(point: Vector3) -> bool:
	var offset := point - global_position
	return is_dangerous() and Vector2(offset.x, offset.z).length() > radius - 0.7


func _on_warning() -> void:
	_wall.visible = true
	_place()


func _on_tick(delta: float) -> void:
	if state == State.ACTIVE:
		radius = maxf(radius - _speed * delta, _min)
		_place()


func _place() -> void:
	_wall.scale = Vector3(radius, 1.0, radius)


func _on_stop() -> void:
	_wall.visible = false


func reset() -> void:
	super()
	radius = start_radius
	_wall.visible = false

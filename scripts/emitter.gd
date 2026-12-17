# Боковой излучатель: секунду показывает линию, секунду бьёт лучом.
# Механизм взламываемый: Глитч может его остановить.
extends Hazard
class_name Emitter

const COLOR := Color(1.0, 0.25, 0.55)

var length := 20.0
var width := 1.1
var _zone: HazardZone
var _beam: MeshInstance3D
var _eye_material: StandardMaterial3D


func _build() -> void:
	hazard_id = "emitter"
	warning_time = 1.0
	active_time = 1.0
	recovery_time = 0.5
	damage = 12.0
	active_sound = "laser"
	hackable = true

	_zone = HazardZone.rect(Vector2(width, length), COLOR)
	add_child(_zone)
	_zone.position = Vector3(0, 0.05, -length * 0.5 - 0.6)

	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 1.5, 1.0)
	body.mesh = box
	body.position.y = 0.75
	body.material_override = ArenaKit.toon(Color(0.36, 0.38, 0.5))
	add_child(body)
	# "Глаз" показывает состояние цветом и зелёной рамкой — его можно взломать.
	var eye := MeshInstance3D.new()
	var lens := CylinderMesh.new()
	lens.top_radius = 0.42
	lens.bottom_radius = 0.5
	lens.height = 0.4
	eye.mesh = lens
	eye.rotation.x = PI / 2.0
	eye.position = Vector3(0, 0.9, -0.55)
	_eye_material = StandardMaterial3D.new()
	_eye_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye.material_override = _eye_material
	add_child(eye)
	var mark := MeshInstance3D.new()
	var stripe := BoxMesh.new()
	stripe.size = Vector3(1.56, 0.16, 1.06)
	mark.mesh = stripe
	mark.position.y = 1.42
	mark.material_override = Fx.flat_material(Color(0.3, 1.0, 0.7))
	add_child(mark)

	_beam = MeshInstance3D.new()
	var ray := BoxMesh.new()
	ray.size = Vector3(width * 0.6, width * 0.6, length)
	_beam.mesh = ray
	_beam.position = Vector3(0, 0.9, -length * 0.5 - 0.6)
	_beam.material_override = Fx.flat_material(Color(1.0, 0.55, 0.8, 0.75))
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	add_child(_beam)


func _contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= width * 0.5 + 0.15 and local.z < -0.3 and local.z > -length - 1.0


func _on_tick(_delta: float) -> void:
	if state == State.WARNING:
		_zone.show_warning(progress())
	match state:
		State.DISABLED: _eye_material.albedo_color = Color(0.15, 0.15, 0.18)
		State.WARNING: _eye_material.albedo_color = COLOR if fmod(_time_left, 0.25) > 0.12 else Color.WHITE
		State.ACTIVE: _eye_material.albedo_color = Color.WHITE
		_: _eye_material.albedo_color = Color(0.5, 0.12, 0.3)


func _on_active() -> void:
	_zone.show_active()
	_beam.visible = true
	Fx.shake(0.1)


func _on_stop() -> void:
	_zone.visible = false
	_beam.visible = false

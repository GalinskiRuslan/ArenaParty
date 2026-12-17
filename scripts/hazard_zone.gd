# Картинка опасной зоны на полу. Считает её шейдер, а мы меняем его параметры.
extends MeshInstance3D
class_name HazardZone

var _material: ShaderMaterial


static func rect(size: Vector2, color: Color) -> HazardZone:
	return _create(size, color, false)


static func circle(radius: float, color: Color) -> HazardZone:
	return _create(Vector2(radius, radius) * 2.0, color, true)


static func _create(size: Vector2, color: Color, is_circle: bool) -> HazardZone:
	var zone := HazardZone.new()
	var plane := PlaneMesh.new()
	plane.size = size
	zone.mesh = plane
	zone._material = ShaderMaterial.new()
	zone._material.shader = preload("res://models/hazard_zone.gdshader")
	zone._material.set_shader_parameter("size", size)
	zone._material.set_shader_parameter("circle", is_circle)
	zone._material.set_shader_parameter("zone_color", color)
	zone.material_override = zone._material
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.visible = false
	return zone


func show_warning(progress: float) -> void:
	visible = true
	_material.set_shader_parameter("progress", progress)
	_material.set_shader_parameter("active", 0.0)


func show_active() -> void:
	visible = true
	_material.set_shader_parameter("progress", 1.0)
	_material.set_shader_parameter("active", 1.0)

# Конструктор арен: функции, которые строят стены, полы и цилиндры из простых фигур.
class_name ArenaKit


static func toon(color: Color, outline_width := 0.02) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Player.TOON_SHADER
	mat.set_shader_parameter("tint", Color(color, 1.0))
	var outline := ShaderMaterial.new()
	outline.shader = Player.OUTLINE_SHADER
	outline.set_shader_parameter("width", outline_width)
	mat.next_pass = outline
	return mat


# Коробка-стена с коллизией. Верх пола держим на высоте 0.
static func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	return _body(parent, pos, mesh, shape if solid else null, color)


static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, solid := true) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return _body(parent, pos, mesh, shape if solid else null, color)


static func _body(parent: Node3D, pos: Vector3, mesh: Mesh, shape: Shape3D, color: Color) -> Node3D:
	var node: Node3D = StaticBody3D.new() if shape else Node3D.new()
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = toon(color)
	node.add_child(visual)
	if shape:
		var collision := CollisionShape3D.new()
		collision.shape = shape
		node.add_child(collision)
	parent.add_child(node)
	node.position = pos
	return node


# Светящаяся деталь: не зависит от света.
static func glow(parent: Node3D, pos: Vector3, mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Fx.flat_material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = pos
	return node

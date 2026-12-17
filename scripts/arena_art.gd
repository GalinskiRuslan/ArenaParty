# Художник арен: материалы пола, воды и неба, камни, деревья, трубы, зрители.
# Всё собирается из простых фигур и шейдеров, без картинок.
class_name ArenaArt

const FLOOR_SHADER := preload("res://models/floor.gdshader")
const WATER_SHADER := preload("res://models/water.gdshader")
const VOID_SHADER := preload("res://models/void.gdshader")


# ---------------------------------------------------------------------------
#  Материалы
# ---------------------------------------------------------------------------
static func floor_material(a: Color, b: Color, style: int, scale := 1.0, glow := Color(0.2, 0.8, 1.0)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	mat.set_shader_parameter("color_a", a)
	mat.set_shader_parameter("color_b", b)
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("scale", scale)
	mat.set_shader_parameter("glow_color", glow)
	return mat


static func water_material(deep: Color, shallow: Color, shore := 0.0, box := Vector2.ZERO, speed := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("deep", deep)
	mat.set_shader_parameter("shallow", shallow)
	mat.set_shader_parameter("shore", shore)
	mat.set_shader_parameter("shore_box", box)
	mat.set_shader_parameter("speed", speed)
	return mat


static func void_material(a: Color, b: Color, stars := 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VOID_SHADER
	mat.set_shader_parameter("color_a", a)
	mat.set_shader_parameter("color_b", b)
	mat.set_shader_parameter("stars", stars)
	return mat


# Свечение, дымка и цветокоррекция — одна функция на все арены.
static func polish(env_node: WorldEnvironment, glow := 0.6, saturation := 1.12, fog := Color(0, 0, 0, 0)) -> void:
	# Окружение — общий ресурс, поэтому меняем свою копию.
	var env := env_node.environment.duplicate() as Environment
	env.glow_enabled = true
	env.glow_intensity = glow
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_saturation = saturation
	env.adjustment_contrast = 1.06
	if fog.a > 0.0:
		env.fog_enabled = true
		env.fog_light_color = Color(fog, 1.0)
		env.fog_density = 0.0
		env.fog_height = -2.0
		env.fog_height_density = fog.a
	env_node.environment = env


# ---------------------------------------------------------------------------
#  Фигуры
# ---------------------------------------------------------------------------
static func mesh(parent: Node3D, shape: Mesh, pos: Vector3, material: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = pos
	return node


static func disc(parent: Node3D, radius: float, material: Material, y := 0.01) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = 0.02
	shape.radial_segments = 64
	return mesh(parent, shape, Vector3(0, y, 0), material)


# Кольцевая ступень трибуны.
static func ring_step(parent: Node3D, inner: float, outer: float, y: float, color: Color) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = inner
	shape.outer_radius = outer
	shape.rings = 48
	shape.ring_segments = 4
	var node := mesh(parent, shape, Vector3(0, y - 0.4, 0), ArenaKit.toon(color, 0.0))
	node.scale.y = 0.9


static func cone(parent: Node3D, pos: Vector3, bottom: float, top: float, height: float, color: Color, sides := 6, outline := 0.02) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return mesh(parent, shape, pos + Vector3(0, height * 0.5, 0), ArenaKit.toon(color, outline))


static func ball(parent: Node3D, pos: Vector3, radius: float, color: Color, squash := 1.0) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0 * squash
	shape.radial_segments = 14
	shape.rings = 7
	return mesh(parent, shape, pos, ArenaKit.toon(color))


static func spectator(color: Color) -> Node3D:
	var node := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.26
	body.height = 0.85
	mesh(node, body, Vector3(0, 0.42, 0), ArenaKit.toon(color, 0.012), false)
	var head := SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	mesh(node, head, Vector3(0, 1.0, 0), ArenaKit.toon(Color(0.95, 0.8, 0.68), 0.012), false)
	return node


static func torch(parent: Node3D, pos: Vector3, color := Color(1.0, 0.6, 0.2)) -> void:
	cone(parent, pos, 0.12, 0.22, 0.35, Color(0.25, 0.2, 0.2), 8)
	var fire := CPUParticles3D.new()
	fire.amount = 14
	fire.lifetime = 0.6
	fire.direction = Vector3.UP
	fire.spread = 14.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.initial_velocity_min = 0.8
	fire.initial_velocity_max = 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	fire.scale_amount_curve = shrink
	var flame := SphereMesh.new()
	flame.radius = 0.16
	flame.height = 0.32
	flame.radial_segments = 8
	flame.rings = 4
	fire.mesh = flame
	fire.material_override = Fx.glow_material(color, 2.2)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fire)
	fire.position = pos + Vector3(0, 0.4, 0)
	lamp(parent, pos + Vector3(0, 0.9, 0), color, 5.0, 1.4)


static func lamp(parent: Node3D, pos: Vector3, color: Color, distance := 6.0, energy := 1.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = distance
	light.light_energy = energy
	parent.add_child(light)
	light.position = pos
	return light


static func rock(parent: Node3D, pos: Vector3, size: float, color: Color) -> void:
	var node := cone(parent, pos, size, size * 0.6, size * 1.1, color, 6)
	node.rotation = Vector3(randf_range(-0.2, 0.2), randf() * TAU, randf_range(-0.2, 0.2))


static func palm(parent: Node3D, pos: Vector3, height: float) -> void:
	var top := pos
	var lean := Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))
	for i in 4:
		cone(parent, top, 0.26 - i * 0.03, 0.22 - i * 0.03, height / 4.0 + 0.05, Color(0.62, 0.44, 0.28), 8)
		top += Vector3(0, height / 4.0, 0) + lean
	for i in 7:
		var leaf := BoxMesh.new()
		leaf.size = Vector3(0.45, 0.06, 1.7)
		var node := mesh(parent, leaf, top, ArenaKit.toon(Color(0.25, 0.65, 0.3) if i % 2 else Color(0.32, 0.74, 0.35)))
		node.rotation = Vector3(-0.45, TAU * i / 7.0, 0)
		node.position += node.basis.z * -0.8
		node.position.y -= 0.1
	for i in 3:
		ball(parent, top + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 0.22 - Vector3(0, 0.15, 0), 0.16, Color(0.45, 0.28, 0.16))


static func crystal(parent: Node3D, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var shape := PrismMesh.new()
	shape.size = Vector3(size * 0.6, size * 1.6, size * 0.6)
	var node := mesh(parent, shape, pos, Fx.glow_material(color, 1.1), false)
	node.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	return node


static func pipe(parent: Node3D, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = from.distance_to(to)
	shape.radial_segments = 12
	var node := mesh(parent, shape, (from + to) * 0.5, ArenaKit.toon(color))
	var axis := (to - from).normalized()
	node.quaternion = Quaternion(Vector3.UP, axis) if absf(axis.y) < 0.999 else Quaternion.IDENTITY


# Шестерня: диск и зубцы. Крутить её можно, поворачивая вернувшийся узел.
static func gear(parent: Node3D, pos: Vector3, radius: float, color: Color) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	var wheel := CylinderMesh.new()
	wheel.top_radius = radius
	wheel.bottom_radius = radius
	wheel.height = 0.3
	mesh(node, wheel, Vector3.ZERO, ArenaKit.toon(color))
	var hub := CylinderMesh.new()
	hub.top_radius = radius * 0.3
	hub.bottom_radius = radius * 0.3
	hub.height = 0.5
	mesh(node, hub, Vector3.ZERO, ArenaKit.toon(color.darkened(0.4)))
	for i in 10:
		var tooth := BoxMesh.new()
		tooth.size = Vector3(radius * 0.3, 0.3, radius * 0.3)
		var part := mesh(node, tooth, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 10.0) * radius * 1.08, ArenaKit.toon(color))
		part.rotation.y = TAU * i / 10.0
	return node


static func smoke(parent: Node3D, pos: Vector3, color: Color, amount := 12) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.6
	p.preprocess = 2.6
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.2, 0.5, 0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(0.5, 1))
	grow.add_point(Vector2(1, 0))
	p.scale_amount_curve = grow
	var puff := SphereMesh.new()
	puff.radius = 0.35
	puff.height = 0.7
	puff.radial_segments = 8
	puff.rings = 4
	p.mesh = puff
	p.material_override = Fx.flat_material(color)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos


# Пылинки, снег, искры в воздухе над ареной.
static func motes(parent: Node3D, color: Color, box: Vector3, amount := 60, drift := Vector3(0.3, 0.2, 0)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = drift.normalized()
	p.spread = 40.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = drift.length() * 0.5
	p.initial_velocity_max = drift.length() * 1.5
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.5, 1))
	fade.add_point(Vector2(1, 0))
	p.scale_amount_curve = fade
	var dot := SphereMesh.new()
	dot.radius = 0.05
	dot.height = 0.1
	dot.radial_segments = 6
	dot.rings = 3
	p.mesh = dot
	p.material_override = Fx.glow_material(color, 1.4)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = Vector3(0, box.y, 0)
	return p

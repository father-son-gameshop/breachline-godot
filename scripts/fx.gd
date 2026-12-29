class_name Fx
extends RefCounted
## Small visual effects: tracers, bullet marks, dust, blasts. Everything frees itself.

static var _marks: Array = []
static var _tracer_mat: StandardMaterial3D
static var _mark_mat: StandardMaterial3D


static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.85, 0.5)
	var dist := from.distance_to(to)
	if dist < 0.5:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, dist)
	m.mesh = box
	m.material_override = _tracer_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = (from + to) * 0.5
	m.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	parent.get_tree().create_timer(0.05).timeout.connect(m.queue_free)


static func bullet_mark(parent: Node, pos: Vector3, normal: Vector3) -> void:
	if _mark_mat == null:
		_mark_mat = StandardMaterial3D.new()
		_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_mat.albedo_color = Color(0.05, 0.04, 0.03, 0.6)
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	m.mesh = q
	m.material_override = _mark_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = pos + normal * 0.012
	m.look_at(pos - normal, Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT)
	_marks.append(m)
	if _marks.size() > 60:
		var old: Variant = _marks.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## A puff of dust (or blood) where a bullet lands.
static func puff(parent: Node, pos: Vector3, normal: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.55
	p.explosiveness = 1.0
	p.direction = normal
	p.spread = 45.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -3.0, 0)
	var s := SphereMesh.new()
	s.radius = 0.04
	s.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.material = mat
	p.mesh = s
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Frag blast: flash, fireball, and a dust cloud that lingers.
static func blast(parent: Node, pos: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 10.0
	light.omni_range = 16.0
	parent.add_child(light)
	light.global_position = pos + Vector3(0, 0.5, 0)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.25)
	tw.tween_callback(light.queue_free)
	_burst(parent, pos, 40, 0.5, 9.0, Color(1.0, 0.55, 0.15), 0.18, Vector3(0, 1, 0))
	_burst(parent, pos, 60, 2.8, 4.0, Color(0.75, 0.65, 0.5, 0.8), 0.45, Vector3(0, 2, 0))
	_burst(parent, pos, 25, 1.0, 10.0, Color(0.35, 0.3, 0.25), 0.07, Vector3(0, -12, 0))


static func _burst(parent: Node, pos: Vector3, amount: int, life: float, speed: float, color: Color, size: float, gravity: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.damping_min = 2.0
	p.damping_max = 4.0
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.material = mat
	p.mesh = s
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	parent.add_child(p)
	p.global_position = pos + Vector3(0, 0.3, 0)
	p.emitting = true
	parent.get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)

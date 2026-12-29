class_name SoldierView
extends Node3D
## The look of one soldier (placeholder low-poly): body, legs that swing, a gun of the held class. Reads an Actor.

var actor: Actor
var _model: Node3D
var _legs: Array[Node3D] = []
var _gun_holder: Node3D
var _gun_id := ""
var _gait := 0.0
var _prev_pos := Vector3.ZERO
var _materials: Array[StandardMaterial3D] = []
var _hit_flash := 0.0


func setup(a: Actor) -> void:
	actor = a
	_model = Node3D.new()
	add_child(_model)
	var friendly := a.team == "A"
	var cloth := Color(0.27, 0.32, 0.38) if friendly else Color(0.30, 0.33, 0.27)
	var vest := Color(0.16, 0.22, 0.32) if friendly else Color(0.13, 0.14, 0.12)
	var band := Color(0.25, 0.5, 0.95) if friendly else Color(0.85, 0.25, 0.18)
	var skin := Color(0.72, 0.52, 0.4)
	_caps(_model, 0.24, 0.72, Vector3(0, 1.2, 0), cloth, Vector3(1.0, 1.0, 0.72))
	_caps(_model, 0.26, 0.46, Vector3(0, 1.28, 0), vest, Vector3(1.0, 1.0, 0.8))
	_caps(_model, 0.065, 0.14, Vector3(-0.31, 1.4, 0), band)                                   # team band on the left arm
	for x in [-0.12, 0.12]:
		var leg := Node3D.new()
		leg.position = Vector3(x, 0.88, 0)
		_model.add_child(leg)
		_caps(leg, 0.1, 0.9, Vector3(0, -0.44, 0), cloth.darkened(0.2))
		_legs.append(leg)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.material = _mat(skin)
	head.mesh = sm
	head.position = Vector3(0, 1.66, 0)
	_model.add_child(head)
	var helmet := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.2
	hs.material = _mat(vest.lightened(0.1))
	helmet.mesh = hs
	helmet.position = Vector3(0, 1.72, 0)
	_model.add_child(helmet)
	_caps(_model, 0.055, 0.46, Vector3(-0.3, 1.2, -0.15), cloth)
	_caps(_model, 0.055, 0.34, Vector3(0.26, 1.3, -0.22), cloth)
	_gun_holder = Node3D.new()
	_gun_holder.position = Vector3(0.08, 1.2, -0.25)
	_model.add_child(_gun_holder)
	_prev_pos = a.pos


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	_materials.append(m)
	return m


func _caps(parent: Node3D, radius: float, height: float, pos: Vector3, c: Color, scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = _mat(c)
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


func flash() -> void:
	_hit_flash = 0.12


## Called every rendered frame with the interpolated position.
func refresh(pos: Vector3, delta: float) -> void:
	var a := actor
	position = pos
	# the gun in hand
	if a.weapon != _gun_id:
		_gun_id = a.weapon
		for c in _gun_holder.get_children():
			c.queue_free()
		if _gun_id != "":
			var m := GunModel.build(Tuning.GUN_CLASS[_gun_id], _gun_id)
			m.scale = Vector3.ONE * 0.85
			_gun_holder.add_child(m)
	if a.alive:
		rotation.y = a.yaw
		var flat := Vector2(pos.x - _prev_pos.x, pos.z - _prev_pos.z).length() / maxf(delta, 0.0001)
		if flat > 0.3 and a.grounded:
			_gait += flat * delta * 2.6
			_legs[0].rotation.x = sin(_gait) * 0.6
			_legs[1].rotation.x = -sin(_gait) * 0.6
		else:
			_legs[0].rotation.x = lerpf(_legs[0].rotation.x, 0.0, minf(1.0, 12.0 * delta))
			_legs[1].rotation.x = lerpf(_legs[1].rotation.x, 0.0, minf(1.0, 12.0 * delta))
		var crouch := a.stance == "crouch" or a.stance == "slide"
		_model.scale.y = lerpf(_model.scale.y, 0.72 if crouch else 1.0, minf(1.0, 14.0 * delta))
		_model.rotation.x = lerpf(_model.rotation.x, 0.0, minf(1.0, 10.0 * delta))
		_model.position.y = 0.0
		visible = true
		_gun_holder.rotation.x = a.aim_pitch * 0.6
	else:
		# falls back over DEATH.fall, stays DEATH.body seconds in all, fades in the last DEATH.fade
		_model.rotation.x = lerpf(_model.rotation.x, -PI * 0.5, minf(1.0, delta / Tuning.DEATH.fall * 3.0))
		_model.position.y = lerpf(_model.position.y, 0.12, minf(1.0, 10.0 * delta))
	_prev_pos = pos
	if _hit_flash > 0.0:
		_hit_flash -= delta
		for m in _materials:
			m.emission_enabled = true
			m.emission = Color(0.8, 0.1, 0.05)
			m.emission_energy_multiplier = _hit_flash * 5.0
	elif not _materials.is_empty() and _materials[0].emission_enabled:
		for m in _materials:
			m.emission_enabled = false

class_name GunModel
extends RefCounted
## Low-poly gun models by class, built from boxes and cylinders. They point along -Z; `muzzle` is the child named "Muzzle".

const METAL := Color(0.15, 0.16, 0.17)
const DARK := Color(0.09, 0.09, 0.1)
const WOOD := Color(0.45, 0.3, 0.17)
const OLIVE := Color(0.27, 0.32, 0.2)


static func _mat(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rough: float = 0.5, metal: float = 0.0, rot_x: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color, rough, metal)
	mi.position = pos
	mi.rotation.x = rot_x
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _tube(parent: Node3D, radius: float, length: float, pos: Vector3, color: Color, metal: float = 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = _mat(color, 0.4, metal)
	mi.rotation.x = PI * 0.5
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Real length in metres by gun class (the models come in all sorts of scales).
const LENGTH := {"pistol": 0.2, "smg": 0.5, "rifle": 0.86, "marksman": 0.95, "sniper": 1.2, "shotgun": 0.95, "lmg": 1.0, "launcher": 0.95}


## Vertex bounds and centroid of a model in its own space (skinned or not).
static func _measure(inst: Node3D) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var sum := Vector3.ZERO
	var count := 0
	var pts := PackedVector3Array()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != inst and n != null:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var m := (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var verts: PackedVector3Array = m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p := xf * v
				lo = lo.min(p)
				hi = hi.max(p)
				sum += p
				count += 1
				pts.append(p)
	return {"aabb": AABB(lo, hi - lo), "centroid": sum / maxf(count, 1), "points": pts}


## +1 when the stock end (the taller, heavier end) of the long axis is at its high side, -1 when at its low side.
static func _stock_side(st: Dictionary, axis: int) -> int:
	var box: AABB = st.aabb
	var a0: float = box.position[axis]
	var len: float = box.size[axis]
	var lo_min := INF
	var lo_max := -INF
	var hi_min := INF
	var hi_max := -INF
	for p in st.points:
		var t: float = (p[axis] - a0) / maxf(len, 0.0001)
		if t < 0.3:
			lo_min = minf(lo_min, p.y)
			lo_max = maxf(lo_max, p.y)
		elif t > 0.7:
			hi_min = minf(hi_min, p.y)
			hi_max = maxf(hi_max, p.y)
	return 1 if (hi_max - hi_min) > (lo_max - lo_min) else -1


## A normalised gun from a CC0 model: real length, long axis along -Z with the muzzle toward -Z, grip near the origin.
## Models whose wire stock fools the shape test: their direction is flipped by hand.
const FLIP := ["hornet", "wren"]   # models whose stock/muzzle ends the automatic test gets backwards (checked in tools/gun_row.gd)


static func _from_model(path: String, gun_class: String, gun_id: String = "") -> Node3D:
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var st := _measure(inst)
	var box: AABB = st.aabb
	var c: Vector3 = st.centroid
	var mid := box.get_center()
	var axis := box.get_longest_axis_index()
	var rot_y := 0.0
	var stock := _stock_side(st, axis)
	if FLIP.has(gun_id):
		stock = -stock
	if axis == 0:
		rot_y = PI * 0.5 if stock < 0 else -PI * 0.5          # stock behind (+Z), muzzle toward -Z
	elif axis == 2:
		rot_y = 0.0 if stock > 0 else PI
	var length: float = LENGTH.get(gun_class, 0.8)
	var k := length / maxf(box.size[axis], 0.0001)
	var wrap := Node3D.new()
	wrap.add_child(inst)
	var roll := 0.0
	if axis == 2 and box.size.y < box.size.x * 0.5:
		roll = PI * 0.5                                        # modelled lying on its side
		mid = Vector3(mid.y, -mid.x, mid.z)
	inst.rotation = Vector3(0, rot_y, roll)
	inst.scale = Vector3.ONE * k
	inst.position = -(Basis.from_euler(Vector3(0, rot_y, 0)) * (mid * k)) + Vector3(0, 0, -length * 0.3)
	var mz := Node3D.new()
	mz.name = "Muzzle"
	mz.position = Vector3(0, box.size.y * k * 0.15, -length * 0.8)
	wrap.add_child(mz)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return wrap


## The real grenade models ("frag" or "smoke"), sized in metres.
static func grenade(kind: String) -> Node3D:
	var path := "res://assets/models/grenade_%s.glb" % kind
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	var st := _measure(inst)
	var box: AABB = st.aabb
	var h := 0.2 if kind == "frag" else 0.2
	var k := h / maxf(box.size.y, 0.0001)
	var wrap := Node3D.new()
	wrap.add_child(inst)
	inst.scale = Vector3.ONE * k
	inst.position = -box.get_center() * k
	if kind == "smoke":
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.55, 0.57, 0.6)
			m.metallic = 0.5
			m.roughness = 0.5
			(mi as MeshInstance3D).material_override = m
	return wrap


static func build(gun_class: String, gun_id: String = "") -> Node3D:
	var path := "res://assets/models/gun_%s.glb" % gun_id
	if gun_id != "" and ResourceLoader.exists(path):
		return _from_model(path, gun_class, gun_id)
	return _boxes(gun_class, gun_id)


static func _boxes(gun_class: String, gun_id: String) -> Node3D:
	var g := Node3D.new()
	var muzzle_z := -0.68
	match gun_class:
		"pistol":
			_box(g, Vector3(0.04, 0.05, 0.22), Vector3(0, 0.02, -0.1), METAL, 0.35, 0.7)         # slide
			_box(g, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.04, -0.02), DARK, 0.6, 0.1, 0.25)    # grip
			_box(g, Vector3(0.03, 0.03, 0.1), Vector3(0, -0.015, -0.14), DARK)                    # frame
			muzzle_z = -0.22
			if gun_id == "deagle":
				_box(g, Vector3(0.045, 0.06, 0.26), Vector3(0, 0.02, -0.12), Color(0.55, 0.55, 0.57), 0.3, 0.8)
				muzzle_z = -0.26
		"smg":
			_box(g, Vector3(0.05, 0.075, 0.36), Vector3(0, 0, -0.06), METAL, 0.4, 0.6)
			_box(g, Vector3(0.025, 0.025, 0.18), Vector3(0, 0.01, -0.34), METAL, 0.35, 0.7)
			_box(g, Vector3(0.035, 0.16, 0.05), Vector3(0, -0.11, -0.06), DARK)
			_box(g, Vector3(0.04, 0.08, 0.05), Vector3(0, -0.07, 0.07), DARK, 0.6, 0.1, 0.25)
			_box(g, Vector3(0.04, 0.05, 0.12), Vector3(0, -0.01, 0.2), DARK)
			muzzle_z = -0.44
		"shotgun":
			_box(g, Vector3(0.05, 0.07, 0.3), Vector3(0, 0, -0.02), METAL, 0.4, 0.6)
			_tube(g, 0.016, 0.55, Vector3(0, 0.02, -0.4), METAL)
			_tube(g, 0.02, 0.3, Vector3(0, -0.02, -0.34), WOOD, 0.0)                               # pump
			_box(g, Vector3(0.05, 0.1, 0.24), Vector3(0, -0.04, 0.28), WOOD, 0.8)
			muzzle_z = -0.69
		"sniper":
			_box(g, Vector3(0.05, 0.08, 0.5), Vector3(0, 0, -0.05), DARK, 0.5, 0.4)
			_tube(g, 0.014, 0.55, Vector3(0, 0.015, -0.62), METAL)
			_tube(g, 0.032, 0.3, Vector3(0, 0.085, -0.08), DARK, 0.3)                              # scope
			_box(g, Vector3(0.045, 0.1, 0.28), Vector3(0, -0.035, 0.36), DARK, 0.7)
			_box(g, Vector3(0.035, 0.1, 0.05), Vector3(0, -0.1, -0.02), DARK)
			muzzle_z = -0.9
		"marksman":
			_box(g, Vector3(0.05, 0.08, 0.46), Vector3(0, 0, -0.05), METAL, 0.4, 0.6)
			_tube(g, 0.014, 0.4, Vector3(0, 0.015, -0.5), METAL)
			_tube(g, 0.026, 0.2, Vector3(0, 0.075, -0.06), DARK, 0.3)
			_box(g, Vector3(0.035, 0.12, 0.05), Vector3(0, -0.1, -0.06), DARK)
			_box(g, Vector3(0.045, 0.09, 0.22), Vector3(0, -0.03, 0.3), WOOD, 0.8)
			muzzle_z = -0.72
		"lmg":
			_box(g, Vector3(0.06, 0.09, 0.5), Vector3(0, 0, -0.1), METAL, 0.4, 0.6)
			_tube(g, 0.02, 0.4, Vector3(0, 0.015, -0.55), METAL)
			_box(g, Vector3(0.09, 0.11, 0.12), Vector3(0, -0.11, -0.08), OLIVE, 0.6, 0.2)           # box magazine
			_box(g, Vector3(0.05, 0.09, 0.24), Vector3(0, -0.02, 0.3), DARK, 0.7)
			_box(g, Vector3(0.015, 0.1, 0.015), Vector3(0.03, -0.07, -0.5), METAL, 0.5, 0.5, 0.4)  # bipod
			muzzle_z = -0.75
		"launcher":
			_tube(g, 0.065, 0.95, Vector3(0, 0, -0.2), OLIVE, 0.2)
			_tube(g, 0.08, 0.08, Vector3(0, 0, -0.68), DARK, 0.4)
			_box(g, Vector3(0.04, 0.12, 0.05), Vector3(0, -0.1, -0.1), DARK, 0.6, 0.1, 0.2)
			_box(g, Vector3(0.03, 0.05, 0.14), Vector3(0, 0.09, -0.15), DARK)                       # sight
			muzzle_z = -0.72
		_:   # rifle
			_box(g, Vector3(0.055, 0.08, 0.5), Vector3(0, 0, -0.1), METAL, 0.4, 0.6)
			_tube(g, 0.014, 0.3, Vector3(0, 0.015, -0.53), METAL)
			_box(g, Vector3(0.058, 0.06, 0.24), Vector3(0, -0.005, -0.35), DARK if gun_id == "aug" else WOOD, 0.8)
			_box(g, Vector3(0.04, 0.15, 0.07), Vector3(0, -0.11, -0.12), DARK, 0.5, 0.5, 0.2)       # magazine
			_box(g, Vector3(0.05, 0.1, 0.22), Vector3(0, -0.03, 0.26), WOOD if gun_id != "aug" else DARK, 0.8)
			_box(g, Vector3(0.02, 0.03, 0.02), Vector3(0, 0.055, -0.55), METAL)
	var m := Node3D.new()
	m.name = "Muzzle"
	m.position = Vector3(0, 0.015, muzzle_z)
	g.add_child(m)
	return g

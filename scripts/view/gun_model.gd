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


static func build(gun_class: String, gun_id: String = "") -> Node3D:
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

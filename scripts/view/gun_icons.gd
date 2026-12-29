class_name GunIcons
extends RefCounted
## HUD gun icons rendered once from the 3D models themselves (flat white side silhouettes), so the UI matches the weapons.

const SIZE := Vector2i(384, 144)
static var tex: Dictionary = {}          # gun id (and "frag", "smoke") -> ImageTexture


static func _flat(n: Node) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color.WHITE
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


## Renders every icon; await it once at start-up (it waits for one drawn frame).
static func prerender(host: Node) -> void:
	var jobs: Array = []
	var ids: Array = Tuning.GUNS.keys() + ["frag", "smoke"]
	for id in ids:
		var vp := SubViewport.new()
		vp.size = SIZE
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var model: Node3D
		var centre := Vector3.ZERO
		var width := 0.3
		if id == "frag" or id == "smoke":
			model = GunModel.grenade(id)
			width = 0.34
		else:
			model = GunModel.build(Tuning.GUN_CLASS[id], id)
			var st := GunModel._measure(model)
			var box: AABB = st.aabb
			centre = box.get_center()
			width = maxf(box.size.x, maxf(box.size.z, box.size.y * float(SIZE.x) / SIZE.y)) * 1.12
		_flat(model)
		vp.add_child(model)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = width
		vp.add_child(cam)
		cam.look_at_from_position(centre + Vector3(3.0, 0, 0), centre)
		host.add_child(vp)
		jobs.append([id, vp])
	await RenderingServer.frame_post_draw
	for j in jobs:
		var vp: SubViewport = j[1]
		tex[j[0]] = ImageTexture.create_from_image(vp.get_texture().get_image())
		vp.queue_free()

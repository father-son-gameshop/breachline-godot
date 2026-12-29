extends SceneTree
## Run: godot --headless --path . --script tools/inspect_models.gd
## Prints the size, orientation and animations of every model in assets/models/.

func _aabb(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		acc[0] = box if acc[0] == null else (acc[0] as AABB).merge(box)
	for c in n.get_children():
		_aabb(c, acc)


func _initialize() -> void:
	await process_frame
	var dir := DirAccess.open("res://assets/models")
	for f in dir.get_files():
		if not f.ends_with(".glb"):
			continue
		var ps: PackedScene = load("res://assets/models/" + f)
		var inst := ps.instantiate()
		root.add_child(inst)
		var acc: Array = [null]
		_aabb(inst, acc)
		var box: AABB = acc[0]
		var anims := PackedStringArray()
		for n in inst.find_children("*", "AnimationPlayer", true, false):
			for a in (n as AnimationPlayer).get_animation_list():
				anims.append(a)
		var skel := inst.find_children("*", "Skeleton3D", true, false)
		print("%s  size=(%.2f, %.2f, %.2f) centre=(%.2f, %.2f, %.2f)  skeleton=%d  anims=%s" % [f, box.size.x, box.size.y, box.size.z, box.get_center().x, box.get_center().y, box.get_center().z, skel.size(), ",".join(anims)])
		inst.queue_free()
	quit()

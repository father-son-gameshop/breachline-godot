extends SceneTree
## Run: godot --headless --path . --script tools/mixamo_dump.gd -- "<dir with the Mixamo FBX files>"
## Prints the character's materials and bones, and the track names of one animation.


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var s: Node = _load(dir + "/Ch15_nonPBR.fbx")
	var skel: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var names: PackedStringArray = []
	for i in skel.get_bone_count():
		names.append(skel.get_bone_name(i))
	print("BONES ", ", ".join(names))
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	print("mesh scale=", mi.scale, " skel scale=", skel.scale, " root scale=", s.scale)
	for i in mi.mesh.get_surface_count():
		var m: Material = mi.mesh.surface_get_material(i)
		var line := "SURFACE %d %s %s" % [i, m.resource_name, m.get_class()]
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			line += " albedo=%s tex=%s normal=%s rough=%s metal=%s transp=%d" % [sm.albedo_color, _t(sm.albedo_texture), _t(sm.normal_texture), _t(sm.roughness_texture), _t(sm.metallic_texture), sm.transparency]
		print(line)
	var a: Node = _load(dir + "/Rifle Idle.fbx")
	var ap: AnimationPlayer = a.find_children("*", "AnimationPlayer", true, false)[0]
	var an := ap.get_animation("mixamo_com")
	for t in 5:
		print("TRACK ", an.track_get_path(t), " type=", an.track_get_type(t))
	print("ap root=", ap.root_node, " ap parent=", ap.get_parent().name)
	quit()


func _t(t: Texture2D) -> String:
	return "-" if t == null else str(t.get_size())


func _load(path: String) -> Node:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	doc.append_from_file(path, state)
	return doc.generate_scene(state)

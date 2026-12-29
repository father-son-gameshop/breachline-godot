extends SceneTree
## Run: godot --headless --path . --script tools/scn_textures.gd -- res://assets/models/soldier_mixamo.scn
## Lists every texture slot that is set on the scene's materials, with its size and where it comes from.


func _initialize() -> void:
	var inst: Node = (load(OS.get_cmdline_user_args()[0]) as PackedScene).instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		print("mesh ", m.get_class(), " surfaces=", m.get_surface_count(), " path='", m.resource_path, "'")
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			for p in mat.get_property_list():
				var v: Variant = mat.get(p.name)
				if v is Texture2D:
					print("  surf %d %s -> %s %s path='%s'" % [i, p.name, (v as Texture2D).get_class(), (v as Texture2D).get_size(), (v as Texture2D).resource_path])
	quit()

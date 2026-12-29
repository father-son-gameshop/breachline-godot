extends SceneTree
## Run: godot --headless --path . --script tools/inspect_soldier.gd  -> prints bones, mesh surfaces and materials of the soldier model.

func _initialize() -> void:
	await process_frame
	var inst: Node = (load("res://assets/models/soldier_swat.glb") as PackedScene).instantiate()
	root.add_child(inst)
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		var names := PackedStringArray()
		for i in s.get_bone_count():
			names.append(s.get_bone_name(i))
		print("BONES ", ",".join(names))
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			var col := Color.WHITE
			if mat is BaseMaterial3D:
				col = (mat as BaseMaterial3D).albedo_color
			print("MESH ", m.name, " surface ", i, " material ", mat.resource_name if mat else "-", " colour ", col)
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["CharacterArmature|Idle_Gun_Pointing", "CharacterArmature|Run", "CharacterArmature|Walk", "CharacterArmature|Death"]:
		print("ANIM ", a, " length ", ap.get_animation(a).length, " loop ", ap.get_animation(a).loop_mode)
	quit()

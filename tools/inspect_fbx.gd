extends SceneTree
## Run: godot --headless --path . --script tools/inspect_fbx.gd -- "<path to .fbx>"
## Loads an FBX at run time (no import) and prints its bones, animations, meshes and textures.


func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var doc := FBXDocument.new()
	var state := FBXState.new()
	var err := doc.append_from_file(path, state)
	print("load err=", err)
	if err != OK:
		quit(1)
		return
	var scene: Node = doc.generate_scene(state)
	_walk(scene, 0)
	for n in scene.find_children("*", "AnimationPlayer", true, false):
		var ap := n as AnimationPlayer
		for a in ap.get_animation_list():
			var an := ap.get_animation(a)
			print("ANIM ", a, " len=", an.length, " tracks=", an.get_track_count())
	print("textures in state: ", state.get_images().size())
	for img in state.get_images():
		if img is Texture2D:
			print("  image ", (img as Texture2D).get_size())
	quit()


func _walk(n: Node, depth: int) -> void:
	var line := "  ".repeat(depth) + n.name + " [" + n.get_class() + "]"
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m := (n as MeshInstance3D).mesh
		line += " verts=" + str(m.get_faces().size() / 3 * 3) + " aabb=" + str(m.get_aabb().size)
	if n is Skeleton3D:
		line += " bones=" + str((n as Skeleton3D).get_bone_count())
	print(line)
	if depth < 4:
		for c in n.get_children():
			_walk(c, depth + 1)

extends SceneTree
## Turns the Mixamo downloads (outside the project, ~330 MB) into small game files.
##   godot --headless --path . --script tools/build_mixamo.gd -- textures "<dir with the FBX files>"
##   godot --headless --path . --import
##   godot --headless --path . --script tools/build_mixamo.gd -- scene "<dir with the FBX files>"
## textures: shrinks the four 4096 px maps to 1024 px PNGs in assets/textures/soldier/.
## scene:    saves assets/models/soldier_mixamo.scn (mesh + skeleton, no animations) and
##           assets/models/soldier_anims.res (one AnimationLibrary from the 12 animation files (aimed idle, walk, run, run left/right; low-ready back-walk; crouch; fire; reload; jump; death)).
## Credits: assets/models/CREDITS.md (Mixamo, free for games under Adobe's terms).

const TEX_DIR := "res://assets/textures/soldier/"
const SIZE := 1024

# library name -> [file, loops]
const ANIMS := {
	"idle": ["Rifle Aiming Idle.fbx", true],
	"walk": ["Walk Forward.fbx", true],
	"run": ["Rifle Run.fbx", true],
	"strafe_r": ["Run Right.fbx", true],
	"strafe_l": ["Run Left.fbx", true],
	"back": ["Backwards Rifle Walk.fbx", true],
	"crouch_idle": ["Rifle Kneel Idle.fbx", true],
	"crouch_walk": ["Rifle Crouch Walk.fbx", true],
	"fire": ["Firing Rifle.fbx", true],
	"reload": ["Reloading.fbx", false],
	"jump": ["Rifle Jump.fbx", false],
	"death": ["Rifle Death.fbx", false],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[1]
	if args[0] == "textures":
		_textures(dir)
	else:
		_scene(dir)
	quit()


func _load(path: String) -> Node:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	var err := doc.append_from_file(path, state)
	assert(err == OK, "cannot load " + path)
	return doc.generate_scene(state)


func _small(t: Texture2D) -> Image:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return img


func _textures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(TEX_DIR)
	var s := _load(dir + "/Ch15_nonPBR.fbx")
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
		_small(m.albedo_texture).save_png(TEX_DIR + m.resource_name + "_albedo.png")
		_small(m.normal_texture).save_png(TEX_DIR + m.resource_name + "_normal.png")
		print("saved textures for ", m.resource_name)


func _scene(dir: String) -> void:
	var s := _load(dir + "/Ch15_nonPBR.fbx")
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
		m.albedo_color = Color.WHITE
		m.albedo_texture = load(TEX_DIR + m.resource_name + "_albedo.png")
		m.normal_texture = load(TEX_DIR + m.resource_name + "_normal.png")
		m.roughness = 0.85
		m.metallic = 0.0
		m.emission_enabled = false
		m.emission_texture = null   # the FBX carries a 4096 px glow map (50 MB) the game does not use
	for ap in s.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()
	s.name = "SoldierMixamo"
	_own(s, s)
	var packed := PackedScene.new()
	packed.pack(s)
	print("save scene: ", ResourceSaver.save(packed, "res://assets/models/soldier_mixamo.scn"))
	var lib := AnimationLibrary.new()
	for key in ANIMS:
		var a := _load(dir + "/" + ANIMS[key][0])
		var ap: AnimationPlayer = a.find_children("*", "AnimationPlayer", true, false)[0]
		var an: Animation = ap.get_animation("mixamo_com").duplicate()
		an.loop_mode = Animation.LOOP_LINEAR if ANIMS[key][1] else Animation.LOOP_NONE
		if key != "death" and key != "jump":
			_pin_hips(an)
		lib.add_animation(key, an)
		print("anim ", key, " ", snappedf(an.length, 0.01), " s")
	print("save library: ", ResourceSaver.save(lib, "res://assets/models/soldier_anims.res"))
	_arms(dir, false, "res://assets/models/arms_mixamo.scn")
	_arms(dir, true, "res://assets/models/arms_right_mixamo.scn")   # pistols are held in one hand


## First-person arms: the same skinned character with only the triangles that belong to the shoulders, arms,
## forearms and hands (so no head, body or legs show from inside), saved as assets/models/arms_mixamo.scn.
func _arms(dir: String, right_only: bool, out_path: String) -> void:
	var s := _load(dir + "/Ch15_nonPBR.fbx")
	var skel: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	var skin := mi.skin
	var arm_bind := {}   # mesh bone index -> true
	for b in skin.get_bind_count():
		var n: String = skin.get_bind_name(b)
		if n == "":
			n = skel.get_bone_name(skin.get_bind_bone(b))
		if (n.contains("Shoulder") or n.contains("Arm") or n.contains("Hand")) and (not right_only or n.contains("Right")):
			arm_bind[b] = true
	var src := mi.mesh as ArrayMesh
	var out := ArrayMesh.new()
	for i in src.get_surface_count():
		var arrays := src.surface_get_arrays(i)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var per := bones.size() / verts.size()
		var arm_w := PackedFloat32Array()
		arm_w.resize(verts.size())
		for v in verts.size():
			for k in per:
				if arm_bind.has(bones[v * per + k]):
					arm_w[v] += weights[v * per + k]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if arm_w[idx[t]] > 0.6 and arm_w[idx[t + 1]] > 0.6 and arm_w[idx[t + 2]] > 0.6:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		arrays[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := src.surface_get_material(i) as StandardMaterial3D
		m.albedo_color = Color.WHITE
		m.albedo_texture = load(TEX_DIR + m.resource_name + "_albedo.png")
		m.normal_texture = load(TEX_DIR + m.resource_name + "_normal.png")
		m.roughness = 0.85
		m.metallic = 0.0
		m.emission_enabled = false
		m.emission_texture = null
		out.surface_set_material(i, m)
		print("arms surface ", i, ": ", keep.size() / 3, " of ", idx.size() / 3, " triangles")
	mi.mesh = out
	for ap in s.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()
	s.name = "ArmsMixamo"
	_own(s, s)
	var packed := PackedScene.new()
	packed.pack(s)
	print("save arms: ", ResourceSaver.save(packed, out_path))


## Mixamo walks the hips through space; the game moves the soldier itself, so keep only the up-and-down bob.
func _pin_hips(an: Animation) -> void:
	for t in an.get_track_count():
		if an.track_get_type(t) == Animation.TYPE_POSITION_3D and String(an.track_get_path(t)).ends_with("mixamorig_Hips"):
			var first: Vector3 = an.track_get_key_value(t, 0)
			for k in an.track_get_key_count(t):
				var v: Vector3 = an.track_get_key_value(t, k)
				an.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))


func _own(n: Node, owner_node: Node) -> void:
	for c in n.get_children():
		c.owner = owner_node
		_own(c, owner_node)

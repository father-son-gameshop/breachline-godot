extends SceneTree
## Run: godot --headless --path . --script tests/models_test.gd
## Every gun model is normalised (real length, long axis along Z, muzzle node at the -Z end); the soldier has what the code uses.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	await process_frame
	for id in Tuning.GUNS:
		var cls: String = Tuning.GUN_CLASS[id]
		var g := GunModel.build(cls, id)
		var st := GunModel._measure(g)
		var box: AABB = st.aabb
		var want: float = GunModel.LENGTH[cls]
		_check(absf(box.size.z - want) < want * 0.08 and box.size.z >= box.size.x and box.size.z >= box.size.y,
			"%s: long axis is Z, length %.2f m (want %.2f)" % [id, box.size.z, want])
		var mz: Node3D = g.get_node("Muzzle")
		_check(mz.position.z < box.get_center().z, "%s: the muzzle is at the front (-Z)" % id)
	for kind in ["frag", "smoke"]:
		var gr := GunModel.grenade(kind)
		_check(absf(GunModel._measure(gr).aabb.size.y - 0.2) < 0.02, "%s grenade is 0.2 m tall" % kind)
	if not ResourceLoader.exists(SoldierView.MODEL):
		print("SKIP  the Mixamo soldier and arms are not present (public repo): soldier and arms checks not run")
		print("\n%s (%d failed)" % ["ALL PASSED (soldier checks skipped)" if _fails == 0 else "FAILED", _fails])
		quit(1 if _fails else 0)
		return
	var inst: Node3D = (load(SoldierView.MODEL) as PackedScene).instantiate()
	root.add_child(inst)
	var lib := load(SoldierView.ANIMS) as AnimationLibrary
	for a in ["idle", "walk", "run", "strafe_l", "strafe_r", "back", "crouch_idle", "crouch_walk", "fire", "reload", "jump", "death"]:
		_check(lib.has_animation(a), "soldier animation " + a)
	var skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	_check(skel.find_bone(SoldierView.HAND) >= 0, "soldier has the right hand bone")
	var an := lib.get_animation("run")
	var hips_ok := false
	for t in an.get_track_count():
		hips_ok = hips_ok or String(an.track_get_path(t)) == "Skeleton3D:mixamorig_Hips"
	_check(hips_ok, "animation tracks name the skeleton the soldier has")
	for path in [Game.ARMS_MODEL, Game.ARMS_MODEL_ONE_HAND]:
		var arms: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(arms)
		var askel: Skeleton3D = arms.find_children("*", "Skeleton3D", true, false)[0]
		_check(askel.find_bone(SoldierView.HAND) >= 0, "%s has the right hand bone" % path.get_file())
		var amesh: MeshInstance3D = arms.find_children("*", "MeshInstance3D", true, false)[0]
		var tris := 0
		for i in amesh.mesh.get_surface_count():
			tris += (amesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		_check(tris > 2000 and tris < 20000, "%s keeps only the arm triangles (%d)" % [path.get_file(), tris])
	print("\n%s (%d failed)" % ["ALL PASSED" if _fails == 0 else "FAILED", _fails])
	quit(1 if _fails else 0)

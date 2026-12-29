extends SceneTree
## Prints the right-hand bone axes of the Mixamo soldier (model space, model faces +Z) in each animation,
## to orient the gun in the hand. Run: godot --headless --path . --script tools/inspect_hand_mixamo.gd


func _initialize() -> void:
	await process_frame
	var inst: Node3D = (load("res://assets/models/soldier_mixamo.scn") as PackedScene).instantiate()
	root.add_child(inst)
	var skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var ap := AnimationPlayer.new()
	inst.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", load("res://assets/models/soldier_anims.res"))
	var hand := skel.find_bone("mixamorig_RightHand")
	var fore := skel.find_bone("mixamorig_RightForeArm")
	var lhand := skel.find_bone("mixamorig_LeftHand")
	for a in ["idle", "walk", "run", "strafe_r", "fire", "crouch_idle", "crouch_walk"]:
		ap.play(a)
		ap.seek(0.3, true)
		await process_frame
		await process_frame
		var gp := skel.global_transform * skel.get_bone_global_pose(hand)
		var fp := skel.global_transform * skel.get_bone_global_pose(fore)
		var lp := skel.global_transform * skel.get_bone_global_pose(lhand)
		var rel := inst.global_transform.affine_inverse() * gp
		print("POSE %s hand at %s  X=%s Y=%s Z=%s  forearm->hand=%s  left hand at %s" % [a, rel.origin.snapped(Vector3.ONE * 0.01), rel.basis.x.normalized().snapped(Vector3.ONE * 0.01), rel.basis.y.normalized().snapped(Vector3.ONE * 0.01), rel.basis.z.normalized().snapped(Vector3.ONE * 0.01), (rel.origin - (inst.global_transform.affine_inverse() * fp).origin).normalized().snapped(Vector3.ONE * 0.01), (inst.global_transform.affine_inverse() * lp).origin.snapped(Vector3.ONE * 0.01)])
	print("skeleton scale ", skel.global_transform.basis.get_scale(), " root scale ", inst.global_transform.basis.get_scale())
	quit()

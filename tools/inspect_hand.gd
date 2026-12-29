extends SceneTree
## Prints the right-hand bone axes (in model space) for several poses, to orient the gun in the hand.

func _initialize() -> void:
	await process_frame
	var inst: Node3D = (load("res://assets/models/soldier_swat.glb") as PackedScene).instantiate()
	root.add_child(inst)
	var skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var wrist := skel.find_bone("Wrist.R")
	var lower := skel.find_bone("LowerArm.R")
	for a in ["Idle_Gun_Pointing", "Idle_Gun", "Run", "Idle_Gun_Shoot", "Run_Shoot", "Walk"]:
		ap.play("CharacterArmature|" + a)
		ap.seek(0.4, true)
		await process_frame
		await process_frame
		var gp := skel.global_transform * skel.get_bone_global_pose(wrist)
		var lp := skel.global_transform * skel.get_bone_global_pose(lower)
		var rel := inst.global_transform.affine_inverse() * gp
		var rl := inst.global_transform.affine_inverse() * lp
		print("POSE %s wrist at %s  X=%s Y=%s Z=%s   forearm->wrist dir=%s" % [a, rel.origin.snapped(Vector3.ONE * 0.01), rel.basis.x.normalized().snapped(Vector3.ONE * 0.01), rel.basis.y.normalized().snapped(Vector3.ONE * 0.01), rel.basis.z.normalized().snapped(Vector3.ONE * 0.01), (rel.origin - rl.origin).normalized().snapped(Vector3.ONE * 0.01)])
	print("skeleton scale ", skel.global_transform.basis.get_scale(), " model root scale ", inst.global_transform.basis.get_scale())
	quit()

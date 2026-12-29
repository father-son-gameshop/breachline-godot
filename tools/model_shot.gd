extends SceneTree
## Run (window): godot --path . --resolution 1280x720 --script tools/model_shot.gd
## Renders the soldiers with several guns and every gun model side-on, to check scale, facing and the grip.

func _initialize() -> void:
	await process_frame
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.5, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.3
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_mi.mesh = pm
	root.add_child(floor_mi)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	# row of soldiers
	var guns := ["kestrel", "ak47", "awp", "breaker12", "p10"]
	var views: Array = []
	for i in guns.size():
		var a := Actor.new(10 + i, "A" if i % 2 == 0 else "B", Vector3(i * 1.4 - 2.8, 0, 0), PI)   # yaw PI faces +Z, toward the camera
		a.weapon = guns[i]
		a.alive = true
		var v := SoldierView.new()
		v.setup(a)
		root.add_child(v)
		views.append(v)
		v.refresh(a.pos, 0.016)
	cam.position = Vector3(0, 1.3, 5.2)
	cam.look_at(Vector3(0, 1.0, 0))
	for i in 40:
		await process_frame
	_save("m01_soldiers_front")
	cam.position = Vector3(4.5, 1.3, 2.5)
	cam.look_at(Vector3(0, 1.0, 0))
	for i in 5:
		await process_frame
	_save("m02_soldiers_side")
	# running soldiers: move them
	for step in 40:
		for i in views.size():
			var v: SoldierView = views[i]
			v.actor.pos.z -= 0.08
			v.refresh(v.actor.pos, 0.016, i == 1)
		await process_frame
	cam.position = Vector3(0, 1.6, -2.0)
	cam.look_at(Vector3(0, 1.0, -5.0))
	for i in 3:
		await process_frame
	_save("m03_running")
	# all guns side-on
	for v in views:
		v.queue_free()
	var ids := Tuning.GUNS.keys()
	for i in ids.size():
		var g := GunModel.build(Tuning.GUN_CLASS[ids[i]], ids[i])
		g.position = Vector3((i % 6) * 1.5 - 3.75, 2.6 - (i / 6) * 0.9, 0)
		g.rotation_degrees.y = 90        # muzzle toward the camera's right
		root.add_child(g)
	cam.position = Vector3(0, 1.6, 9.0)
	cam.look_at(Vector3(0, 1.6, 0))
	cam.fov = 40
	for i in 4:
		await process_frame
	_save("m04_guns")
	quit()


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://shots/%s.png" % name)
	print("saved ", name)

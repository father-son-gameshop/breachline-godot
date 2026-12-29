extends SceneTree
## Run (opens a window): godot --path . --resolution 1280x720 --script tools/smoke_shot.gd
## Drops a smoke cloud in front of the player and saves shots/smoke_*.png at several ages.

var game: Game


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	game._on_start("regular")
	for i in 20:
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: Vector3 = Vector3(14.5, 1.2, 22.0)
	game.sim.player.pos = p
	game._prev[1] = p
	game._cur[1] = p
	game._yaw = 0.0
	game._pitch = 0.0
	game.sim.clouds.append({"id": 9001, "pos": p + Vector3(0, 0.3, -9), "ticksLeft": Tuning.ticks(Tuning.SMOKE.duration)})
	var waited := 0
	for target in [20, 90, 300, 900, 1020]:   # ticks since the pop: 0.3 s, 1.5 s, 5 s, 15 s, 17 s
		while waited < target:
			await physics_frame
			waited += 1
		for i in 3:
			await process_frame
		_save("smoke_t%d" % target)
	quit()


func _save(name: String) -> void:
	root.get_texture().get_image().save_png("res://shots/%s.png" % name)
	print("saved ", name)

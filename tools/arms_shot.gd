extends SceneTree
## Run (opens a window): godot --path . --windowed --resolution 1280x720 --script tools/arms_shot.gd
## Saves shots/arms_<gun>.png: first-person view with each kind of gun, looking at a bright wall.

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
	var p := Vector3(14.5, 1.2, 22.0)
	game.sim.player.pos = p
	game._prev[1] = p
	game._cur[1] = p
	game._yaw = 0.0
	for id in ["p10", "kestrel", "p90", "breaker12", "awp", "m249", "petrel"]:
		game.sim.player.weapon = id
		for i in 20:
			await process_frame
		root.get_texture().get_image().save_png("res://shots/arms_%s.png" % id)
		print("saved ", id)
	game.sim.player.weapon = "kestrel"
	Input.action_press("ads")
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png("res://shots/arms_kestrel_ads.png")
	print("saved kestrel ads")
	Input.action_release("ads")
	quit()

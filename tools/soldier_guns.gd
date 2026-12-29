extends SceneTree
## Run (opens a window): godot --path . --resolution 1280x720 --script tools/soldier_guns.gd -- p10 breaker12 ...
## Saves shots/soldier_guns.png: an enemy soldier holding each named gun, seen from his right side, 3 per row.

var game: Game


func _initialize() -> void:
	var ids := Array(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute("res://shots")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	game._on_start("regular")
	for i in 30:
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bot: Actor = null
	for b in game.sim.bots:
		if b.alive and b.team == "B":
			bot = b
			break
	var right := Vector3(cos(bot.yaw), 0, -sin(bot.yaw))
	var cam := bot.pos + right * 2.2
	game.sim.player.pos = cam
	game._prev[1] = cam
	game._cur[1] = cam
	game._yaw = bot.yaw + PI * 0.5
	game._pitch = 0.0
	var tiles: Array[Image] = []
	for id in ids:
		bot.weapon = id
		for i in 10:
			await process_frame
		var img := root.get_texture().get_image().get_region(Rect2i(380, 100, 520, 420))
		img.convert(Image.FORMAT_RGBA8)
		tiles.append(img)
	var cols := 3
	var out := Image.create(cols * 520, ((tiles.size() + cols - 1) / cols) * 420, false, Image.FORMAT_RGBA8)
	for i in tiles.size():
		out.blit_rect(tiles[i], Rect2i(0, 0, 520, 420), Vector2i((i % cols) * 520, (i / cols) * 420))
	out.save_png("res://shots/soldier_guns.png")
	print("saved soldier_guns")
	quit()

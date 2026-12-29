extends SceneTree
## Run (opens a window): godot --path . --resolution 1280x720 --script tools/guns_sheet.gd
## Saves shots/sheet_firstperson.png (every gun in your hands) and shots/sheet_soldier.png (every gun in an
## enemy soldier's hands, seen from his right side), 6 guns per row, in Tuning.GUN_NAMES order.

var IDS := ["kestrel", "ak47", "aug", "harrier", "longwatch", "awp", "hornet", "wren", "p90", "breaker12", "xm1014", "gannet", "m249", "hailstone", "p10", "glock18", "deagle", "petrel"]
var game: Game


func _initialize() -> void:
	var zoom := OS.get_cmdline_user_args().size() > 0   # args = gun ids: first-person close-ups of just those
	if zoom:
		IDS = Array(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute("res://shots")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	game._on_start("regular")
	for i in 30:
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := Vector3(14.5, 1.2, 22.0)
	game.sim.player.pos = p
	game._prev[1] = p
	game._cur[1] = p
	game._yaw = 0.0
	var tiles: Array[Image] = []
	for id in IDS:
		game.sim.player.weapon = id
		for i in 10:
			await process_frame
		tiles.append(_crop(Rect2i(560, 300, 720, 420)))
	_sheet(tiles, "sheet_zoom" if zoom else "sheet_firstperson", Vector2i(720, 420) if zoom else Vector2i(360, 210), 3 if zoom else 6)
	if zoom:
		quit()
		return
	tiles.clear()
	var bot: Actor = null
	for b in game.sim.bots:
		if b.alive and b.team == "B":
			bot = b
			break
	var right := Vector3(cos(bot.yaw), 0, -sin(bot.yaw))
	var cam := bot.pos + right * 3.2
	game.sim.player.pos = cam
	game._prev[1] = cam
	game._cur[1] = cam
	game._yaw = bot.yaw + PI * 0.5
	game._pitch = 0.0
	for id in IDS:
		bot.weapon = id
		for i in 10:
			await process_frame
		tiles.append(_crop(Rect2i(390, 120, 500, 500)))
	_sheet(tiles, "sheet_soldier", Vector2i(300, 300))
	quit()


func _crop(r: Rect2i) -> Image:
	return root.get_texture().get_image().get_region(r)


func _sheet(tiles: Array[Image], name: String, cell: Vector2i, cols: int = 6) -> void:
	var out := Image.create(cols * cell.x, ((tiles.size() + cols - 1) / cols) * cell.y, false, Image.FORMAT_RGBA8)
	for i in tiles.size():
		var t := tiles[i]
		t.convert(Image.FORMAT_RGBA8)
		t.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		out.blit_rect(t, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
	out.save_png("res://shots/%s.png" % name)
	print("saved ", name)

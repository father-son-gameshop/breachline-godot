extends SceneTree
## Run (opens a window): godot --path . --resolution 1280x720 --script tools/shots2.gd
## Saves screenshots of the real game to shots/g_*.png.

var game: Game


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	_save("g01_menu")
	game._on_start("regular")
	for i in 20:
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.sim.rnd.money = 9000
	game.sim.buy_gun("ak47")
	for i in 30:
		await process_frame
	_save("g02_freeze_spawn")
	game.hud.set_buy_visible(true)
	game.sim.rnd.money = 4200
	for i in 6:
		await process_frame
	_save("g03_buy_menu")
	game.hud.set_buy_visible(false)
	await _at(Vector3(14.5, 1.2, 22.0), 0.0, 0.0, "g04_site_b")
	await _at(Vector3(77.0, 2.4, 24.0), 0.0, 0.0, "g05_site_a")
	await _at(Vector3(44.5, 1.2, 58.0), 0.0, 0.0, "g06_mid")
	await _at(Vector3(85.0, 0.0, 50.0), 0.0, 0.0, "g07_long")
	# play 25 s so the bots spread out and fight, then look at a bot close up
	game.sim.rnd.freeze = 0
	for i in 60 * 25:
		await physics_frame
	var tgt: Actor = game.sim.bots[game.sim.bots.size() - 1]
	for b in game.sim.bots:
		if b.alive and b.team == "B":
			tgt = b
	game.sim.player.pos = tgt.pos + Vector3(0, 0, 7)
	game._prev[1] = game.sim.player.pos
	game._cur[1] = game.sim.player.pos
	game._yaw = 0.0
	for i in 8:
		await process_frame
	_save("g08_bot_close")
	game.sim.player.grenades = 3
	await _at(Vector3(44.5, 1.2, 58.0), 0.0, 0.0, "g09_again")
	# scoreboard and death view
	Input.action_press("scoreboard")
	for i in 6:
		await process_frame
	_save("g10_scoreboard")
	Input.action_release("scoreboard")
	game.sim.player.hp = 0.0
	game.sim.player.alive = false
	game.sim.player.death_tick = game.sim.tick
	for i in 40:
		await process_frame
	_save("g11_spectate")
	quit()


func _at(pos: Vector3, yaw: float, pitch: float, name: String) -> void:
	game.sim.player.pos = pos
	game.sim.player.vel = Vector3.ZERO
	game._prev[1] = pos
	game._cur[1] = pos
	game._yaw = yaw
	game._pitch = pitch
	for i in 8:
		await process_frame
	_save(name)


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://shots/%s.png" % name)
	print("saved ", name)

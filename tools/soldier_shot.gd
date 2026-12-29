extends SceneTree
## Run (opens a window): godot --path . --resolution 1280x720 --script tools/soldier_shot.gd
## Saves shots/soldier_*.png: close-ups of an enemy bot standing, then running and fighting.

var game: Game


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 12:
		await process_frame
	game._on_start("regular")
	for i in 30:
		await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bot := _enemy()
	await _look_at(bot, 5.0, 0.0, "soldier_a_front")
	await _look_at(bot, 4.0, 1.6, "soldier_b_side")
	game.sim.rnd.freeze = 0
	for round_i in 3:
		for i in 60 * 6:
			game.sim.player.hp = 99999.0
			await physics_frame
		bot = _enemy(true)
		await _look_at(bot, 6.0, 0.0, "soldier_c_move%d" % round_i)
	quit()


func _enemy(moving: bool = false) -> Actor:
	var pick: Actor = null
	for b in game.sim.bots:
		if b.alive and b.team == "B":
			if pick == null or (moving and Vector2(b.vel.x, b.vel.z).length() > Vector2(pick.vel.x, pick.vel.z).length()):
				pick = b
	return pick


## Put the player `dist` m from the bot, rotated `ang` radians around it, looking at it.
func _look_at(bot: Actor, dist: float, ang: float, name: String) -> void:
	var off := Vector3(sin(ang), 0, cos(ang)) * dist
	var p := bot.pos + off
	p.y = bot.pos.y
	game.sim.player.pos = p
	game.sim.player.vel = Vector3.ZERO
	game._prev[1] = p
	game._cur[1] = p
	game._yaw = ang
	game._pitch = 0.0
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://shots/%s.png" % name)
	print("saved ", name)

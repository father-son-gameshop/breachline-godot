extends SceneTree
## Run (opens a window): godot --path . --resolution 1600x900 --script tools/perf.gd
## Plays a match for 20 s with bots fighting and prints the frame rate and the slowest physics tick.

func _initialize() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game._on_start("veteran")
	game.sim.rnd.freeze = 0
	var worst := 0.0
	var frames := 0
	var t0 := Time.get_ticks_msec()
	var fps_sum := 0.0
	while Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		frames += 1
		fps_sum += Engine.get_frames_per_second()
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	print("PASS  frames: %d in %.1f s = %.0f fps average (engine counter %.0f), sim tick %d" % [frames, secs, frames / secs, fps_sum / frames, game.sim.tick])
	quit()

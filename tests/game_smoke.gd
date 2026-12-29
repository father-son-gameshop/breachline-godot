extends SceneTree
## Boots the whole game (menu, match, HUD, views) and drives it for a while. Run headless or in a window:
## godot --headless --path . --script tests/game_smoke.gd

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	await process_frame
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await physics_frame
	_check(game.sim != null and game.hud != null, "the game boots to the menu")
	_check(not game.started or game.hud._menu.visible, "the menu is shown")
	game._on_start("regular")
	for i in 5:
		await physics_frame
	_check(game.started and game.sim.phase == "live", "a match starts")
	_check(game._soldiers.size() == 10, "10 soldiers are drawn")
	# let the freeze end and the bots fight for 40 s of game time, the player idles
	var t0: int = game.sim.tick
	for i in 60 * 14:
		await physics_frame
	_check(game.sim.tick - t0 >= 60 * 13, "the sim advanced with the frames (%d ticks)" % (game.sim.tick - t0))
	_check(game.sim.rnd.freeze == 0, "the freeze ended")
	# buy a gun by clicking through the HUD signal path (the freeze is over; the player may still be near the pad)
	game.sim.rnd.money = 5000
	game._on_buy("kestrel")
	await physics_frame
	await physics_frame
	var bought: bool = game.sim.player.weapon == "kestrel"
	_check(bought or game.sim.buy_check("kestrel") != "", "buy order handled (bought=%s, reason=%s)" % [bought, game.sim.buy_check("kestrel")])
	# kill the player and watch a teammate
	game.sim.player.hp = 0.0
	game.sim.player.alive = false
	game.sim.player.death_tick = game.sim.tick
	for i in 30:
		await physics_frame
	_check(game._viewed() != game.sim.player or not _teammates_alive(game), "a dead player watches a living teammate")
	game._new_match()
	for i in 5:
		await physics_frame
	_check(game.sim.rnd.n == 1 and game.sim.player.alive, "a new match restarts cleanly")
	print("\n%s (%d failed)" % ["ALL PASSED" if _fails == 0 else "FAILED", _fails])
	quit(1 if _fails else 0)


func _teammates_alive(game: Game) -> bool:
	for b in game.sim.bots:
		if b.alive and b.team == game.sim.player.team:
			return true
	return false

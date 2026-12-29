extends SceneTree
## Run: godot --headless --path . --script tests/sim_test.gd
## Drives the ported simulation headless: movement numbers, guns, grenades, buying and a whole bot-vs-bot match.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	await process_frame
	var map := GameMap.load_file("res://data/sandgate.json")
	var holder := Node3D.new()
	root.add_child(holder)
	map.build_physics(holder)
	await physics_frame
	await physics_frame
	_check(map.boxes.size() == 244 and map.wp_pos.size() == 422, "Sandgate loads (244 boxes, 422 waypoints)")
	_check(map.spawns.size() == 10 and map.cover.size() == 104, "10 pads, 104 cover points")
	_numbers()
	_movement(map)
	_guns(map)
	_nav(map)
	_buying(map)
	await _match(map)
	print("\n%s (%d failed)" % ["ALL PASSED" if _fails == 0 else "FAILED", _fails])
	quit(1 if _fails else 0)


func _numbers() -> void:
	_check(Tuning.fire_interval("kestrel") == 5 and Tuning.fire_interval("p10") == 9, "fire intervals: Kestrel 5 ticks, P-10 9 ticks")
	_check(is_equal_approx(Dmg.falloff("kestrel", 35.0), 26.0), "Kestrel damage at 35 m is 26 (linear falloff)")
	_check(Dmg.gun_damage("kestrel", 10.0, "head") == 120.0, "Kestrel head shot at 10 m is 120 (x4)")
	_check(Tuning.PRICES.size() == 18 and Tuning.PRICES["petrel"] == 14500, "price table")
	var apex := Tuning.MOVE.jumpSpeed * Tuning.MOVE.jumpSpeed / (2.0 * Tuning.MOVE.gravity)
	_check(absf(apex - 1.26) < 0.01, "jump apex is 1.26 m (%.2f)" % apex)


func _fresh(map: GameMap) -> Sim:
	return Sim.create(map, "regular", 7)


func _movement(map: GameMap) -> void:
	var sim := _fresh(map)
	sim.rnd.freeze = 0
	var p := sim.player
	p.pos = Vector3(46, 2.4, 60)
	var f := InputFrame.new()
	f.move_z = 1.0
	for i in 60:
		sim.step({1: f})
	_check(p.pos.z < 60.0 - 3.5 and p.pos.z > 60.0 - 5.0, "walking 1 s covers about 4.5 m (z=%.2f)" % p.pos.z)
	# jump onto the 1.1 m crates / low cover: find a 1.1 m box edge is map specific, so test the vertical arc in the open
	p.pos = Vector3(46, 2.4, 60)
	p.vel = Vector3.ZERO
	var j := InputFrame.new()
	j.buttons = InputFrame.mask("jump")
	sim.step({1: j})
	var top := p.pos.y
	for i in 70:
		sim.step({1: InputFrame.new()})
		top = maxf(top, p.pos.y)
	_check(absf((top - 2.4) - 1.26) < 0.05, "jump rises 1.26 m (%.2f)" % (top - 2.4))
	_check(p.grounded, "player lands again")


func _guns(map: GameMap) -> void:
	var sim := _fresh(map)
	sim.rnd.freeze = 0
	var p := sim.player
	var e: Actor = sim.bots[sim.bots.size() - 1]          # an enemy bot
	p.pos = Vector3(46, 2.4, 60)
	p.yaw = 0.0
	e.pos = p.pos + Vector3(0, 0, -8)
	e.hp = 100.0
	e.armour = 0.0
	e.protected_until = 0
	p.protected_until = 0
	_check(map.segment_clear(p.eye(), e.centre()), "clear line between the test soldiers")
	var f := InputFrame.new()
	f.buttons = InputFrame.mask("fire")
	f.yaw = 0.0
	var shots := 0
	for i in 200:
		var ev := sim.step({1: f})
		for x in ev:
			if x.type == "shot" and x.actorId == 1:
				shots += 1
		f = f.copy()
		f.buttons = 0 if (i % 10) < 5 else InputFrame.mask("fire")  # tap: the P-10 is semi-auto
		if not e.alive:
			break
	_check(shots > 0 and p.mag < 12, "the P-10 fires (%d shots, %d in magazine)" % [shots, p.mag])
	_check(e.hp < 100.0 or not e.alive, "bullets hurt the enemy (hp %.0f)" % e.hp)
	# frag: kills within 4 m, hurts at 8 m, nothing at 12 m
	var ev2: Array = []
	for d in [3.0, 8.0, 13.0]:
		var s2 := _fresh(map)
		s2.rnd.freeze = 0
		var victim: Actor = s2.bots[s2.bots.size() - 1]
		victim.protected_until = 0
		victim.armour = 0.0
		victim.pos = Vector3(46, 2.4, 60)
		s2.player.pos = Vector3(46, 2.4, 60 + d)
		var ev3: Array = []
		Dmg.blast(s2, s2.player, victim.pos + Vector3(0, 0.9, d), "frag", 150.0, 12.0, 1.0, 12.0, ev3)
		if d == 3.0:
			_check(not victim.alive, "frag at 3 m kills a full-health soldier")
		elif d == 8.0:
			_check(victim.alive and victim.hp < 100.0, "frag at 8 m hurts but does not kill (hp %.0f)" % victim.hp)
		else:
			_check(victim.hp == 100.0, "frag at 13 m does nothing")


func _nav(map: GameMap) -> void:
	var a := map.snap(Vector3(46, 2.4, 70))
	var b := map.snap(Vector3(14.5, 1.2, 16.5))
	var path := map.astar(a, b)
	_check(not path.is_empty(), "A* finds a route from the attackers' pads to site B (%d waypoints, %.0f m)" % [path.size(), map.path_length(path)])
	var path2 := map.astar(map.snap(Vector3(46, 2.4, 70)), map.snap(Vector3(77, 2.4, 14)))
	_check(not path2.is_empty(), "A* finds a route to site A")


func _buying(map: GameMap) -> void:
	var sim := _fresh(map)
	_check(sim.buy_open(), "buying is open in the freeze on the pad")
	sim.rnd.money = 5000
	sim.buy_gun("kestrel")
	_check(sim.player.weapon == "kestrel" and sim.rnd.money == 900, "buying the Kestrel costs 4100 and puts it in hand")
	_check(sim.buy_check("kestrel") == "owned", "cannot buy it twice")
	_check(sim.buy_check("ak47") == "not_enough_money", "cannot afford the AK-47")
	_check(sim.buy_check("p10") == "not_for_sale", "the P-10 is not for sale")
	sim.rnd.freeze = 0
	sim.time_left = Tuning.ticks(Tuning.ROUNDS.time) - Tuning.ticks(Tuning.ROUNDS.buy)
	_check(not sim.buy_open(), "buying closes 15 s after the freeze")


func _match(map: GameMap) -> void:
	var sim := Sim.create(map, "regular", 11)
	sim.brains[1] = Bots.Brain.new()
	sim.player.equip("kestrel", "p10")
	var shots := 0
	var kills := 0
	var rounds_seen := 0
	var started := Time.get_ticks_msec()
	var ticks_run := 0
	while sim.phase == "live" and ticks_run < 60 * 60 * 25:
		var frames := Bots.think_all(sim)
		frames[1] = Bots.think(sim, sim.player)
		var evs := sim.step(frames)
		ticks_run += 1
		for e in evs:
			if e.type == "shot":
				shots += 1
			elif e.type == "kill":
				kills += 1
			elif e.type == "round_end":
				rounds_seen += 1
		if ticks_run % 120 == 0:
			await physics_frame
	var secs := (Time.get_ticks_msec() - started) / 1000.0
	print("  match: %d ticks (%.0f s of game) in %.1f s real, %d shots, %d kills, %d rounds, wins A %d B %d" % [ticks_run, ticks_run / 60.0, secs, shots, kills, rounds_seen, sim.rnd.wins.A, sim.rnd.wins.B])
	_check(rounds_seen >= 1 and kills > 0 and shots > 0, "bots fight: rounds end, shots fired, kills made")
	_check(sim.phase == "ended" or ticks_run >= 60 * 60 * 25, "the match ran to its end or the cap")
	_check(sim.rnd.money >= 0 and sim.rnd.money <= 16000, "money stays within 0..16000 (%d)" % sim.rnd.money)
	var ticks_per_sec := ticks_run / maxf(secs, 0.001)
	_check(ticks_per_sec > 90.0, "the sim runs faster than real time with 10 soldiers (%.0f ticks/s, need 60)" % ticks_per_sec)

extends SceneTree
## Run: godot --headless --path . --script tests/run_tests.gd
## Checks the rules maths, then drives a real Player in a tiny test world.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	await process_frame            # the tree is not ready inside _initialize
	_rules()
	await _physics()
	await _map()
	await _combat()
	print("\n%s (%d failed)" % ["ALL PASSED" if _fails == 0 else "FAILED", _fails])
	quit(1 if _fails else 0)


func _rules() -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var v0 := Rules.jump_speed(dt)
	_check(absf(Rules.apex_height(v0, dt) - Rules.JUMP_HEIGHT) < 0.01, "jump reaches 1.25 m (stepped at %d Hz)" % Engine.physics_ticks_per_second)
	_check(Rules.JUMP_HEIGHT > Rules.CRATE_HEIGHT, "jump is higher than a 1.1 m crate")
	_check(Rules.grenade_damage(3.9) >= 100.0 and Rules.grenade_damage(4.0) >= 100.0, "grenade kills at 4 m")
	var mid := Rules.grenade_damage(8.0)
	_check(mid > 0.0 and mid < 100.0, "grenade hurts but does not kill at 8 m (%.0f)" % mid)
	_check(Rules.grenade_damage(12.0) == 0.0 and Rules.grenade_damage(30.0) == 0.0, "grenade does nothing at 12 m and beyond")
	_check(Rules.grenade_damage(6.0) > Rules.grenade_damage(10.0), "grenade damage falls with distance")
	_check(Rules.RUN_SPEED > Rules.WALK_SPEED and Rules.step_noise_radius(true) > Rules.step_noise_radius(false), "running is faster and louder than walking")
	for key in Sfx.bank():
		var v: Variant = Sfx.bank()[key]
		var list: Array = v if v is Array else [v]
		for s in list:
			_check((s as AudioStreamWAV).data.size() > 100, "sound '%s' has data" % key)
			break


func _static_box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	root.add_child(b)


func _physics() -> void:
	# World: a floor, a 1.1 m crate at z=-3, and a 1.4 m block at z=-8 (too tall to jump onto).
	var holder := Node3D.new()
	root.add_child(holder)
	_static_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_static_box(Vector3(0, 0.55, -3), Vector3(2, 1.1, 1.1))
	_static_box(Vector3(0, 0.7, -8), Vector3(2, 1.4, 1.1))
	var p := Player.new()
	root.add_child(p)
	p.global_position = Vector3(0, 0.05, 0)
	await physics_frame
	await physics_frame
	# Walk forward and jump when 1.2 m from the crate face (face is at z = -2.45).
	Input.action_press("move_forward")
	var jumped := false
	var stood_on_crate := false
	for i in 200:
		if not jumped and p.global_position.z < -1.2:
			Input.action_press("jump")
			jumped = true
		elif jumped:
			Input.action_release("jump")
		await physics_frame
		if p.is_on_floor() and absf(p.global_position.y - Rules.CRATE_HEIGHT) < 0.05:
			stood_on_crate = true
	_check(stood_on_crate, "player jumps up and stands on the 1.1 m crate")
	# Keep going and try to jump onto the 1.4 m block: must be stopped at its face.
	for i in 300:
		if p.global_position.z < -6.0 and p.is_on_floor():
			Input.action_press("jump")
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("jump")
	_check(p.global_position.z > -7.7 and p.global_position.y < 1.2, "player cannot climb a 1.4 m block (y=%.2f z=%.2f)" % [p.global_position.y, p.global_position.z])
	# Grenade damage through the real node: placed 2 m from a standing player = lethal.
	p.queue_free()
	holder.queue_free()


func _map() -> void:
	var m := MapB.new()
	root.add_child(m)
	m.build()
	await physics_frame
	var bodies := 0
	for c in m.get_children():
		if c is StaticBody3D or c is CSGCombiner3D:
			bodies += 1
	_check(bodies > 40, "site B map builds (%d solid parts)" % bodies)
	var p := Player.new()
	root.add_child(p)
	p.global_position = MapB.SPAWN
	Input.action_press("move_forward")
	for i in 600:
		await physics_frame
	Input.action_release("move_forward")
	_check(p.global_position.z < 9.0 and p.global_position.z > -10.0, "player walks out of the tunnel into the yard (z=%.1f)" % p.global_position.z)
	_check(absf(p.global_position.x - MapB.SPAWN.x) < 1.0, "player stays in the tunnel line x (x=%.1f)" % p.global_position.x)


func _combat() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	var m := MapB.new()
	holder.add_child(m)
	m.build()
	var p := Player.new()
	holder.add_child(p)
	p.global_position = Vector3(0, 0, 8)
	var e := Enemy.new()
	e.setup(p, [Vector3(0, 0, -2)] as Array[Vector3])
	holder.add_child(e)
	e._model.rotation.y = PI          # facing the player (+z)
	await physics_frame
	await physics_frame
	# The enemy, standing in the open 10 m away, sees the player and hurts him within 12 s.
	for i in 720:
		await physics_frame
		if p.hp < Rules.PLAYER_HP:
			break
	_check(p.hp < Rules.PLAYER_HP, "enemy sees the player and shoots him (hp=%.0f)" % p.hp)
	# A grenade 2 m from the enemy kills him; one with a wall in between does not hurt him.
	var g := Grenade.new()
	holder.add_child(g)
	g.global_position = e.global_position + Vector3(2, 0.3, 0)
	g.freeze = true
	g._fuse = 0.05
	for i in 10:
		await physics_frame
	_check(e.dead, "grenade 2 m away kills the enemy")
	e._respawn()
	e.global_position = Vector3(-6, 0, 14)        # inside the tunnel mouth, behind the south wall
	var g2 := Grenade.new()
	holder.add_child(g2)
	g2.global_position = Vector3(-2, 0.3, 8)      # yard side, 7 m away, wall between
	g2.freeze = true
	g2._fuse = 0.05
	await physics_frame
	var hp_before := e.hp
	for i in 10:
		await physics_frame
	_check(e.hp == hp_before and not e.dead, "a wall blocks the blast")
	holder.queue_free()

class_name Bots
extends RefCounted
## Bots (port of bots.ts, the ordinary-bot rules of BL-31..39 and BL-177..182 on a rounds map).
## A bot acts only by producing an InputFrame each tick; its mind is a Brain kept outside the actor.

class Brain extends RefCounted:
	var name := ""
	var state := "ROAM"
	var seq := 0
	var target := 0                 # actor id, 0 = none
	var engage_start := 0
	var retarget_at := 0
	var err_angle := 0.0
	var last_known: Variant = null  # Vector3
	var seek_until := 0
	var roam: Variant = null
	var dest: Variant = null
	var path: Array = []
	var blocked := false
	var cover: Variant = null
	var strafe := 1
	var strafe_until := 0
	var fire_until := 0
	var rest_until := 0
	var last_pos := Vector3.ZERO
	var moving := false
	var still := 0
	var sidestep_until := 0
	var lost_at := -1
	var deaf_until := 0
	var stand: Variant = null       # {x, z, since, until}


static func spawn_bots(sim: Sim) -> void:
	var groups := [
		{"team": "A", "name": Tuning.BOT.nameA, "count": 4, "first": 2, "offset": 1},
		{"team": "B", "name": Tuning.BOT.nameB, "count": 5, "first": 1, "offset": 0},
	]
	for g in groups:
		var pads := sim.pads(g.team)
		for i in g.count:
			var pad: Dictionary = pads[(i + g.offset) % pads.size()]
			var bot := Actor.new(sim.next_id, g.team, pad.pos, pad.yaw)
			sim.next_id += 1
			var drawn: String = Tuning.BOT.primaries[int(sim.bot_rng.randf() * Tuning.BOT.primaries.size())]
			bot.equip(drawn, Tuning.BOT.secondary)
			bot.name = "%s-%d" % [g.name, g.first + i]
			sim.bots.append(bot)
			var br := Brain.new()
			br.name = bot.name
			br.last_pos = bot.pos
			sim.brains[bot.id] = br


# ---------- small helpers ----------

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _near(a: Vector3, b: Vector3, r: float) -> bool:
	return _flat(a, b) < r and absf(a.y - b.y) < Tuning.SAME_LEVEL


static func _wrap(a: float) -> float:
	return atan2(sin(a), cos(a))


static func _angles_to(from: Vector3, to: Vector3) -> Vector2:
	var dx := to.x - from.x
	var dz := to.z - from.z
	return Vector2(atan2(-dx, -dz), atan2(to.y - from.y, Vector2(dx, dz).length()))   # x = yaw, y = pitch


static func can_see(sim: Sim, a: Actor, enemy: Actor, full_within: float) -> bool:
	var to_enemy := _angles_to(a.pos, enemy.pos).x
	if absf(_wrap(to_enemy - a.yaw)) > deg_to_rad(Tuning.BOT.viewCone * 0.5) and not (full_within >= 0.0 and a.pos.distance_to(enemy.pos) <= full_within):
		return false
	return sim.map.segment_clear(a.eye(), enemy.centre()) and not Grenades.smoke_blocks(sim.clouds, a.eye(), enemy.centre())


static func hear_shot(sim: Sim, a: Actor, events: Array) -> Variant:
	var best: Variant = null
	var best_d: float = Tuning.BOT.hearRange
	for e in events:
		if e.type != "shot":
			continue
		var shooter := sim.actor_by_id(e.actorId)
		if shooter == null or shooter.team == a.team:
			continue
		var d := a.pos.distance_to(e.pos)
		if d <= best_d:
			best = e.pos
			best_d = d
	return best


static func aim_error_rad(difficulty: String, track_ticks: int) -> float:
	var shrink := clampf(float(track_ticks) / Tuning.ticks(Tuning.BOT.aimShrinkTime), 0.0, 1.0)
	return deg_to_rad(Tuning.DIFFICULTY[difficulty].aimErrorDeg) * (1.0 - (1.0 - Tuning.BOT.aimShrinkTo) * shrink)


## True when a living teammate of `a` is within the cover radius of `p`: the point is held.
static func _held(sim: Sim, a: Actor, p: Vector3) -> bool:
	for o in sim.all_actors():
		if o.alive and o.team == a.team and o.id != a.id and o.pos.distance_to(p) <= Tuning.BOT.coverRadius:
			return true
	return false


## Both edges of a body must see the goal along a walk, so a corner the body would hang on is not clear.
static func _body_clear(map: GameMap, from: Vector3, to: Vector3) -> bool:
	var d := _flat(from, to)
	if d < 1e-6:
		return true
	var x := (to.x - from.x) / d
	var z := (to.z - from.z) / d
	var half := (0.3 - 0.01) * (absf(x) + absf(z))
	for s in [-half, half]:
		var f := Vector3(from.x - z * s, from.y, from.z + x * s)
		var t := Vector3(to.x - z * s, to.y, to.z + x * s)
		if not map.segment_clear(GameMap.lift(f), GameMap.lift(t)):
			return false
	return true


## One step toward a goal along the waypoint path: a unit world direction (Vector2 x, z) or null when arrived or unreachable.
static func _steer(sim: Sim, a: Actor, b: Brain, goal: Vector3, stop_dist: float) -> Variant:
	var map := sim.map
	if b.dest == null or not _near(b.dest, goal, 1.0 + 1e-9):
		var ahead: int = b.path[0] if (b.dest != null and not b.path.is_empty()) else -1
		var start := ahead if (ahead >= 0 and _body_clear(map, a.pos, map.wp_pos[ahead])) else map.snap(a.pos)
		b.dest = goal
		var path := map.astar(start, map.snap(goal))
		b.path = path
		if b.path.size() > 1:
			var p0: Vector3 = map.wp_pos[b.path[0]]
			var p1: Vector3 = map.wp_pos[b.path[1]]
			var behind := (p0.x - a.pos.x) * (p1.x - p0.x) + (p0.z - a.pos.z) * (p1.z - p0.z) < 0.0
			if behind and _body_clear(map, a.pos, p1):
				b.path.pop_front()
		b.blocked = path.is_empty()
	if b.blocked:
		return null
	while not b.path.is_empty() and _near(a.pos, map.wp_pos[b.path[0]], Tuning.BOT.arriveDist) \
			and (b.path.size() < 2 or _near(a.pos, map.wp_pos[b.path[0]], 0.1) or _body_clear(map, a.pos, map.wp_pos[b.path[1]])):
		b.path.pop_front()
	if b.path.is_empty() and _near(a.pos, goal, stop_dist):
		return null
	var to: Vector3 = map.wp_pos[b.path[0]] if not b.path.is_empty() else goal
	var d := _flat(a.pos, to)
	if d < 1e-6:
		return null
	return Vector2((to.x - a.pos.x) / d, (to.z - a.pos.z) / d)


static func _set_state(b: Brain, s: String) -> void:
	b.state = s
	b.target = 0
	b.lost_at = -1
	b.stand = null
	b.roam = null
	b.dest = null
	b.path = []
	b.blocked = false
	if s != "RETREAT":
		b.cover = null


static func _nearest(a: Actor, list: Array) -> Actor:
	var best: Actor = list[0]
	for q in list:
		if a.pos.distance_to(q.pos) < a.pos.distance_to(best.pos):
			best = q
	return best


## One bot's InputFrame for the next tick.
static func think(sim: Sim, a: Actor) -> InputFrame:
	var b: Brain = sim.brains[a.id]
	var map := sim.map
	var t := sim.tick
	var diff: Dictionary = Tuning.DIFFICULTY[sim.difficulty]
	var B: Dictionary = Tuning.BOT

	if not a.alive or sim.rnd.freeze > 0:
		_set_state(b, "ROAM")
		b.moving = false
		b.still = 0
		return _frame(b, 0, 0.0, 0.0, a.yaw, a.pitch)

	# stuck detection: asked to move last frame but did not move
	b.still = b.still + 1 if (b.moving and _flat(a.pos, b.last_pos) < 0.01) else 0
	b.last_pos = a.pos
	var jump := false
	var mates: Array = sim.all_actors().filter(func(o: Actor) -> bool: return o.alive and o.team == a.team and o.id != a.id and a.pos.distance_to(o.pos) < B.giveWayDist)
	var walks := func(o: Actor) -> bool: return sim.brains.has(o.id) and sim.brains[o.id].moving
	if b.still > B.stuckTicks:
		var fw := Move.yaw_forward(a.yaw)
		var rt := Move.yaw_right(a.yaw)
		var wx: float = fw.x * a.input.move_z + rt.x * a.input.move_x
		var wz: float = fw.y * a.input.move_z + rt.y * a.input.move_x
		var facing := mates.filter(func(o: Actor) -> bool: return (o.pos.x - a.pos.x) * wx + (o.pos.z - a.pos.z) * wz > 0.0)
		jump = facing.is_empty() and t % 2 == 0
		b.dest = null
		b.strafe = -1 if b.strafe == 1 else 1
		b.still = 0
		var yield_to := false
		for o in facing:
			if o.id < a.id or not walks.call(o):
				yield_to = true
		if facing.is_empty() or yield_to:
			b.sidestep_until = t + B.sidestepTicks

	var enemies: Array = sim.all_actors().filter(func(o: Actor) -> bool: return o.alive and o.team != a.team)
	var seen: Array = enemies.filter(func(e: Actor) -> bool: return can_see(sim, a, e, B.nearView))
	var visible := seen
	var top_up: bool = a.mag < Tuning.GUNS[a.weapon].mag / 2.0 and not a.reloading and t % 2 == 0
	var skip_cover := func(p: Vector3) -> bool: return _held(sim, a, p)

	var cornered := false
	for e in seen:
		if a.pos.distance_to(e.pos) <= B.cornerRange:
			cornered = true
	if cornered and b.state == "RETREAT":
		_set_state(b, "ROAM")
	if a.hp < B.retreatHp and b.state != "RETREAT" and not cornered:
		_set_state(b, "RETREAT")
		b.cover = map.nearest_cover(a.pos, skip_cover)

	var buttons := 0
	var want: Variant = null          # Vector2 (yaw, pitch)
	var dir: Variant = null           # Vector2 (x, z)
	var turn_scale := 1.0

	if b.state == "ROAM":
		var sound: Variant = null if t < b.deaf_until else hear_shot(sim, a, sim.heard)
		if not visible.is_empty():
			_set_state(b, "ENGAGE")
		elif sound != null:
			_set_state(b, "SEEK")
			b.last_known = sound
			b.seek_until = t + Tuning.ticks(B.seekTime)
	if b.state == "SEEK" and not visible.is_empty():
		_set_state(b, "ENGAGE")
	if b.state == "ENGAGE" and visible.is_empty():
		if b.lost_at < 0:
			b.lost_at = t
		var target_alive := false
		for e in enemies:
			if e.id == b.target:
				target_alive = true
		if t - b.lost_at >= B.loseSightTicks or not target_alive:
			b.seek_until = t + Tuning.ticks(B.seekTime)
			_set_state(b, "SEEK")
	else:
		b.lost_at = -1
	if b.state == "RETREAT" and a.hp >= Tuning.HEALTH.max:
		_set_state(b, "ROAM")

	match b.state:
		"ROAM":
			if b.roam == null:
				b.roam = map.wp_pos[int(sim.bot_rng.randf() * map.wp_pos.size())]
			dir = _steer(sim, a, b, b.roam, B.holdDist)
			if dir == null:
				b.roam = null
			if top_up:
				buttons |= InputFrame.mask("reload")
		"SEEK":
			dir = _steer(sim, a, b, b.last_known, B.holdDist) if b.last_known != null else null
			if dir == null:
				want = Vector2(a.yaw + 1.0, 0.0)
				turn_scale = 0.25
				b.seek_until = mini(b.seek_until, t + Tuning.ticks(B.seekArrive))
			if t >= b.seek_until:
				_set_state(b, "ROAM")
				b.deaf_until = t + Tuning.ticks(B.seekDeaf)
		"RETREAT":
			if b.cover != null and _held(sim, a, b.cover) and a.pos.distance_to(b.cover) > B.coverRadius:
				b.cover = null
			if b.cover == null:
				b.cover = map.nearest_cover(a.pos, skip_cover)
			dir = _steer(sim, a, b, b.cover, B.coverRadius / 2.0) if b.cover != null else null
			if dir == null:
				buttons |= InputFrame.mask("crouch")
		"ENGAGE":
			var r := _engage(sim, a, b, visible, enemies, diff)
			buttons = r.buttons
			want = r.want
			dir = r.dir
			turn_scale = r.turn_scale

	# sidestep after an unstick: a quarter turn to the side
	if dir != null and t < b.sidestep_until:
		var side := float(b.strafe)
		var turned := Vector2(-dir.y * side, dir.x * side)
		var yielding := false
		for o in mates:
			if o.id < a.id and walks.call(o):
				yielding = true
		dir = (turned - dir) * 0.70710678 if yielding else turned

	if want == null and dir != null:
		want = Vector2(atan2(-dir.x, -dir.y), 0.0)
	var max_turn := deg_to_rad(diff.turnRateDeg) * Tuning.DT * turn_scale
	var yaw := a.yaw + clampf(_wrap(want.x - a.yaw), -max_turn, max_turn) if want != null else a.yaw
	var pitch := a.pitch + clampf(want.y - a.pitch, -max_turn, max_turn) if want != null else a.pitch
	if jump:
		buttons |= InputFrame.mask("jump")
	# the only reasons a bot switches: no round in the gun in hand, a round in the other one; a dry bot takes a gun off the floor
	var other := 2 if a.slot == 0 else 0
	var dry: bool = a.mag == 0 and a.reserve[a.slot] == 0
	var g: Variant = Weapons.gun_in_reach(sim, a) if (dry and (a.input.buttons & InputFrame.mask("interact")) == 0) else null
	if g != null and g.mag + g.reserve > 0 and not Tuning.GUNS[g.weapon].has("missile"):
		buttons = (buttons & ~(InputFrame.mask("weapon1") | InputFrame.mask("weapon3"))) | InputFrame.mask("interact")
	elif dry and (a.mags[other] > 0 or a.reserve[other] > 0):
		buttons |= InputFrame.mask("weapon1" if other == 0 else "weapon3")

	b.moving = dir != null
	if dir == null:
		return _frame(b, buttons, 0.0, 0.0, yaw, pitch)
	var fw2 := Move.yaw_forward(yaw)
	var rt2 := Move.yaw_right(yaw)
	return _frame(b, buttons, dir.x * rt2.x + dir.y * rt2.y, dir.x * fw2.x + dir.y * fw2.y, yaw, pitch)


static func _frame(b: Brain, buttons: int, mx: float, mz: float, yaw: float, pitch: float) -> InputFrame:
	var f := InputFrame.new()
	b.seq += 1
	f.buttons = buttons
	f.move_x = mx
	f.move_z = mz
	f.yaw = yaw
	f.pitch = pitch
	return f


## The ENGAGE case: pick a target, aim with error, move to cover or strafe, walk in, fire in bursts.
static func _engage(sim: Sim, a: Actor, b: Brain, visible: Array, enemies: Array, diff: Dictionary) -> Dictionary:
	var map := sim.map
	var t := sim.tick
	var B: Dictionary = Tuning.BOT
	var buttons := 0
	var dir: Variant = null
	var turn_scale := 1.0
	var target: Actor = null
	for e in enemies:
		if e.id == b.target:
			target = e
	var blind := visible.is_empty()
	var close_ones: Array = visible.filter(func(e: Actor) -> bool: return a.pos.distance_to(e.pos) < B.nearPrefer)
	if not blind and (target == null or not visible.has(target) or t >= b.retarget_at or (not close_ones.is_empty() and not close_ones.has(target))):
		var pick: Actor = _nearest(a, close_ones) if not close_ones.is_empty() else _nearest(a, visible)
		if target == null or not visible.has(target) or pick.id != target.id:
			target = pick
			b.target = pick.id
			b.engage_start = t
			b.err_angle = sim.bot_rng.randf() * TAU
		b.retarget_at = t + B.retargetTicks
	if not blind:
		b.last_known = target.pos
	var lk: Vector3 = b.last_known
	var aim := _angles_to(a.eye(), Vector3(lk.x, lk.y + 0.9, lk.z) if blind else target.centre())
	var err := aim_error_rad(sim.difficulty, t - b.engage_start)
	var want := Vector2(aim.x + err * cos(b.err_angle), aim.y + err * sin(b.err_angle))
	var distance: float = a.pos.distance_to(lk if blind else target.pos)
	if distance > B.adsDistance:
		buttons |= InputFrame.mask("ads")
	var close_in: bool = distance < B.nearReactRange
	if close_in:
		turn_scale = B.nearTurn

	# movement: to a cover point within 8 m if not in cover, else strafe
	var covers: Array = map.cover.filter(func(c: Vector3) -> bool: return a.pos.distance_to(c) <= B.coverRange and absf(a.pos.y - c.y) < Tuning.SAME_LEVEL)
	var in_cover := false
	for c in covers:
		if a.pos.distance_to(c) <= B.coverRadius:
			in_cover = true
	var enemy_at: Vector3 = lk if blind else target.pos
	var free: Array = covers.filter(func(c: Vector3) -> bool: return not _held(sim, a, c) and not (enemy_at.distance_to(c) > B.fireRange - B.closeMargin))
	if in_cover:
		buttons |= InputFrame.mask("crouch")
	elif not free.is_empty():
		var best: Vector3 = free[0]
		for q in free:
			if a.pos.distance_to(q) < a.pos.distance_to(best):
				best = q
		dir = _steer(sim, a, b, best, B.coverRadius / 2.0)
	if not in_cover and (free.is_empty() or (dir == null and b.blocked)):
		if t >= b.strafe_until:
			b.strafe = -1 if sim.bot_rng.randf() < 0.5 else 1
			b.strafe_until = t + Tuning.ticks(lerpf(B.strafeMin, B.strafeMax, sim.bot_rng.randf()))
		var rt := Move.yaw_right(a.yaw)
		dir = Vector2(rt.x * b.strafe, rt.y * b.strafe)

	# the hold count; walk in beyond fireRange - closeMargin, and advance after the hold cap
	if b.stand == null:
		b.stand = {"x": a.pos.x, "z": a.pos.z, "since": t, "until": 0}
	var s: Dictionary = b.stand
	if Vector2(a.pos.x - s.x, a.pos.z - s.z).length() > B.standRadius:
		s.x = a.pos.x
		s.z = a.pos.z
		s.since = t
	if t - s.since >= Tuning.ticks(B.holdCap):
		s.until = t + Tuning.ticks(B.advanceTime)
		s.since = t + Tuning.ticks(B.advanceTime)
	var advancing: bool = t < s.until
	var closing: bool = not blind and distance > B.fireRange - B.closeMargin
	if advancing or closing:
		var stop: float = B.engageStop if closing else B.advanceStop
		if distance > stop:
			var mv: Variant = _steer(sim, a, b, lk if blind else target.pos, stop)
			if mv != null:
				dir = mv
				buttons &= ~InputFrame.mask("crouch")

	# fire: after the reaction delay, aligned with the (error-shifted) direction, in bursts
	var reacted: bool = t - b.engage_start >= Tuning.ticks(B.nearReact if close_in else diff.reaction)
	var far_gate: bool = distance > B.fireRange
	var aligned: bool = absf(_wrap(want.x - a.yaw)) < deg_to_rad(B.fireAlignDeg) and absf(want.y - a.pitch) < deg_to_rad(B.fireAlignDeg)
	if not blind and not far_gate and reacted and aligned and t >= b.rest_until and t >= b.fire_until and a.mag > 0:
		b.fire_until = t + roundi(lerpf(B.burstMin, B.burstMax, sim.bot_rng.randf())) * Tuning.fire_interval(a.weapon)
		b.rest_until = b.fire_until + Tuning.ticks(lerpf(B.burstPauseMin, B.burstPauseMax, sim.bot_rng.randf()))
	var in_hand: Dictionary = Tuning.GUNS[a.weapon]
	var let_go: bool = in_hand.rpm == 0 and t % Tuning.fire_interval(a.weapon) == 0
	if not blind and not far_gate and t < b.fire_until and a.mag > 0 and not let_go:
		buttons |= InputFrame.mask("fire")
	var swap_to := 2 if a.slot == 0 else 0
	if not blind and distance < B.swapRange and a.mag == 0 and a.switch_lock == 0 and a.mags[swap_to] > 0:
		buttons |= InputFrame.mask("weapon1" if swap_to == 0 else "weapon3")
	elif a.mag == 0 and not a.reloading and t % 2 == 0:
		buttons |= InputFrame.mask("reload")
	return {"buttons": buttons, "want": want, "dir": dir, "turn_scale": turn_scale}


## One frame per bot.
static func think_all(sim: Sim) -> Dictionary:
	var frames := {}
	for bot in sim.bots:
		frames[bot.id] = think(sim, bot)
	return frames

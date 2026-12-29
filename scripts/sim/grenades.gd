class_name Grenades
extends RefCounted
## Frag and smoke grenades (hold G to arm, release to throw; H throws smoke) and Petrel missiles.
## Ports of grenades.ts, smoke.ts and missiles.ts.

const TOUCH := 1e-4
const AXES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


static func smoke_blocks(clouds: Array, a: Vector3, b: Vector3) -> bool:
	var d := b - a
	var len2 := d.length_squared()
	for c in clouds:
		var t := 0.0 if len2 == 0.0 else clampf((c.pos - a).dot(d) / len2, 0.0, 1.0)
		if (a + d * t).distance_to(c.pos) < Tuning.SMOKE.radius:
			return true
	return false


static func _contact(a: Vector3, seg: Vector3, map: GameMap) -> Dictionary:
	var h := map.ray(a, a + seg)
	if h.is_empty():
		return {}
	return {"t": h.t, "normal": h.normal}


static func _blast_centre(p: Vector3, map: GameMap) -> Vector3:
	for axis in AXES:
		var c := _contact(p, axis * 2.0 * TOUCH, map)
		if not c.is_empty():
			return p + c.normal * Tuning.MISSILE.backOff
	return p


static func _supported(p: Vector3, map: GameMap) -> bool:
	return not _contact(p, Vector3(0, -0.15, 0), map).is_empty()


static func _at_rest(g: Dictionary, map: GameMap) -> bool:
	return g.vel == Vector3.ZERO and _supported(g.pos, map)


static func _fly(g: Dictionary, map: GameMap) -> void:
	if _at_rest(g, map):
		return
	g.vel.y -= Tuning.FRAG.gravity * Tuning.DT
	var seg: Vector3 = g.vel * Tuning.DT
	var c := _contact(g.pos, seg, map)
	if c.is_empty():
		g.pos += seg
		return
	g.pos = g.pos + seg * c.t + c.normal * TOUCH
	var dot: float = g.vel.dot(c.normal)
	g.vel = (g.vel - c.normal * 2.0 * dot) * Tuning.FRAG.bounce
	if c.normal.y > 0.5 and g.vel.length() < Tuning.FRAG.restSpeed:
		g.vel = Vector3.ZERO


static func _launch(sim: Sim, p: Actor, kind: String, speed: float, fuse: int) -> void:
	var eye := p.eye()
	var dir := Weapons.dir_of(p.aim_yaw, p.aim_pitch)
	var seg := dir * Tuning.MISSILE.muzzle
	var c := _contact(eye, seg, sim.map)
	var pos: Vector3 = eye + seg * c.t + c.normal * Tuning.MISSILE.backOff if not c.is_empty() else eye + seg
	var vel: Vector3 = Vector3.ZERO if not c.is_empty() else dir * speed
	sim.projectiles.append({"id": sim.next_id, "kind": kind, "ownerId": p.id, "pos": pos, "vel": vel, "fuseTicks": fuse})
	sim.next_id += 1


static func _explode(sim: Sim, owner: Actor, centre: Vector3, events: Array) -> void:
	Dmg.blast(sim, owner, centre, "frag", Tuning.FRAG.damageNear, Tuning.FRAG.radius, 1.0, Tuning.FRAG.selfRadius, events)


## The grenade phase of a tick: fuses, the player's press / release, flight and blasts.
static func step_grenades(sim: Sim, frames: Dictionary, events: Array) -> void:
	var p := sim.player
	if p.grenade_fuse > 0:
		if not p.alive:
			p.grenade_fuse = 0
		else:
			p.grenade_fuse -= 1
			if p.grenade_fuse == 0:
				_explode(sim, p, p.eye(), events)
	for g in sim.projectiles:
		if g.kind == "frag" or g.kind == "smoke":
			g.fuseTicks -= 1
	for c in sim.clouds:
		c.ticksLeft -= 1
	sim.clouds = sim.clouds.filter(func(c: Dictionary) -> bool: return c.ticksLeft > 0)

	var frame: Variant = frames.get(Actor.PLAYER_ID, p.input if p.alive else null)
	if frame != null:
		var g_btn: bool = (frame.buttons & InputFrame.mask("grenade")) != 0
		if p.alive and g_btn != p.grenade_held:
			if g_btn:
				var in_air := false
				for f in sim.projectiles:
					if f.kind == "frag" and f.ownerId == p.id:
						in_air = true
				if p.grenade_fuse == 0 and p.grenades > 0 and not in_air:
					p.grenades -= 1
					p.grenade_fuse = Tuning.ticks(Tuning.FRAG.fuse)
			elif p.grenade_fuse > 0:
				_launch(sim, p, "frag", Tuning.FRAG.throwSpeed, p.grenade_fuse)
				p.grenade_fuse = 0
		p.grenade_held = g_btn
		var s_btn: bool = (frame.buttons & InputFrame.mask("smoke")) != 0
		if p.alive and s_btn and not p.smoke_held and p.smokes > 0:
			p.smokes -= 1
			_launch(sim, p, "smoke", Tuning.SMOKE.throwSpeed, Tuning.ticks(Tuning.SMOKE.fuse))
		p.smoke_held = s_btn

	for f in sim.projectiles.duplicate():
		if f.kind == "smoke":
			if f.fuseTicks <= 0 and _at_rest(f, sim.map):
				sim.projectiles.erase(f)
				var c := _blast_centre(f.pos, sim.map)
				sim.clouds.append({"id": f.id, "pos": c + Vector3(0, Tuning.SMOKE.lift, 0), "ticksLeft": Tuning.ticks(Tuning.SMOKE.duration)})
				events.append({"type": "smoke", "tick": sim.tick, "pos": c})
			else:
				_fly(f, sim.map)
		elif f.kind == "frag":
			var owner := sim.actor_by_id(f.ownerId)
			if f.fuseTicks <= 0:
				sim.projectiles.erase(f)
				if owner:
					_explode(sim, owner, _blast_centre(f.pos, sim.map), events)
			else:
				_fly(f, sim.map)


# ---------- Petrel missiles ----------

static func launch_missile(sim: Sim, owner: Actor, eye: Vector3, dir: Vector3) -> void:
	sim.projectiles.append({"id": sim.next_id, "kind": "missile", "ownerId": owner.id, "pos": eye + dir * Tuning.MISSILE.muzzle,
		"vel": dir * Tuning.MISSILE.speed, "fuseTicks": Tuning.MISSILE.fuseTicks})
	sim.next_id += 1


static func _first_contact(owner: Actor, a: Vector3, b: Vector3, actors: Array, map: GameMap) -> float:
	var best := INF
	var w := map.ray(a, b)
	if not w.is_empty():
		best = w.t
	var seg := b - a
	for o in actors:
		if not o.alive or o.team == owner.team:
			continue
		var h := Dmg.ray_box(a, seg, o.box(), minf(best, 1.0))
		if not h.is_empty() and h.t < best:
			best = h.t
	return best


static func step_missiles(sim: Sim, events: Array) -> void:
	var actors := sim.all_actors()
	for m in sim.projectiles.duplicate():
		if m.kind != "missile":
			continue
		var owner := sim.actor_by_id(m.ownerId)
		if owner == null:
			continue
		var nxt: Vector3 = m.pos + m.vel * Tuning.DT
		var first: bool = m.fuseTicks == Tuning.MISSILE.fuseTicks
		var start: Vector3 = m.pos - m.vel.normalized() * Tuning.MISSILE.muzzle if first else m.pos
		var t := _first_contact(owner, start, nxt, actors, sim.map)
		var centre: Variant = null
		if t != INF:
			var length := start.distance_to(nxt)
			var back := 0.0 if t == 0.0 else Tuning.MISSILE.backOff / length
			centre = start + (nxt - start) * (t - back)
		elif not _inside(nxt, sim.map):
			centre = m.pos
		else:
			m.pos = nxt
			m.fuseTicks -= 1
			if m.fuseTicks == 0:
				centre = m.pos
		if centre == null:
			continue
		sim.projectiles.erase(m)
		var g: Dictionary = Tuning.GUNS["petrel"]
		Dmg.blast(sim, owner, centre, "petrel", g.dn, g.rf, Tuning.MISSILE.selfScale, g.rf, events)


static func _inside(p: Vector3, map: GameMap) -> bool:
	return p.x >= map.bounds_min.x and p.y >= map.bounds_min.y and p.z >= map.bounds_min.z and p.x <= map.bounds_max.x and p.y <= map.bounds_max.y and p.z <= map.bounds_max.z

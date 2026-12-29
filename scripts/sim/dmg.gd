class_name Dmg
extends RefCounted
## Hitscan resolution, hit zones, damage falloff, armour, kills, blasts and regeneration (port of damage.ts).

const MAX_RAY := 300.0


static func falloff(gun_id: String, distance: float) -> float:
	var g: Dictionary = Tuning.GUNS[gun_id]
	if distance <= g.rn:
		return g.dn
	if distance >= g.rf:
		return g.df
	return g.dn + (g.df - g.dn) * (distance - g.rn) / (g.rf - g.rn)


static func zone_at_height(a: Actor, h: float) -> String:
	var top := Actor.body_height(a.stance)
	if h >= top - Tuning.BODY.headZone:
		return "head"
	var limb_top: float = Tuning.BODY.limbZoneStand if top == Tuning.BODY.standHeight else top * 0.5
	return "limb" if h < limb_top else "body"


## Slab test of one ray (unit or not; t in units of dir) against a box: {t, normal} or {}.
static func ray_box(origin: Vector3, dir: Vector3, box: PackedFloat64Array, max_t: float) -> Dictionary:
	var t_min := 0.0
	var t_max := max_t
	var normal := Vector3.UP
	for i in 3:
		var o := origin[i]
		var d := dir[i]
		if d == 0.0:
			if o < box[i] or o > box[i + 3]:
				return {}
		else:
			var t1: float = (box[i] - o) / d
			var t2: float = (box[i + 3] - o) / d
			if t1 > t2:
				var s := t1
				t1 = t2
				t2 = s
			if t1 > t_min:
				t_min = t1
				normal = Vector3.ZERO
				normal[i] = -1.0 if d > 0.0 else 1.0
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return {}
	return {"t": t_min, "normal": normal}


## The nearest thing a bullet meets: a map box or a living enemy. {t (metres), pos, normal, target (Actor or null), zone}.
static func trace_shot(shooter: Actor, origin: Vector3, dir: Vector3, actors: Array, map: GameMap) -> Dictionary:
	var best := {}
	var w := map.ray(origin, origin + dir * MAX_RAY)
	if not w.is_empty():
		best = {"t": w.t * MAX_RAY, "pos": w.position, "normal": w.normal, "target": null, "zone": ""}
	for a in actors:
		if not a.alive or a.id == shooter.id or a.team == shooter.team:
			continue
		var h := ray_box(origin, dir, a.box(), best.t if not best.is_empty() else INF)
		if not h.is_empty() and (best.is_empty() or h.t < best.t):
			var p: Vector3 = origin + dir * h.t
			best = {"t": h.t, "pos": p, "normal": h.normal, "target": a, "zone": zone_at_height(a, p.y - a.pos.y)}
	return best


static func gun_damage(gun_id: String, distance: float, zone: String) -> float:
	return falloff(gun_id, distance) * Tuning.ZONE_MULT[zone]


static func apply_shot_hit(sim: Sim, shooter: Actor, gun_id: String, hit: Dictionary, events: Array) -> void:
	var target: Actor = hit.target
	if target == null:
		events.append({"type": "hit", "tick": sim.tick, "actorId": shooter.id, "pos": hit.pos, "normal": hit.normal, "weapon": gun_id})
		return
	deal_damage(sim, shooter, target, gun_id, gun_damage(gun_id, hit.t, hit.zone), hit.zone, hit.pos, hit.normal, events)


## Damage a body hit (or helmeted head hit) of an armoured target does not take; wears the armour.
static func _absorb(target: Actor, gun_id: String, d: float, zone: String) -> float:
	if not Tuning.GUNS.has(gun_id) or not Tuning.GUNS[gun_id].has("pen"):
		return 0.0
	var g: Dictionary = Tuning.GUNS[gun_id]
	var covered := zone == "body" or (zone == "head" and target.helmet)
	if not covered or target.armour <= 0.0:
		return 0.0
	var absorbed := minf(d * (1.0 - g.pen), Tuning.ARMOUR.absorbCap * target.armour)
	target.armour -= Tuning.ARMOUR.wear * absorbed
	return absorbed


static func deal_damage(sim: Sim, shooter: Actor, target: Actor, gun_id: String, damage: float, zone: String, pos: Vector3, normal: Variant, events: Array) -> void:
	if sim.tick < target.protected_until:
		return
	var absorbed := _absorb(target, gun_id, damage, zone)
	var hp_loss := damage - absorbed
	target.hp -= hp_loss
	target.last_damage_tick = sim.tick
	var span := Tuning.ticks(Tuning.MATCH.assistWindow)
	target.damage_log = target.damage_log.filter(func(d: Dictionary) -> bool: return sim.tick - d.tick <= span)
	target.damage_log.append({"from": shooter.id, "tick": sim.tick, "amount": hp_loss})
	var hit := {"type": "hit", "tick": sim.tick, "actorId": shooter.id, "targetId": target.id, "pos": pos, "weapon": gun_id, "damage": hp_loss, "armourAbsorbed": absorbed, "zone": zone}
	if normal != null:
		hit["normal"] = normal
	events.append(hit)
	if target.hp > 0.0:
		return
	target.hp = 0.0
	target.alive = false
	target.death_tick = sim.tick
	target.vel = Vector3.ZERO
	target.deaths += 1
	if shooter.id != target.id:
		shooter.kills += 1
		sim.score[shooter.team] += 1
		_credit_assists(sim, shooter, target)
	target.damage_log = []
	events.append({"type": "kill", "tick": sim.tick, "actorId": shooter.id, "targetId": target.id, "weapon": gun_id, "zone": zone})


static func _credit_assists(sim: Sim, killer: Actor, victim: Actor) -> void:
	var dealt := {}
	var span := Tuning.ticks(Tuning.MATCH.assistWindow)
	for d in victim.damage_log:
		if d.from == killer.id or d.from == victim.id or sim.tick - d.tick > span:
			continue
		dealt[d.from] = dealt.get(d.from, 0.0) + d.amount
	for id in dealt:
		if dealt[id] >= Tuning.MATCH.assistDamage:
			var helper := sim.actor_by_id(id)
			if helper:
				helper.assists += 1


## One explosion: every living actor whose box centre is inside `radius` and seen from the centre takes damage * (1 - d / radius).
static func blast(sim: Sim, owner: Actor, centre: Vector3, weapon: String, damage: float, radius: float, self_scale: float, self_radius: float, events: Array) -> void:
	events.append({"type": "explosion", "tick": sim.tick, "actorId": owner.id, "pos": centre, "weapon": weapon, "radius": radius})
	for a in sim.all_actors():
		if not a.alive or sim.tick < a.protected_until or (a.team == owner.team and a.id != owner.id):
			continue
		if a.id == owner.id and self_scale == 0.0:
			continue
		var mid: Vector3 = a.centre()
		var d := mid.distance_to(centre)
		var lim := self_radius if a.id == owner.id else radius
		if d >= lim or not sim.map.segment_clear(centre, mid):
			continue
		var scale := self_scale if a.id == owner.id else 1.0
		deal_damage(sim, owner, a, weapon, damage * (1.0 - d / radius) * scale, "", centre, null, events)


## Health comes back 4 s after the last hit and is full again 2 s later.
static func regenerate(sim: Sim, a: Actor) -> void:
	if not a.alive or a.hp >= Tuning.HEALTH.max:
		return
	if sim.tick - a.last_damage_tick < Tuning.ticks(Tuning.HEALTH.regenDelay):
		return
	a.hp = minf(Tuning.HEALTH.max, a.hp + Tuning.HEALTH.max / Tuning.ticks(Tuning.HEALTH.regenFull))

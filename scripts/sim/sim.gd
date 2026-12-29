class_name Sim
extends RefCounted
## The match: actors, projectiles, rounds and money. A port of the web game's step() (state.ts, step.ts, match.ts).
## One call of step() is one 1/60 s tick; it returns the events of that tick.

var map: GameMap
var tick := 0
var phase := "live"                 # live, ended
var difficulty := "regular"
var rng := RandomNumberGenerator.new()
var score := {"A": 0, "B": 0}
var time_left := 0
var player: Actor
var bots: Array = []
var projectiles: Array = []
var clouds: Array = []
var guns: Array = []
var pickups: Array = []
var next_id := 2
var next_gun_id := 1
var next_pickup_id := 1
var rnd := {}                     # n, freeze, over (ticks), wins{A,B}, money, losses
var brains: Dictionary = {}         # bot id -> brain data (see Bots)
var bot_rng := RandomNumberGenerator.new()
var heard: Array = []               # last tick's events, read by the bots


static func create(p_map: GameMap, p_difficulty: String = "regular", seed_value: int = 1) -> Sim:
	var s := Sim.new()
	s.map = p_map
	s.difficulty = p_difficulty
	s.rng.seed = seed_value
	s.bot_rng.seed = seed_value ^ 0x9e3779b9
	var pads_a := s.pads("A")
	s.player = Actor.new(Actor.PLAYER_ID, "A", pads_a[0].pos, pads_a[0].yaw)
	s.player.name = "You"
	s.player.equip("p10", "")
	s.player.grenades = Tuning.GRENADES_START
	s.player.smokes = Tuning.SMOKE.start
	s.time_left = Tuning.ticks(Tuning.ROUNDS.time)
	s.rnd = {"n": 1, "freeze": Tuning.ticks(Tuning.ROUNDS.freeze), "over": 0, "wins": {"A": 0, "B": 0}, "money": Tuning.ROUNDS.start, "losses": 0}
	Bots.spawn_bots(s)
	return s


func rand() -> float:
	return rng.randf()


func pads(team: String) -> Array:
	return map.spawns.filter(func(p: Dictionary) -> bool: return p.team == team)


func all_actors() -> Array:
	return [player] + bots


func actor_by_id(id: int) -> Actor:
	if id == player.id:
		return player
	for b in bots:
		if b.id == id:
			return b
	return null


# ---------- the tick ----------

func step(frames: Dictionary) -> Array:
	var events: Array = []
	if phase != "live":
		return events
	tick += 1
	frames = _round_tick(frames, events)
	var actors := all_actors()
	Grenades.step_grenades(self, frames, events)
	Grenades.step_missiles(self, events)
	_expire_guns()
	for a in actors:
		if not a.alive:
			continue
		var frame: InputFrame = frames.get(a.id, a.input)
		var prev: int = a.input.buttons
		Weapons.tick_timers(a)
		Weapons.weapon_controls(self, a, frame, prev, events)
		Move.step(a, frame, actors, map)
		Weapons.weapon_fire(self, a, frame, prev, actors, events)
	for b in bots:
		if b.alive:
			Weapons.resupply_dry_ai(self, b)
	_drop_guns()
	for a in actors:
		Dmg.regenerate(self, a)
	_step_pickups(events)
	_step_refill(events)
	_check_round_end(events)
	heard = events
	return events


func _expire_guns() -> void:
	if not guns.is_empty():
		guns = guns.filter(func(g: Dictionary) -> bool: return tick - g.dropTick < Tuning.GUN_DROPS.lifeTicks)


func _drop_guns() -> void:
	var dead := all_actors().filter(func(o: Actor) -> bool: return not o.alive and o.death_tick == tick)
	dead.sort_custom(func(x: Actor, y: Actor) -> bool: return x.id < y.id)
	for a in dead:
		if a.weapon != "":
			Weapons.put_gun(self, {"weapon": a.weapon, "mag": a.mag, "reserve": a.reserve[a.slot], "pos": a.pos, "dropTick": tick})


## A new life or round start on a pad: everything resets, kills / deaths / assists and the guns carry over.
func respawn(a: Actor, pad: Dictionary, events: Array) -> void:
	var keep := {"kills": a.kills, "deaths": a.deaths, "assists": a.assists, "death_tick": a.death_tick,
		"grenades": a.grenades, "grenade_held": a.grenade_held, "smokes": a.smokes, "smoke_held": a.smoke_held, "name": a.name}
	var give: Dictionary = a.own_loadout if not a.own_loadout.is_empty() else a.loadout
	var fresh := Actor.new(a.id, a.team, pad.pos, pad.yaw)
	for prop in fresh.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			a.set(prop.name, fresh.get(prop.name))
	for k in keep:
		a.set(k, keep[k])
	if not give.is_empty():
		a.equip(give.primary, give.secondary, give.primary2)
	a.protected_until = tick + Tuning.ticks(Tuning.MATCH.spawnProtect) + 1
	events.append({"type": "spawn", "tick": tick, "actorId": a.id, "pos": pad.pos})


# ---------- rounds and money ----------

func _start_round(events: Array) -> void:
	rnd.n += 1
	rnd.freeze = Tuning.ticks(Tuning.ROUNDS.freeze)
	time_left = Tuning.ticks(Tuning.ROUNDS.time)
	guns = []
	pickups = []
	projectiles = []
	clouds = []
	var placed := {"A": 0, "B": 0}
	for a in all_actors():
		var team_pads := pads(a.team)
		var bot_own: Dictionary = a.own_loadout if (a.alive and a.id != Actor.PLAYER_ID) else {}
		if a.alive:
			a.own_loadout = {}
		elif a.id == Actor.PLAYER_ID:
			a.loadout = {"primary": "p10", "primary2": "", "secondary": ""}
			a.own_loadout = {}
		elif not a.own_loadout.is_empty():
			a.loadout = a.own_loadout
		var pad: Dictionary = team_pads[placed[a.team] % team_pads.size()]
		placed[a.team] += 1
		respawn(a, pad, events)
		a.own_loadout = bot_own
		a.protected_until = 0
		a.grenades = Tuning.GRENADES_START if a.id == Actor.PLAYER_ID else 0
		a.smokes = Tuning.SMOKE.start if a.id == Actor.PLAYER_ID else 0


func _round_tick(frames: Dictionary, events: Array) -> Dictionary:
	if rnd.over > 0:
		rnd.over -= 1
		if rnd.over == 0:
			_start_round(events)
			rnd.freeze -= 1
			return {}
	var f: Variant = frames.get(Actor.PLAYER_ID)
	if f != null and f.buy != "":
		buy_gun(f.buy)
	if rnd.freeze == 0:
		if rnd.over == 0 and time_left > 0:
			time_left -= 1
		return frames
	rnd.freeze -= 1
	var held := {}
	for a in all_actors():
		var src: InputFrame = frames.get(a.id, a.input)
		var c := src.copy()
		c.buttons = 0
		c.move_x = 0.0
		c.move_z = 0.0
		held[a.id] = c
	return held


func _check_round_end(events: Array) -> void:
	if phase != "live":
		return
	var me := player
	for ev in events:
		if ev.type == "kill" and ev.actorId == me.id and ev.targetId != me.id:
			var victim := actor_by_id(ev.targetId)
			if victim and victim.team != me.team:
				_pay(Tuning.ROUNDS.kill)
	if rnd.over > 0:
		return
	var a_n := 0
	var b_n := 0
	for o in all_actors():
		if o.alive:
			if o.team == "A":
				a_n += 1
			else:
				b_n += 1
	if time_left > 0 and a_n > 0 and b_n > 0:
		return
	var winner := "A" if a_n > b_n else ("B" if b_n > a_n else "draw")
	if winner != "draw":
		rnd.wins[winner] += 1
	if winner == me.team:
		_pay(Tuning.ROUNDS.win)
		rnd.losses = 0
	else:
		_pay(mini(Tuning.ROUNDS.lossMax, Tuning.ROUNDS.loss + Tuning.ROUNDS.lossStep * rnd.losses))
		rnd.losses += 1
	events.append({"type": "round_end", "tick": tick, "winner": winner, "wins": rnd.wins.duplicate(), "n": rnd.n})
	if rnd.wins.A < Tuning.ROUNDS.wins and rnd.wins.B < Tuning.ROUNDS.wins:
		rnd.over = Tuning.ticks(Tuning.ROUNDS.pause)
		return
	phase = "ended"
	events.append({"type": "match_end", "tick": tick, "winner": winner, "scores": rnd.wins.duplicate()})


func _pay(n: int) -> void:
	rnd.money = mini(Tuning.ROUNDS.max, rnd.money + n)


## Buying is open in the freeze and the first 15 s of a round, to a living player within 8 m of an own pad.
func buy_open() -> bool:
	if phase != "live" or not player.alive or rnd.over > 0:
		return false
	if rnd.freeze == 0 and Tuning.ticks(Tuning.ROUNDS.time) - time_left >= Tuning.ticks(Tuning.ROUNDS.buy):
		return false
	for s in map.spawns:
		if s.team == player.team and Vector2(s.pos.x - player.pos.x, s.pos.z - player.pos.z).length() <= Tuning.ROUNDS.buyRange:
			return true
	return false


## {money, main, side}: the match money and the bought guns the player holds.
func wallet() -> Dictionary:
	var l := player.loadout
	var main := ""
	var side := ""
	if not l.is_empty():
		for g in [l.primary, l.primary2, l.secondary]:
			if g == "":
				continue
			if not Tuning.PISTOLS.has(g):
				main = g
			elif g != "p10":
				side = g
	return {"money": rnd.money, "main": main, "side": side}


## "" when the buy is allowed, else the reason.
func buy_check(id: String) -> String:
	if id == "p10" or not Tuning.PRICES.has(id):
		return "not_for_sale"
	if not buy_open():
		return "not_in_window"
	var l := player.loadout
	if not l.is_empty() and [l.primary, l.primary2, l.secondary].has(id):
		return "owned"
	if rnd.money < Tuning.PRICES[id]:
		return "not_enough_money"
	return ""


func buy_gun(id: String) -> void:
	if buy_check(id) != "":
		return
	var p := player
	var w := wallet()
	rnd.money -= Tuning.PRICES[id]
	var pistol := Tuning.PISTOLS.has(id)
	var m: String = w.main if pistol else id
	var s: String = id if pistol else w.side
	var kept: Array = []
	for i in 3:
		if p.slot_gun(i) != "":
			kept.append({"gun": p.slot_gun(i), "mag": p.mag if i == p.slot else p.mags[i], "reserve": p.reserve[i]})
	var prim := m if m != "" else (s if s != "" else "p10")
	var sec := (s if s != "" else "p10") if m != "" else ""
	p.equip(prim, sec)
	p.mags[0] = p.mag
	for k in kept:
		for j in 3:
			if p.slot_gun(j) == k.gun:
				p.mags[j] = k.mag
				p.reserve[j] = k.reserve
	p.slot = 0 if p.slot_gun(0) == id else 2
	p.weapon = id
	p.mag = p.mags[p.slot]
	p.own_loadout = {}
	p.reloading = false
	p.reload_ticks = 0


## BL-217: the teammate the camera of a dead player follows.
func watch_target(current: int, next: bool) -> int:
	if player.alive:
		return 0
	var ids: Array = []
	for b in bots:
		if b.alive and b.team == player.team:
			ids.append(b.id)
	if ids.is_empty():
		return current
	if current != 0 and ids.has(current) and not next:
		return current
	for id in ids:
		if id > current:
			return id
	return ids[0]


# ---------- ammo: crates and the free refill ----------

func _step_refill(events: Array) -> void:
	var p := player
	if not p.alive:
		return
	for s in 3:
		var g := p.slot_gun(s)
		if g == "":
			continue
		var m: int = p.mag if s == p.slot else p.mags[s]
		if m > 0 or p.reserve[s] > 0:
			p.refill[s] = 0
		elif p.refill[s] == 0:
			p.refill[s] = Tuning.ticks(Tuning.AMMO.refillSeconds)
		else:
			p.refill[s] -= 1
			if p.refill[s] == 0:
				if s == p.slot:
					p.mag = Tuning.GUNS[g].mag
				else:
					p.mags[s] = Tuning.GUNS[g].mag
				p.reserve[s] = Tuning.GUNS[g].reserve
				events.append({"type": "refill", "tick": tick, "actorId": p.id, "weapon": g})


func _step_pickups(events: Array) -> void:
	var any_death := false
	for b in bots:
		if not b.alive and b.death_tick == tick:
			any_death = true
	if pickups.is_empty() and not any_death:
		return
	pickups = pickups.filter(func(c: Dictionary) -> bool: return tick - c.dropTick < Tuning.PICKUPS.lifeTicks)
	var p := player
	if p.alive:
		for crate in pickups.duplicate():
			if p.pos.distance_to(crate.pos) > Tuning.PICKUPS.radius + 1e-9:
				continue
			var gained := [0, 0, 0]
			var any := false
			for s in 3:
				if p.slot_gun(s) != "":
					gained[s] = maxi(0, mini(Tuning.AMMO.crateRounds, Tuning.AMMO.reserveCeiling - p.reserve[s]))
					any = any or gained[s] > 0
			if not any:
				continue
			for s in 3:
				p.reserve[s] += gained[s]
			pickups.erase(crate)
			events.append({"type": "pickup", "tick": tick, "actorId": p.id, "pos": crate.pos, "gained": gained})
	var self_killed := {}
	for e in events:
		if e.type == "kill" and e.actorId == e.targetId:
			self_killed[e.targetId] = true
	var dead_bots := bots.filter(func(b: Actor) -> bool: return not b.alive and b.death_tick == tick and b.team != p.team and not self_killed.has(b.id))
	dead_bots.sort_custom(func(x: Actor, y: Actor) -> bool: return x.id < y.id)
	for b in dead_bots:
		if pickups.size() >= Tuning.PICKUPS.max:
			pickups.pop_front()
		pickups.append({"id": next_pickup_id, "pos": b.pos, "dropTick": tick})
		next_pickup_id += 1

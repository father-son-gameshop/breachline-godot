class_name Weapons
extends RefCounted
## Guns: fire rate, magazine, reload, switch, ADS, spread and recoil (port of weapons.ts). Order per actor and tick:
## timers, weapon_controls (reload, switch, take), movement, weapon_fire.

const SLOT_KEYS := ["primary", "primary2", "secondary"]
static var _longest := -1


static func recoil_gate(gun_id: String) -> int:
	if _longest < 0:
		for id in Tuning.GUNS:
			if not Tuning.GUNS[id].has("missile"):
				_longest = maxi(_longest, Tuning.fire_interval(id))
	return mini(Tuning.fire_interval(gun_id), _longest)


static func tick_timers(a: Actor) -> void:
	if a.fire_lock > 0:
		a.fire_lock -= 1
	if a.slide_cooldown > 0:
		a.slide_cooldown -= 1
	if a.switch_lock > 0:
		a.switch_lock -= 1


static func mag_size(a: Actor) -> int:
	return Tuning.GUNS[a.weapon].mag


static func can_reload(a: Actor) -> bool:
	return a.weapon != "" and not a.reloading and a.switch_lock == 0 and a.mag < mag_size(a) and a.reserve[a.slot] > 0


## An AI actor with no round in either gun is resupplied 5 s after its last shot.
static func resupply_dry_ai(sim: Sim, a: Actor) -> void:
	var other := 2 if a.slot == 0 else 0
	var dry: bool = a.mag == 0 and a.reserve[a.slot] == 0 and a.mags[other] == 0 and a.reserve[other] == 0
	if dry and sim.tick - a.last_shot_tick >= Tuning.BOT.resupplyTicks:
		a.reserve = a.full_reserve()


static func spread_rad(a: Actor) -> float:
	if a.weapon == "":
		return 0.0
	var hip := deg_to_rad(Tuning.SPREAD_HIP_DEG[a.weapon])
	var s := hip * (1.0 + (Tuning.SPREAD_ADS_FACTOR - 1.0) * a.ads_t)
	return s if a.grounded else s * Tuning.SPREAD_AIR_FACTOR


static func zoom_of(a: Actor) -> float:
	return 1.0 + (Tuning.ADS_ZOOM[a.weapon] - 1.0) * a.ads_t if a.weapon != "" else 1.0


static func scope_shown(a: Actor) -> bool:
	return a.alive and a.ads and a.weapon != "" and Tuning.SCOPE_GUNS.has(a.weapon) and zoom_of(a) >= 0.95 * Tuning.ADS_ZOOM[a.weapon]


static func _draw_gun(a: Actor) -> void:
	a.reloading = false
	a.reload_ticks = 0
	a.ads_t = 0.0
	a.trigger_armed = false
	a.burst = 0
	a.switch_lock = Tuning.ticks(Tuning.SWITCH_TIME)
	a.fire_lock = maxi(a.fire_lock, a.switch_lock)


## The gun in reach of E: nearest dropped gun within 1.2 m (3D); not taken in its drop tick.
static func gun_in_reach(sim: Sim, a: Actor, tick: int = -1) -> Variant:
	if tick < 0:
		tick = sim.tick + 1
	if not a.alive or sim.phase != "live" or a.switch_lock > 0:
		return null
	var best: Variant = null
	var best_d: float = Tuning.GUN_DROPS.radius + 1e-9
	for g in sim.guns:
		var d: float = a.pos.distance_to(g.pos)
		if g.dropTick < tick and tick - g.dropTick < Tuning.GUN_DROPS.lifeTicks and ((best != null and d < best_d) or (best == null and d <= best_d)):
			best = g
			best_d = d
	return best


static func put_gun(sim: Sim, gun: Dictionary) -> void:
	if sim.guns.size() >= Tuning.GUN_DROPS.max:
		sim.guns.pop_front()
	gun["id"] = sim.next_gun_id
	sim.next_gun_id += 1
	sim.guns.append(gun)


static func _take_gun(sim: Sim, a: Actor, events: Array) -> void:
	var g: Variant = gun_in_reach(sim, a)
	if g == null:
		return
	if a.own_loadout.is_empty():
		a.own_loadout = a.loadout.duplicate()
	sim.guns = sim.guns.filter(func(o: Dictionary) -> bool: return o.id != g.id)
	put_gun(sim, {"weapon": a.weapon, "mag": a.mag, "reserve": a.reserve[a.slot], "pos": g.pos, "dropTick": sim.tick})
	a.loadout[SLOT_KEYS[a.slot]] = g.weapon
	a.weapon = g.weapon
	a.mag = g.mag
	a.reserve[a.slot] = g.reserve
	a.refill[a.slot] = 0
	_draw_gun(a)
	events.append({"type": "gun_pickup", "tick": sim.tick, "actorId": a.id, "weapon": g.weapon, "pos": g.pos})


static func weapon_controls(sim: Sim, a: Actor, frame: InputFrame, prev: int, events: Array) -> void:
	if a.weapon == "" or a.loadout.is_empty():
		return
	var pressed := frame.buttons & ~prev
	var edge := func(n: String) -> bool: return (pressed & InputFrame.mask(n)) != 0
	var gun: Dictionary = Tuning.GUNS[a.weapon]
	var by_shell: bool = gun.has("pellets")
	var fire_held := (frame.buttons & InputFrame.mask("fire")) != 0
	var can_shoot: bool = a.fire_lock == 0 and not a.sprinting and a.switch_lock == 0
	if by_shell and a.reloading and a.mag >= 1 and fire_held and can_shoot:
		a.reloading = false
		a.reload_ticks = 0

	if a.reloading:
		a.reload_ticks -= 1
		if a.reload_ticks <= 0:
			var take: int = mini(1, a.reserve[a.slot]) if by_shell else mini(mag_size(a) - a.mag, a.reserve[a.slot])
			a.mag += take
			a.reserve[a.slot] -= take
			if by_shell and a.mag < mag_size(a) and a.reserve[a.slot] > 0:
				a.reload_ticks = Tuning.ticks(gun.reload)
			else:
				a.reloading = false
				a.reload_ticks = 0
				events.append({"type": "reload", "tick": sim.tick, "actorId": a.id, "weapon": a.weapon, "done": true})

	var want := 0 if edge.call("weapon1") else (1 if edge.call("weapon2") else (2 if edge.call("weapon3") else -1))
	if want >= 0:
		var g := a.slot_gun(want)
		if g != "" and want != a.slot:
			a.mags[a.slot] = a.mag
			a.mag = a.mags[want]
			a.slot = want
			a.weapon = g
			_draw_gun(a)

	if edge.call("interact"):
		_take_gun(sim, a, events)

	if (edge.call("reload") or (fire_held and a.mag == 0 and can_shoot)) and can_reload(a):
		a.reloading = true
		a.trigger_armed = false
		a.reload_ticks = Tuning.ticks(Tuning.GUNS[a.weapon].reload)
		Move.end_sprint(a)
		events.append({"type": "reload", "tick": sim.tick, "actorId": a.id, "weapon": a.weapon, "done": false})


static func weapon_fire(sim: Sim, a: Actor, frame: InputFrame, prev: int, actors: Array, events: Array) -> void:
	var gun: Variant = Tuning.GUNS[a.weapon] if a.weapon != "" else null
	var fire_mask := InputFrame.mask("fire")
	var held := (frame.buttons & fire_mask) != 0
	var pressed_fire := held and (prev & fire_mask) == 0
	var since := sim.tick - a.last_shot_tick

	if gun == null or since > recoil_gate(a.weapon):
		var step := deg_to_rad(Tuning.RECOIL_RECOVER_DEG) * Tuning.DT
		a.recoil_yaw = move_toward(a.recoil_yaw, 0.0, step)
		a.recoil_pitch = move_toward(a.recoil_pitch, 0.0, step)
	if since > Tuning.ticks(Tuning.RECOIL_RESET_DELAY):
		a.burst = 0
	_set_aim(a)

	if gun != null:
		if gun.rpm == 0:
			if not held:
				a.trigger_armed = false
			elif pressed_fire and not a.reloading:
				a.trigger_armed = true
		var wants: bool = held if gun.rpm > 0 else a.trigger_armed
		if wants and a.fire_lock == 0 and not a.sprinting and not a.reloading and a.switch_lock == 0 and a.mag > 0:
			_shoot(sim, a, a.weapon, actors, events)
			if gun.rpm == 0:
				a.trigger_armed = false
			_set_aim(a)
		var ads_ticks := maxi(1, Tuning.ticks(gun.ads))
		a.ads_t = clampf(a.ads_t + (1.0 if a.ads else -1.0) / ads_ticks, 0.0, 1.0)
	else:
		a.ads_t = 0.0


static func _set_aim(a: Actor) -> void:
	a.aim_yaw = a.yaw + a.recoil_yaw
	a.aim_pitch = clampf(a.pitch + a.recoil_pitch, -Tuning.MOVE.maxPitch, Tuning.MOVE.maxPitch)


static func dir_of(yaw: float, pitch: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


static func _shoot(sim: Sim, a: Actor, gun_id: String, actors: Array, events: Array) -> void:
	var gun: Dictionary = Tuning.GUNS[gun_id]
	var radius := spread_rad(a) * sqrt(sim.rand())
	var ang := TAU * sim.rand()
	var yaw := a.aim_yaw + radius * cos(ang)
	var pitch := a.aim_pitch + radius * sin(ang)
	var dir := dir_of(yaw, pitch)
	var origin := a.eye()
	a.mag -= 1
	a.fire_lock = Tuning.fire_interval(gun_id)
	a.last_shot_tick = sim.tick
	events.append({"type": "shot", "tick": sim.tick, "actorId": a.id, "pos": origin, "weapon": gun_id, "dir": dir})
	if gun.has("missile"):
		Grenades.launch_missile(sim, a, origin, dir)
	else:
		var targets: Array = actors.filter(func(x: Actor) -> bool: return sim.tick >= x.protected_until)
		if gun.has("pellets"):
			var cone := deg_to_rad(gun.coneDeg * 0.5)
			for p in gun.pellets:
				var r := cone * sqrt(sim.rand())
				var th := TAU * sim.rand()
				var hit := Dmg.trace_shot(a, origin, dir_of(yaw + r * cos(th), pitch + r * sin(th)), targets, sim.map)
				if not hit.is_empty():
					Dmg.apply_shot_hit(sim, a, gun_id, hit, events)
		else:
			var hit2 := Dmg.trace_shot(a, origin, dir, targets, sim.map)
			if not hit2.is_empty():
				Dmg.apply_shot_hit(sim, a, gun_id, hit2, events)
	var pat := Tuning.recoil_pattern(gun_id)
	var kick: Array = pat[a.burst] if a.burst < pat.size() else ([0.0, 0.05 * pat[0][1] / 0.28] if pat.size() > 1 else pat[0])
	var wob: float = Tuning.RECOIL_WOBBLE[gun_id]
	a.burst += 1
	a.recoil_yaw += deg_to_rad(kick[0] + wob * (2.0 * sim.rand() - 1.0))
	a.recoil_pitch += deg_to_rad(kick[1] + wob * (2.0 * sim.rand() - 1.0))

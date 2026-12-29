class_name Move
extends RefCounted
## Movement of one actor per tick: a port of the web game's movement.ts. Axis-aligned boxes only, no physics engine.
## Axes: +x east, +y up, -z north; yaw 0 faces -z, positive yaw turns left.

const EPS := 1e-6
const HALF := 0.3


static func yaw_forward(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


static func yaw_right(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


static func _ov_axis(a: PackedFloat64Array, b: PackedFloat64Array, i: int) -> bool:
	return a[i] < b[i + 3] - EPS and a[i + 3] > b[i] + EPS


static func _overlaps(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
	return _ov_axis(a, b, 0) and _ov_axis(a, b, 1) and _ov_axis(a, b, 2)


static func _shift(body: PackedFloat64Array, axis: int, d: float) -> void:
	body[axis] += d
	body[axis + 3] += d


## Largest move along x (0) or z (2) before the body meets a box face.
static func _sweep(body: PackedFloat64Array, axis: int, d: float, blockers: Array) -> Array:
	var other := 2 if axis == 0 else 0
	var allowed := d
	var hit: Variant = null
	for b in blockers:
		if not _ov_axis(body, b, 1) or not _ov_axis(body, b, other):
			continue
		if d > 0.0:
			var gap: float = b[axis] - body[axis + 3]
			if gap >= -EPS and gap < allowed:
				allowed = maxf(gap, 0.0)
				hit = b
		else:
			var gap2: float = b[axis + 3] - body[axis]
			if gap2 <= EPS and gap2 > allowed:
				allowed = minf(gap2, 0.0)
				hit = b
	return [allowed, hit]


## Moves along one horizontal axis; steps up onto an edge of at most 0.35 m when grounded. True if blocked.
static func _move_axis(body: PackedFloat64Array, axis: int, d: float, grounded: bool, blockers: Array) -> bool:
	var remaining := d
	for attempt in 2:
		var r := _sweep(body, axis, remaining, blockers)
		_shift(body, axis, r[0])
		remaining -= r[0]
		if r[1] == null or absf(remaining) < EPS:
			return absf(remaining) >= EPS
		var rise: float = (r[1] as PackedFloat64Array)[4] - body[1]
		if not grounded or rise <= EPS or rise > Tuning.MOVE.stepUp + 1e-9:
			return true
		var raised := body.duplicate()
		_shift(raised, 1, rise)
		for b in blockers:
			if _overlaps(raised, b):
				return true
		_shift(body, 1, rise)
	return true


static func _support_top(body: PackedFloat64Array, blockers: Array, floor_y: float) -> float:
	var top := floor_y
	for b in blockers:
		if b[4] <= body[1] + EPS and _ov_axis(body, b, 0) and _ov_axis(body, b, 2):
			top = maxf(top, b[4])
	return top


static func end_sprint(a: Actor, exempt_fire_lock: bool = false) -> void:
	if not a.sprinting:
		return
	a.sprinting = false
	if not exempt_fire_lock:
		a.fire_lock = Tuning.ticks(Tuning.MOVE.sprintFireDelay)


static func _end_slide(a: Actor) -> void:
	a.stance = "crouch"
	a.slide_cooldown = Tuning.ticks(Tuning.MOVE.slideCooldown)


## Advances one actor by one tick of the given frame. `others` block each other.
static func step(a: Actor, frame: InputFrame, others: Array, map: GameMap) -> void:
	var dt := Tuning.DT
	var mv: Dictionary = Tuning.MOVE
	var reach := HALF + 1.0 + dt * (Vector2(a.vel.x, a.vel.z).length() + 10.0)
	var blockers: Array = map.boxes_near(a.pos.x - reach, a.pos.z - reach, a.pos.x + reach, a.pos.z + reach)
	for o in others:
		if o.alive and o.id != a.id and absf(o.pos.x - a.pos.x) <= reach + HALF and absf(o.pos.z - a.pos.z) <= reach + HALF:
			blockers.append(o.box())
	var pressed := frame.buttons & ~a.input.buttons
	var held := func(n: String) -> bool: return (frame.buttons & InputFrame.mask(n)) != 0
	var edge := func(n: String) -> bool: return (pressed & InputFrame.mask(n)) != 0
	a.input = frame.copy()
	a.yaw = frame.yaw
	a.pitch = clampf(frame.pitch, -mv.maxPitch, mv.maxPitch)

	var in_len := Vector2(frame.move_x, frame.move_z).length()
	var has_input := in_len > 1e-6
	var h_speed := Vector2(a.vel.x, a.vel.z).length()
	var crouch_held: bool = held.call("crouch")
	var stand_room := func() -> bool:
		var sb := a.box_for("stand")
		for b in blockers:
			if _overlaps(sb, b):
				return false
		return true

	if a.sprinting and (not has_input or edge.call("fire") or edge.call("ads")):
		end_sprint(a)
	if edge.call("sprintToggle"):
		var ads_wanted: bool = held.call("ads") and not a.reloading and a.switch_lock == 0
		if a.sprinting:
			end_sprint(a)
		elif a.grounded and has_input and a.stance == "stand" and not crouch_held and not ads_wanted and not a.reloading and a.switch_lock == 0:
			a.sprinting = true

	var slide_total := Tuning.ticks(mv.slideDuration)
	if a.stance == "slide" and (edge.call("jump") or not crouch_held or a.slide_ticks >= slide_total or not a.grounded):
		_end_slide(a)
	if edge.call("crouch") and a.stance != "slide":
		if a.sprinting and a.grounded and h_speed >= mv.slideMinSpeed and a.slide_cooldown == 0:
			a.stance = "slide"
			a.slide_ticks = 0
			a.slide_dir = Vector2(a.vel.x, a.vel.z) / h_speed
			end_sprint(a, true)
		elif a.sprinting:
			end_sprint(a)

	a.ads = held.call("ads") and not a.sprinting and not a.reloading and a.switch_lock == 0

	if edge.call("jump") and a.grounded and (a.stance == "stand" or stand_room.call()):
		a.vel.y = mv.jumpSpeed
		a.grounded = false
		a.stance = "air"

	if a.stance == "slide":
		var speed: float = mv.slideStartSpeed + (mv.slideEndSpeed - mv.slideStartSpeed) * (float(a.slide_ticks) / slide_total)
		a.vel.x = a.slide_dir.x * speed
		a.vel.z = a.slide_dir.y * speed
		a.slide_ticks += 1
	else:
		var fw := yaw_forward(frame.yaw)
		var rt := yaw_right(frame.yaw)
		var w := Vector2(fw.x * frame.move_z + rt.x * frame.move_x, fw.y * frame.move_z + rt.y * frame.move_x)
		if has_input:
			w = w.normalized()
		var target: float = mv.sprint if a.sprinting else mv.walk + (mv.adsWalk - mv.walk) * a.ads_t
		if a.stance == "crouch" or (a.grounded and crouch_held):
			target = minf(target, mv.crouch)
		if a.grounded:
			var t := w * target if has_input else Vector2.ZERO
			var d := t - Vector2(a.vel.x, a.vel.z)
			var dist := d.length()
			var rate: float = mv.groundDecel if (not has_input or target < h_speed) else mv.groundAccel
			var max_step := rate * dt
			if dist <= max_step:
				a.vel.x = t.x
				a.vel.z = t.y
			else:
				a.vel.x += d.x / dist * max_step
				a.vel.z += d.y / dist * max_step
		elif has_input:
			var add := target - (a.vel.x * w.x + a.vel.z * w.y)
			if add > 0.0:
				var inc := minf(mv.groundAccel * mv.airAccelFactor * dt, add)
				a.vel.x += w.x * inc
				a.vel.z += w.y * inc

	var body := a.box()
	if _move_axis(body, 0, a.vel.x * dt, a.grounded, blockers):
		a.vel.x = 0.0
	if _move_axis(body, 2, a.vel.z * dt, a.grounded, blockers):
		a.vel.z = 0.0

	var floor_y := map.bounds_min.y
	if a.grounded:
		var drop := body[1] - _support_top(body, blockers, floor_y)
		if drop > EPS:
			var moved := absf(body[0] + HALF - a.pos.x) > EPS or absf(body[2] + HALF - a.pos.z) > EPS
			if moved and drop <= mv.stepUp + 1e-9:
				_shift(body, 1, -drop)
				a.vel.y = 0.0
			else:
				a.grounded = false
				a.vel.y = 0.0
	if not a.grounded:
		var dy: float = a.vel.y * dt - 0.5 * mv.gravity * dt * dt
		a.vel.y -= mv.gravity * dt
		var allowed := dy
		if dy > 0.0:
			for b in blockers:
				if not _ov_axis(body, b, 0) or not _ov_axis(body, b, 2):
					continue
				var gap: float = b[1] - body[4]
				if gap >= -EPS and gap < allowed:
					allowed = maxf(gap, 0.0)
			if allowed < dy:
				a.vel.y = 0.0
		else:
			allowed = maxf(dy, floor_y - body[1])
			for b in blockers:
				if not _ov_axis(body, b, 0) or not _ov_axis(body, b, 2):
					continue
				var gap2: float = b[4] - body[1]
				if gap2 <= EPS and gap2 > allowed:
					allowed = minf(gap2, 0.0)
			if allowed > dy:
				a.grounded = true
				a.vel.y = 0.0
		_shift(body, 1, allowed)

	var cx := clampf((body[0] + body[3]) * 0.5, map.bounds_min.x + HALF, map.bounds_max.x - HALF)
	var cz := clampf((body[2] + body[5]) * 0.5, map.bounds_min.z + HALF, map.bounds_max.z - HALF)
	if cx != (body[0] + body[3]) * 0.5:
		a.vel.x = 0.0
	if cz != (body[2] + body[5]) * 0.5:
		a.vel.z = 0.0
	a.pos = Vector3(cx, body[1], cz)

	if a.stance == "slide" and not a.grounded:
		_end_slide(a)
	if not a.grounded:
		a.stance = "air"
	elif a.stance != "slide":
		var want_crouch: bool = crouch_held or (a.stance == "crouch" and not stand_room.call())
		a.stance = "crouch" if want_crouch else "stand"

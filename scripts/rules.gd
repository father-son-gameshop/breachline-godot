class_name Rules
extends RefCounted
## Game numbers and the small pieces of maths that the tests check. Metres and seconds.

const GRAVITY := 20.0
const JUMP_HEIGHT := 1.25
const CRATE_HEIGHT := 1.1
const WALK_SPEED := 4.0
const RUN_SPEED := 6.5
const STEP_STRIDE := 1.9          # metres walked per step sound
const PLAYER_HP := 100.0
const BODY_DAMAGE := 27.0
const HEAD_DAMAGE := 100.0
const GRENADE_LETHAL_M := 4.0
const GRENADE_REACH_M := 12.0
const GRENADE_FUSE := 2.5


## Highest point of a jump with the engine's stepping: gravity first, then move (one step per physics tick).
static func apex_height(v0: float, dt: float) -> float:
	var y := 0.0
	var v := v0
	var top := 0.0
	while v > 0.0:
		v -= GRAVITY * dt
		y += v * dt
		top = maxf(top, y)
	return top


## Launch speed that makes the stepped jump reach exactly JUMP_HEIGHT (found by bisection).
static func jump_speed(dt: float) -> float:
	var lo := 0.0
	var hi := 20.0
	for i in 40:
		var mid := (lo + hi) * 0.5
		if apex_height(mid, dt) < JUMP_HEIGHT:
			lo = mid
		else:
			hi = mid
	return hi


## Frag damage by distance: lethal up to 4 m, falling in a straight line to nothing at 12 m.
static func grenade_damage(dist: float) -> float:
	if dist <= GRENADE_LETHAL_M:
		return 100.0
	if dist >= GRENADE_REACH_M:
		return 0.0
	return 100.0 * (GRENADE_REACH_M - dist) / (GRENADE_REACH_M - GRENADE_LETHAL_M)


## How far a sound carries for soldiers listening (metres).
static func step_noise_radius(running: bool) -> float:
	return 20.0 if running else 9.0

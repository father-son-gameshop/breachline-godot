class_name Tuning
extends RefCounted
## Every tunable number, ported from the web game's src/sim/tuning.ts (the specs there win).
## Seconds, metres; the sim converts seconds to ticks with ticks().

const TICK_RATE := 60
const DT := 1.0 / 60.0

static func ticks(seconds: float) -> int:
	return roundi(seconds * TICK_RATE)

const MOVE := {
	"walk": 4.5, "sprint": 6.5, "crouch": 2.2, "adsWalk": 2.7, "groundAccel": 40.0, "groundDecel": 50.0,
	"airAccelFactor": 0.3, "slideMinSpeed": 6.0, "slideStartSpeed": 8.0, "slideEndSpeed": 2.2,
	"slideDuration": 0.6, "slideCooldown": 1.0, "sprintFireDelay": 0.15, "jumpSpeed": 7.1,
	"gravity": 20.0, "stepUp": 0.35, "maxPitch": 1.5,
}
const BODY := {"width": 0.6, "standHeight": 1.8, "crouchHeight": 1.2, "eyeStand": 1.65, "eyeCrouch": 1.05, "headZone": 0.25, "limbZoneStand": 0.9}
const HEALTH := {"max": 100.0, "regenDelay": 4.0, "regenFull": 2.0}
const ARMOUR := {"start": 100.0, "wear": 0.5, "absorbCap": 2.0}
const ZONE_MULT := {"head": 4.0, "body": 1.0, "limb": 0.75}

## Guns: damageNear/Far over rangeNear/Far, rpm (0 = semi-auto), mag, reserve, reload s, ads s, pen, pellets, coneDeg.
const GUNS := {
	"kestrel": {"dn": 30, "df": 22, "rn": 25, "rf": 45, "rpm": 750, "mag": 30, "reload": 2.2, "ads": 0.25, "pen": 0.7, "reserve": 90},
	"hornet": {"dn": 25, "df": 13, "rn": 12, "rf": 25, "rpm": 900, "mag": 32, "reload": 1.9, "ads": 0.18, "pen": 0.6, "reserve": 96},
	"breaker12": {"dn": 21, "df": 8, "rn": 8, "rf": 14, "rpm": 70, "mag": 6, "reload": 0.5, "ads": 0.22, "pen": 0.8, "reserve": 24, "pellets": 8, "coneDeg": 5.0},
	"longwatch": {"dn": 103, "df": 103, "rn": 0, "rf": 0, "rpm": 45, "mag": 5, "reload": 3.0, "ads": 0.45, "pen": 0.975, "reserve": 15},
	"p10": {"dn": 34, "df": 25, "rn": 10, "rf": 20, "rpm": 0, "mag": 12, "reload": 1.4, "ads": 0.15, "pen": 0.5, "reserve": 36},
	"harrier": {"dn": 48, "df": 40, "rn": 30, "rf": 60, "rpm": 300, "mag": 15, "reload": 2.4, "ads": 0.3, "pen": 0.85, "reserve": 45},
	"gannet": {"dn": 34, "df": 26, "rn": 20, "rf": 40, "rpm": 500, "mag": 60, "reload": 4.2, "ads": 0.35, "pen": 0.8, "reserve": 120},
	"wren": {"dn": 30, "df": 18, "rn": 15, "rf": 30, "rpm": 620, "mag": 20, "reload": 1.6, "ads": 0.12, "pen": 0.6, "reserve": 60},
	"hailstone": {"dn": 83, "df": 83, "rn": 40, "rf": 80, "rpm": 900, "mag": 100, "reload": 3.0, "ads": 0.25, "pen": 0.8, "reserve": 200},
	"ak47": {"dn": 50, "df": 38, "rn": 25, "rf": 50, "rpm": 600, "mag": 50, "reload": 2.5, "ads": 0.28, "pen": 0.775, "reserve": 150},
	"glock18": {"dn": 30, "df": 22, "rn": 10, "rf": 20, "rpm": 0, "mag": 20, "reload": 2.3, "ads": 0.15, "pen": 0.47, "reserve": 60},
	"deagle": {"dn": 75, "df": 55, "rn": 12, "rf": 28, "rpm": 0, "mag": 7, "reload": 2.2, "ads": 0.2, "pen": 0.93, "reserve": 21, "semiInterval": 0.23},
	"awp": {"dn": 115, "df": 115, "rn": 0, "rf": 0, "rpm": 41, "mag": 5, "reload": 3.7, "ads": 0.5, "pen": 0.975, "reserve": 10},
	"aug": {"dn": 27, "df": 20, "rn": 25, "rf": 50, "rpm": 600, "mag": 30, "reload": 3.0, "ads": 0.3, "pen": 0.9, "reserve": 90},
	"p90": {"dn": 24, "df": 12, "rn": 10, "rf": 22, "rpm": 855, "mag": 50, "reload": 3.3, "ads": 0.15, "pen": 0.69, "reserve": 100},
	"xm1014": {"dn": 19, "df": 9, "rn": 6, "rf": 13, "rpm": 170, "mag": 7, "reload": 0.5, "ads": 0.22, "pen": 0.8, "reserve": 32, "pellets": 6, "coneDeg": 6.0},
	"m249": {"dn": 29, "df": 22, "rn": 20, "rf": 42, "rpm": 750, "mag": 100, "reload": 5.7, "ads": 0.4, "pen": 0.8, "reserve": 200},
	"petrel": {"dn": 200, "df": 0, "rn": 0, "rf": 7, "rpm": 18, "mag": 2, "reload": 3.0, "ads": 0.35, "reserve": 4, "missile": true},
}
const GUN_NAMES := {
	"kestrel": "Kestrel", "hornet": "Hornet", "breaker12": "Breaker-12", "longwatch": "Longwatch", "p10": "P-10",
	"harrier": "Harrier", "gannet": "Gannet", "wren": "Wren", "petrel": "Petrel", "hailstone": "Hailstone", "ak47": "AK-47",
	"glock18": "Glock-18", "deagle": "Desert Eagle", "awp": "AWP", "aug": "AUG", "p90": "P90", "xm1014": "XM1014", "m249": "M249",
}
## Class of each gun: decides the first-person model and the sounds.
const GUN_CLASS := {
	"kestrel": "rifle", "ak47": "rifle", "aug": "rifle", "harrier": "marksman", "longwatch": "sniper", "awp": "sniper",
	"hornet": "smg", "wren": "smg", "p90": "smg", "breaker12": "shotgun", "xm1014": "shotgun",
	"gannet": "lmg", "m249": "lmg", "hailstone": "lmg", "p10": "pistol", "glock18": "pistol", "deagle": "pistol", "petrel": "launcher",
}
const ADS_ZOOM := {"kestrel": 2.0, "hornet": 1.8, "breaker12": 1.5, "longwatch": 6.0, "p10": 1.5, "harrier": 3.0, "gannet": 2.0, "wren": 1.6, "petrel": 1.5, "hailstone": 1.8, "ak47": 2.0, "glock18": 1.5, "deagle": 1.5, "awp": 6.0, "aug": 3.0, "p90": 1.7, "xm1014": 1.5, "m249": 2.0}
const SCOPE_GUNS := ["longwatch", "harrier", "awp", "aug"]
const SEMI_MIN_INTERVAL := 0.15
const SWITCH_TIME := 0.4
const SPREAD_ADS_FACTOR := 0.03
const SPREAD_AIR_FACTOR := 3.0
const SPREAD_HIP_DEG := {"kestrel": 1.5, "hornet": 1.8, "breaker12": 2.4, "longwatch": 3.0, "p10": 1.1, "harrier": 2.2, "gannet": 2.4, "wren": 1.6, "petrel": 1.0, "hailstone": 2.0, "ak47": 1.6, "glock18": 1.2, "deagle": 1.4, "awp": 3.0, "aug": 1.4, "p90": 1.7, "xm1014": 2.4, "m249": 2.6}

const RECOIL_RECOVER_DEG := 10.0
const RECOIL_RESET_DELAY := 0.3
const RECOIL_WOBBLE := {"kestrel": 0.04, "hornet": 0.05, "breaker12": 0.07, "longwatch": 0.06, "p10": 0.06, "harrier": 0.05, "gannet": 0.05, "wren": 0.04, "petrel": 0.06, "hailstone": 0.05, "ak47": 0.06, "glock18": 0.06, "deagle": 0.07, "awp": 0.06, "aug": 0.04, "p90": 0.04, "xm1014": 0.07, "m249": 0.05}

const FRAG := {"damageNear": 150.0, "radius": 12.0, "fuse": 2.5, "selfRadius": 12.0, "throwSpeed": 60.0, "gravity": 20.0, "bounce": 0.4, "restSpeed": 0.5}
const SMOKE := {"start": 30, "fuse": 1.5, "throwSpeed": 25.0, "radius": 4.0, "lift": 1.5, "duration": 18.0}
const GRENADES_START := 20
const MISSILE := {"speed": 30.0, "fuseTicks": 300, "muzzle": 0.5, "backOff": 0.1, "selfScale": 0.5}

const PICKUPS := {"radius": 1.2, "lifeTicks": 1800, "max": 8}
const GUN_DROPS := {"radius": 1.2, "lifeTicks": 1800, "max": 16}
const AMMO := {"refillSeconds": 20.0, "reserveCeiling": 1000, "crateRounds": 500}
const WORLD := {"floorHeight": 3.4, "slab": 0.2}
const MATCH := {"spawnSafeRange": 15.0, "assistDamage": 20.0, "assistWindow": 5.0, "spawnProtect": 3.0}
const ROUNDS := {"wins": 8, "time": 105.0, "pause": 3.0, "freeze": 10.0, "buy": 15.0, "buyRange": 8.0,
	"start": 800, "kill": 300, "win": 3250, "loss": 1400, "lossStep": 500, "lossMax": 2900, "max": 16000}
const PRICES := {"p10": 0, "glock18": 1650, "breaker12": 1850, "xm1014": 2050, "p90": 2400, "hornet": 2650, "wren": 2850, "awp": 3600,
	"longwatch": 3650, "deagle": 3850, "aug": 3950, "kestrel": 4100, "harrier": 4250, "gannet": 4300, "m249": 4600, "ak47": 6650,
	"hailstone": 14500, "petrel": 14500}
const PISTOLS := ["p10", "glock18", "deagle"]
const FEEDBACK := {"hitmarker": 0.15, "killmarker": 0.35, "arc": 1.0, "muzzleFlash": 0.05, "maxHoles": 64}
const KILL_FEED := {"lines": 5, "life": 5.0}
const DEATH := {"body": 2.0, "fade": 0.5, "fall": 0.35}
const RADAR := {"cell": 3.0, "defaultRange": 20.0, "minRange": 20.0, "maxRange": 80.0, "wallTop": 1.5}

const BOT := {
	"viewCone": 110.0, "hearRange": 40.0, "retreatHp": 35.0, "loseSightTicks": 180, "seekTime": 5.0,
	"primaries": ["kestrel", "hornet", "breaker12", "longwatch", "harrier", "gannet", "wren", "aug", "p90", "xm1014", "m249"],
	"secondary": "p10", "nameA": "Meridian", "nameB": "Ashfall",
	"adsDistance": 10.0, "coverRange": 8.0, "coverRadius": 1.0, "retargetTicks": 30,
	"fireRange": 30.0, "closeMargin": 2.0, "engageStop": 22.0, "nearView": 8.0, "nearReact": 0.15, "nearReactRange": 10.0,
	"nearTurn": 2.5, "nearPrefer": 8.0, "cornerRange": 8.0, "swapRange": 8.0, "holdCap": 10.0, "advanceTime": 6.0,
	"advanceStop": 15.0, "standRadius": 1.5, "seekArrive": 2.0, "seekDeaf": 3.0, "strafeMin": 1.0, "strafeMax": 2.0,
	"aimShrinkTo": 0.3, "aimShrinkTime": 1.5, "fireAlignDeg": 2.0, "burstMin": 4, "burstMax": 8,
	"burstPauseMin": 0.25, "burstPauseMax": 0.6, "arriveDist": 0.7, "holdDist": 1.5, "snapHeight": 0.9,
	"stuckTicks": 20, "sidestepTicks": 30, "giveWayDist": 1.2, "resupplyTicks": 300,
}
const DIFFICULTY := {
	"recruit": {"reaction": 0.6, "aimErrorDeg": 6.0, "turnRateDeg": 90.0},
	"regular": {"reaction": 0.35, "aimErrorDeg": 3.5, "turnRateDeg": 180.0},
	"veteran": {"reaction": 0.2, "aimErrorDeg": 1.5, "turnRateDeg": 300.0},
}
const SAME_LEVEL := 1.0

# ---- derived helpers ----

static func gun(id: String) -> Dictionary:
	return GUNS[id]


## Ticks between two shots of a gun.
static func fire_interval(id: String) -> int:
	var g: Dictionary = GUNS[id]
	if g.rpm > 0:
		return roundi(3600.0 / g.rpm)
	return ticks(g.get("semiInterval", SEMI_MIN_INTERVAL))


const _KESTREL_SPRAY := [
	[0, 0.28], [0.02, 0.31], [0.04, 0.33], [0.06, 0.34], [0.06, 0.36], [0.07, 0.37], [0.07, 0.39], [0.06, 0.40], [0.05, 0.42], [0.05, 0.43],
	[-0.12, 0.39], [-0.30, 0.38], [-0.48, 0.36], [-0.60, 0.35], [-0.67, 0.34], [-0.73, 0.32], [-0.73, 0.31], [-0.67, 0.30], [-0.60, 0.28], [-0.54, 0.27],
	[-0.42, 0.25], [-0.30, 0.24], [-0.12, 0.23], [0.12, 0.23], [0.36, 0.22], [0.54, 0.21], [0.67, 0.20], [0.73, 0.19], [0.67, 0.18], [0.60, 0.18],
]
const _AK_SPRAY := [
	[0, 0.30], [0.03, 0.39], [0.04, 0.40], [0.07, 0.42], [0.07, 0.44], [0.08, 0.46], [0.08, 0.48], [0.07, 0.49], [0.05, 0.51], [0.05, 0.53],
	[-0.14, 0.48], [-0.34, 0.46], [-0.55, 0.45], [-0.69, 0.43], [-0.76, 0.41], [-0.82, 0.40], [-0.82, 0.38], [-0.76, 0.36], [-0.69, 0.34], [-0.62, 0.33],
	[-0.48, 0.31], [-0.34, 0.30], [-0.14, 0.29], [0.14, 0.28], [0.41, 0.27], [0.62, 0.25], [0.76, 0.24], [0.82, 0.23], [0.76, 0.22], [0.69, 0.21],
]
static var _patterns: Dictionary = {}


static func _spray_of(first_kick: float, length: int) -> Array:
	var out: Array = []
	for i in mini(length, _KESTREL_SPRAY.size()):
		var k: Array = _KESTREL_SPRAY[i]
		out.append([roundf(k[0] * first_kick * 1000.0 / 0.28) / 1000.0, roundf(k[1] * first_kick * 1000.0 / 0.28) / 1000.0])
	return out


## Spray pattern of a gun: Array of [yaw, pitch] kicks in degrees (yaw positive = left).
static func recoil_pattern(id: String) -> Array:
	if _patterns.is_empty():
		_patterns = {
			"kestrel": _KESTREL_SPRAY, "hornet": _spray_of(0.2, 30), "breaker12": [[0, 2.0]], "longwatch": [[0, 1.7]], "p10": [[0, 0.8]],
			"harrier": _spray_of(0.5, 15), "gannet": _spray_of(0.2, 30), "wren": _spray_of(0.18, 20), "petrel": [[0, 2.0]],
			"hailstone": _spray_of(0.25, 30), "glock18": [[0, 0.6]], "deagle": [[0, 2.2]], "awp": [[0, 2.0]],
			"aug": _spray_of(0.26, 30), "p90": _spray_of(0.16, 30), "xm1014": [[0, 1.8]], "m249": _spray_of(0.22, 30),
		}
		var ak: Array = []
		for k in _AK_SPRAY:
			ak.append([roundf(k[0] * 900.0) / 1000.0, roundf(k[1] * 900.0) / 1000.0])
		_patterns["ak47"] = ak
	return _patterns[id]


## Radar range of a held gun: rangeFar clamped to 20..80 m, 80 for 0, 20 for no gun.
static func radar_range(weapon: String) -> float:
	if weapon == "" or not GUNS.has(weapon):
		return RADAR.defaultRange
	var far: float = GUNS[weapon].rf
	if far == 0.0:
		return RADAR.maxRange
	return clampf(far, RADAR.minRange, RADAR.maxRange)

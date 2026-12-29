class_name Actor
extends RefCounted
## One soldier (the player or a bot): plain data, as the web game's Actor. `pos` is the feet.

const PLAYER_ID := 1

var id := 0
var team := "A"
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var aim_yaw := 0.0
var aim_pitch := 0.0
var hp := 100.0
var armour := 100.0
var helmet := true
var alive := true
var weapon := ""
var mag := 0
var stance := "stand"           # stand, crouch, slide, air
var sprinting := false
var ads := false
var recoil_yaw := 0.0
var recoil_pitch := 0.0
var grenades := 0
var grenade_fuse := 0
var grenade_held := false
var smokes := 0
var smoke_held := false
var kills := 0
var deaths := 0
var assists := 0
var last_shot_tick := 0
var grounded := true
var slide_ticks := 0
var slide_cooldown := 0
var slide_dir := Vector2.ZERO
var fire_lock := 0
var switch_lock := 0
var reloading := false
var reload_ticks := 0
var loadout: Dictionary = {}      # {primary, primary2, secondary} guns by slot 0,1,2 ("" = empty)
var own_loadout: Dictionary = {}
var slot := 0
var mags := [0, 0, 0]
var reserve := [0, 0, 0]
var refill := [0, 0, 0]
var ads_t := 0.0
var trigger_armed := false
var burst := 0
var last_damage_tick := 0
var death_tick := 0
var damage_log: Array = []        # {from, tick, amount}
var protected_until := 0
var input := InputFrame.new()
var name := ""


func _init(p_id: int = 0, p_team: String = "A", p_pos: Vector3 = Vector3.ZERO, p_yaw: float = 0.0) -> void:
	id = p_id
	team = p_team
	pos = p_pos
	yaw = p_yaw
	aim_yaw = p_yaw
	input = InputFrame.new()
	input.yaw = p_yaw


func slot_gun(s: int) -> String:
	if loadout.is_empty():
		return ""
	return [loadout.primary, loadout.primary2, loadout.secondary][s]


func full_reserve() -> Array:
	var r := [0, 0, 0]
	for s in 3:
		var g := slot_gun(s)
		if g != "":
			r[s] = Tuning.GUNS[g].reserve
	return r


## Gives the actor its guns, slot 1 in hand, every magazine and reserve full.
func equip(primary: String, secondary: String, primary2: String = "") -> void:
	loadout = {"primary": primary, "primary2": primary2, "secondary": secondary}
	slot = 0
	weapon = primary
	mag = Tuning.GUNS[primary].mag
	mags = [0, Tuning.GUNS[primary2].mag if primary2 != "" else 0, Tuning.GUNS[secondary].mag if secondary != "" else 0]
	reserve = full_reserve()


func box() -> PackedFloat64Array:
	return box_for(stance)


func box_for(st: String) -> PackedFloat64Array:
	var h := 0.3
	return PackedFloat64Array([pos.x - h, pos.y, pos.z - h, pos.x + h, pos.y + body_height(st), pos.z + h])


static func body_height(st: String) -> float:
	return Tuning.BODY.crouchHeight if st == "crouch" or st == "slide" else Tuning.BODY.standHeight


func eye_height() -> float:
	return Tuning.BODY.eyeCrouch if stance == "crouch" or stance == "slide" else Tuning.BODY.eyeStand


func eye() -> Vector3:
	return pos + Vector3(0, eye_height(), 0)


func centre() -> Vector3:
	return pos + Vector3(0, body_height(stance) * 0.5, 0)

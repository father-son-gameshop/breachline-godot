class_name InputFrame
extends RefCounted
## One tick of input for one actor (the web game's C5): held buttons as a bit mask, move axes, look angles.

const BTN := {
	"fire": 0, "ads": 1, "sprintToggle": 2, "crouch": 3, "jump": 4, "reload": 5, "grenade": 6,
	"weapon1": 7, "weapon2": 8, "weapon3": 12, "smoke": 13, "interact": 14,
}

var buttons := 0
var move_x := 0.0
var move_z := 0.0      # +1 forward
var yaw := 0.0
var pitch := 0.0
var buy := ""


static func mask(name: String) -> int:
	return 1 << BTN[name]


func copy() -> InputFrame:
	var f := InputFrame.new()
	f.buttons = buttons
	f.move_x = move_x
	f.move_z = move_z
	f.yaw = yaw
	f.pitch = pitch
	f.buy = buy
	return f

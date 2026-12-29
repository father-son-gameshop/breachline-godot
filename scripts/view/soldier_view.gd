class_name SoldierView
extends Node3D
## One soldier: the Mixamo "Swat Guy" (assets/models/CREDITS.md) with Mixamo rifle animations, team-tinted,
## with the held gun in the right hand. The animation is picked from what the soldier is doing.

const MODEL := "res://assets/models/soldier_mixamo.scn"
const ANIMS := "res://assets/models/soldier_anims.res"
const HAND := "mixamorig_RightHand"
# the gun in the right hand: measured in the aimed poses (tools/inspect_hand_mixamo.gd): bone +Y = forward,
# bone +X = up; the gun's -Z is its muzzle and +Y its top
# Mixamo's rifle pose points the rifle about 24 degrees across the body, toward the left hand, so turn the gun that way.
const GUN_BASIS := Basis(Vector3.RIGHT, 0.42) * Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0))
const GUN_POS := Vector3(0, 0.08, 0.0)

var actor: Actor
var _model: Node3D
var _ap: AnimationPlayer
var _gun_holder: Node3D
var _gun_id := ""
var _prev_pos := Vector3.ZERO
var _tinted: Array[StandardMaterial3D] = []
var _hit_flash := 0.0
var _current := ""
var _was_alive := true


func setup(a: Actor) -> void:
	actor = a
	_model = Node3D.new()
	add_child(_model)
	if not ResourceLoader.exists(MODEL):
		_stand_in(a.team == "A")
		return
	var inst: Node3D = (load(MODEL) as PackedScene).instantiate()
	inst.rotation.y = PI                       # the model faces +Z; our soldiers face -Z
	_model.add_child(inst)
	_tinted = tint_team(inst, a.team == "A")
	_ap = AnimationPlayer.new()
	inst.add_child(_ap)
	_ap.root_node = NodePath("..")
	_ap.add_animation_library("", load(ANIMS))
	var skel: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var att := BoneAttachment3D.new()
	att.bone_name = HAND
	skel.add_child(att)
	_gun_holder = Node3D.new()
	att.add_child(_gun_holder)
	_play("idle")
	_prev_pos = a.pos


## The Mixamo files are not in the public repository (Adobe's terms, see README): a plain capsule with the gun in front stands in.
func _stand_in(friendly: bool) -> void:
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.35, 0.55) if friendly else Color(0.55, 0.42, 0.28)
	cap.material = mat
	body.mesh = cap
	body.position.y = 0.85
	_model.add_child(body)
	_tinted = [mat]
	_gun_holder = Node3D.new()
	_gun_holder.position = Vector3(0.2, 1.25, -0.35)
	_model.add_child(_gun_holder)


## The Mixamo soldier's own camo, multiplied by a team colour (cool blue-grey for team A, sandy tan for B).
## Gives every material its own copy; returns the copies.
static func tint_team(root_node: Node, friendly: bool) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	var tint := Color(0.62, 0.74, 1.0) if friendly else Color(1.0, 0.8, 0.55)
	for mi in root_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = tint
				m.set_surface_override_material(i, dup)
				out.append(dup)
	return out


func flash() -> void:
	_hit_flash = 0.12


func _play(anim: String, speed: float = 1.0) -> void:
	if _ap == null:
		return
	if anim != _current:
		_current = anim
		_ap.play(anim, 0.2)
	_ap.speed_scale = speed


## Which animation for what the soldier is doing. Returns [name, speed].
func _pick(flat: float, v_fwd: float, v_side: float, shooting: bool) -> Array:
	var a := actor
	if not a.grounded:
		return ["jump", 1.0]
	if a.stance == "crouch" or a.stance == "slide":
		return ["crouch_walk", clampf(flat / 2.0, 0.6, 1.6)] if flat > 0.5 else ["crouch_idle", 1.0]
	if flat > 0.6:
		if absf(v_side) > absf(v_fwd) * 1.2:
			return ["strafe_r" if v_side > 0.0 else "strafe_l", clampf(flat / 4.5, 0.6, 1.5)]
		if v_fwd < -0.5:
			return ["back", clampf(flat / 2.0, 0.6, 1.6)]
		if flat < 2.2:
			return ["walk", clampf(flat / 1.5, 0.6, 1.5)]
		return ["run", clampf(flat / 5.0, 0.6, 1.5)]
	if a.reloading:
		return ["reload", 1.0]
	return ["fire" if shooting else "idle", 1.0]


## Called every rendered frame with the interpolated position; `shooting` is true for a few ticks after a shot.
func refresh(pos: Vector3, delta: float, shooting: bool = false) -> void:
	var a := actor
	position = pos
	if a.weapon != _gun_id:
		_gun_id = a.weapon
		for c in _gun_holder.get_children():
			c.queue_free()
		if _gun_id != "":
			var g := GunModel.build(Tuning.GUN_CLASS[_gun_id], _gun_id)
			if _ap != null:
				g.basis = GUN_BASIS
				g.position = GUN_POS
			_gun_holder.add_child(g)
	var move := Vector2(pos.x - _prev_pos.x, pos.z - _prev_pos.z) / maxf(delta, 0.0001)
	var flat := move.length()
	if a.alive:
		_was_alive = true
		rotation.y = a.yaw
		var fwd := Vector2(-sin(a.yaw), -cos(a.yaw))
		var right := Vector2(cos(a.yaw), -sin(a.yaw))
		var pick := _pick(flat, move.dot(fwd), move.dot(right), shooting)
		_play(pick[0], pick[1])
	elif _was_alive:
		_was_alive = false
		_current = "death"
		if _ap != null:
			_ap.play("death", 0.05)
			_ap.speed_scale = 1.0
		else:
			_model.rotation.x = -PI * 0.5   # the stand-in just falls over
	_prev_pos = pos
	if _hit_flash > 0.0:
		_hit_flash -= delta
		for m in _tinted:
			m.emission_enabled = true
			m.emission = Color(0.8, 0.1, 0.05)
			m.emission_energy_multiplier = _hit_flash * 5.0
	elif not _tinted.is_empty() and _tinted[0].emission_enabled:
		for m in _tinted:
			m.emission_enabled = false

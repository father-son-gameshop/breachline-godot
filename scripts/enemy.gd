class_name Enemy
extends CharacterBody3D
## One enemy soldier: patrols, turns toward sounds, shoots back with a delay and misses sometimes.

signal killed

enum State { PATROL, INVESTIGATE, ENGAGE }

const SEE_RANGE := 45.0
const HALF_FOV := deg_to_rad(55.0)
const REACTION := 0.45

var player: Player
var waypoints: Array[Vector3] = []
var hp := 100.0
var dead := false

var _state := State.PATROL
var _wp := 0
var _pause := 0.0
var _target := Vector3.ZERO
var _investigate_time := 0.0
var _see_timer := 0.0
var _lost_timer := 0.0
var _react := 0.0
var _burst_left := 0
var _burst_cd := 0.0
var _strafe := 0.0
var _strafe_t := 0.0
var _step_dist := 0.0
var _surface := "sand"
var _gait := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO

var _model: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _muzzle: Node3D


func setup(p: Player, points: Array[Vector3]) -> void:
	player = p
	waypoints = points


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("damageable")
	add_to_group("enemies")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_build_model()
	if not waypoints.is_empty():
		global_position = waypoints[0]
	_last_pos = global_position


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## Placeholder soldier built from simple shapes (a proper model comes later).
func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var cloth := Color(0.5, 0.45, 0.3)
	var vest := Color(0.22, 0.25, 0.2)
	var skin := Color(0.72, 0.52, 0.4)
	_box(_model, Vector3(0.46, 0.62, 0.26), Vector3(0, 1.2, 0), cloth)       # torso
	_box(_model, Vector3(0.48, 0.4, 0.3), Vector3(0, 1.28, 0), vest)         # vest
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.12, 0.88, 0)
	_model.add_child(_leg_l)
	_box(_leg_l, Vector3(0.18, 0.88, 0.2), Vector3(0, -0.44, 0), cloth.darkened(0.15))
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.12, 0.88, 0)
	_model.add_child(_leg_r)
	_box(_leg_r, Vector3(0.18, 0.88, 0.2), Vector3(0, -0.44, 0), cloth.darkened(0.15))
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	var hm := StandardMaterial3D.new()
	hm.albedo_color = skin
	sm.material = hm
	head.mesh = sm
	head.position = Vector3(0, 1.66, 0)
	_model.add_child(head)
	var helmet := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.2
	var hsm := StandardMaterial3D.new()
	hsm.albedo_color = Color(0.3, 0.34, 0.24)
	hs.material = hsm
	helmet.mesh = hs
	helmet.position = Vector3(0, 1.72, 0)
	_model.add_child(helmet)
	_box(_model, Vector3(0.1, 0.5, 0.12), Vector3(-0.3, 1.2, -0.12), cloth)    # arms holding the rifle
	_box(_model, Vector3(0.1, 0.3, 0.12), Vector3(0.28, 1.28, -0.22), cloth)
	_box(_model, Vector3(0.06, 0.09, 0.8), Vector3(0.02, 1.2, -0.45), Color(0.15, 0.15, 0.16))  # rifle
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0.02, 1.22, -0.9)
	_model.add_child(_muzzle)


# ---------- senses ----------

## A sound happened at `pos` and carries `radius` metres.
func hear(pos: Vector3, radius: float) -> void:
	if dead or _state == State.ENGAGE:
		return
	if global_position.distance_to(pos) <= radius:
		_state = State.INVESTIGATE
		_target = pos
		_investigate_time = 6.0


func _can_see_player() -> bool:
	if player.dead:
		return false
	var eye := global_position + Vector3(0, 1.6, 0)
	var to := player.global_position + Vector3(0, 1.2, 0)
	var d := to - eye
	if d.length() > SEE_RANGE:
		return false
	var facing := -_model.global_transform.basis.z
	if facing.angle_to(Vector3(d.x, 0, d.z).normalized()) > HALF_FOV and _state != State.ENGAGE:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------- behaviour ----------

func _physics_process(delta: float) -> void:
	if dead:
		return
	velocity.y -= Rules.GRAVITY * delta
	_see_timer -= delta
	if _see_timer <= 0.0:
		_see_timer = 0.1
		var sees := _can_see_player()
		if sees:
			_lost_timer = 0.0
			if _state != State.ENGAGE:
				_state = State.ENGAGE
				_react = REACTION
				_burst_left = 0
				_burst_cd = 0.0
		elif _state == State.ENGAGE:
			_lost_timer += 0.1
			if _lost_timer > 3.0:
				_state = State.INVESTIGATE
				_target = player.global_position
				_investigate_time = 5.0
	var move := Vector3.ZERO
	match _state:
		State.PATROL:
			move = _patrol(delta)
		State.INVESTIGATE:
			move = _investigate(delta)
		State.ENGAGE:
			move = _engage(delta)
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	_animate(delta, Vector2(velocity.x, velocity.z).length())
	_footsteps(delta)


func _turn_toward(point: Vector3, delta: float, rate: float = 6.0) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length() < 0.05:
		return
	var want := atan2(-d.x, -d.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, want, minf(1.0, rate * delta))


func _walk_to(point: Vector3, speed: float, delta: float) -> Vector3:
	_turn_toward(point, delta)
	var d := point - global_position
	d.y = 0.0
	# Give up on a waypoint when stuck behind something for a while.
	_stuck_t += delta
	if global_position.distance_to(_last_pos) > 0.3:
		_last_pos = global_position
		_stuck_t = 0.0
	return d.normalized() * speed


func _patrol(delta: float) -> Vector3:
	if waypoints.is_empty():
		return Vector3.ZERO
	if _pause > 0.0:
		_pause -= delta
		_model.rotation.y += sin(Time.get_ticks_msec() * 0.0008) * 0.4 * delta   # looks around
		return Vector3.ZERO
	var goal := waypoints[_wp]
	var flat := Vector2(goal.x - global_position.x, goal.z - global_position.z)
	if flat.length() < 0.8 or _stuck_t > 4.0:
		_wp = (_wp + 1) % waypoints.size()
		_pause = randf_range(1.0, 2.5)
		_stuck_t = 0.0
		return Vector3.ZERO
	return _walk_to(goal, 2.2, delta)


func _investigate(delta: float) -> Vector3:
	_investigate_time -= delta
	var flat := Vector2(_target.x - global_position.x, _target.z - global_position.z)
	if flat.length() < 1.5 or _investigate_time <= 0.0 or _stuck_t > 3.0:
		_state = State.PATROL
		_pause = 1.5
		_stuck_t = 0.0
		return Vector3.ZERO
	return _walk_to(_target, 3.3, delta)


func _engage(delta: float) -> Vector3:
	var target := player.global_position
	_turn_toward(target, delta, 9.0)
	if _react > 0.0:
		_react -= delta
		return Vector3.ZERO
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(0.6, 1.2)
		_strafe = [-1.0, 0.0, 1.0].pick_random()
	_burst_cd -= delta
	if _burst_left > 0 and _burst_cd <= 0.0:
		_shoot()
		_burst_left -= 1
		_burst_cd = 0.12 if _burst_left > 0 else randf_range(0.7, 1.1)
	elif _burst_left == 0 and _burst_cd <= 0.0:
		_burst_left = 3
	var side := _model.global_transform.basis.x
	return side * _strafe * 1.8


func _shoot() -> void:
	var from := _muzzle.global_position
	var aim := player.global_position + Vector3(0, 1.2, 0)
	var dist := from.distance_to(aim)
	var chance := clampf(0.5 - dist * 0.012, 0.1, 0.5)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed > 5.0:
		chance *= 0.7
	if not player.is_on_floor():
		chance *= 0.6
	var root := get_tree().current_scene
	var end := aim
	if randf() < chance:
		player.hurt(randf_range(12.0, 18.0))
	else:
		end = aim + Vector3(randf_range(-1.2, 1.2), randf_range(-0.8, 0.8), randf_range(-1.2, 1.2))
	Fx.tracer(root, from, end)
	Sfx.play_at(root, Sfx.pick("shot"), from, -2.0, 10.0, 90.0)


func _animate(delta: float, speed: float) -> void:
	if speed > 0.3:
		_gait += speed * delta * 3.0
		_leg_l.rotation.x = sin(_gait) * 0.6
		_leg_r.rotation.x = -sin(_gait) * 0.6
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, minf(1.0, 10.0 * delta))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, minf(1.0, 10.0 * delta))


func _footsteps(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or flat < 1.0:
		_step_dist = Rules.STEP_STRIDE * 0.7
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.7:
			var c := col.get_collider()
			_surface = c.get_meta("surface") if c.has_meta("surface") else "sand"
	_step_dist += flat * delta
	if _step_dist >= Rules.STEP_STRIDE:
		_step_dist = 0.0
		Sfx.play_at(get_tree().current_scene, Sfx.step_for(_surface), global_position, -4.0 if flat > 3.0 else -9.0, 8.0, 50.0)


# ---------- damage ----------

func take_hit(dmg: float, _head_shot: bool) -> void:
	hurt(dmg)
	if not dead and _state != State.ENGAGE:
		_state = State.INVESTIGATE         # turns toward whoever shot
		_target = player.global_position
		_investigate_time = 6.0


func hurt(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		_die()


func _die() -> void:
	dead = true
	killed.emit()
	set_collision_layer(0)
	var tw := create_tween()
	tw.tween_property(_model, "rotation:x", -PI * 0.5, 0.5).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_model, "position:y", 0.15, 0.1)
	get_tree().create_timer(5.0).timeout.connect(_respawn)


func _respawn() -> void:
	dead = false
	hp = 100.0
	_state = State.PATROL
	_model.rotation = Vector3.ZERO
	_model.position = Vector3.ZERO
	set_collision_layer(4)
	_wp = 0
	global_position = waypoints[0]
	velocity = Vector3.ZERO

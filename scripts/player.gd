class_name Player
extends CharacterBody3D
## First-person soldier: walk, run, jump, rifle, frag grenade, health. Built in code.

signal noise(pos: Vector3, radius: float)

const EYE_HEIGHT := 1.62
const MOUSE_SENS := 0.0022
const FIRE_INTERVAL := 0.1
const MAG_SIZE := 30
const RELOAD_TIME := 2.0

var hp := Rules.PLAYER_HP
var mag := MAG_SIZE
var reserve := 90
var grenades := 3
var dead := false
var reloading := false

var _jump_v := 0.0
var _pitch := 0.0
var _recoil := 0.0
var _spread := 0.0
var _cooldown := 0.0
var _grenade_cooldown := 0.0
var _step_dist := 0.0
var _surface := "sand"
var _was_on_floor := true
var _fall_speed := 0.0
var _shake := 0.0
var _bob := 0.0

var _head: Node3D
var _camera: Camera3D
var _gun: Node3D
var _muzzle: Node3D
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _hp_label: Label
var _ammo_label: Label
var _msg_label: Label
var _hit_label: Label
var _hurt_rect: ColorRect
var _cross: Array[ColorRect] = []
var _gun_rest := Vector3(0.17, -0.2, -0.34)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	add_to_group("damageable")
	_jump_v = Rules.jump_speed(1.0 / Engine.physics_ticks_per_second)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_head = Node3D.new()
	_head.position.y = EYE_HEIGHT
	add_child(_head)
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.near = 0.03
	_camera.far = 1500.0
	_head.add_child(_camera)
	_build_gun()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud()


# ---------- viewmodel and HUD ----------

func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rough: float = 0.5, metal: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_gun() -> void:
	_gun = Node3D.new()
	_gun.position = _gun_rest
	_gun.scale = Vector3.ONE * 0.7
	_camera.add_child(_gun)
	var metal := Color(0.16, 0.17, 0.18)
	_part(_gun, Vector3(0.055, 0.08, 0.5), Vector3(0, 0, -0.1), metal, 0.4, 0.6)       # receiver
	_part(_gun, Vector3(0.03, 0.03, 0.3), Vector3(0, 0.015, -0.5), metal, 0.35, 0.7)   # barrel
	_part(_gun, Vector3(0.058, 0.06, 0.24), Vector3(0, -0.005, -0.35), Color(0.45, 0.3, 0.17), 0.8)  # handguard
	_part(_gun, Vector3(0.04, 0.15, 0.07), Vector3(0, -0.11, -0.12), metal, 0.5, 0.5)  # magazine
	_part(_gun, Vector3(0.05, 0.1, 0.22), Vector3(0, -0.03, 0.26), Color(0.45, 0.3, 0.17), 0.8)      # stock
	_part(_gun, Vector3(0.02, 0.03, 0.02), Vector3(0, 0.055, -0.55), metal)            # front sight
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.015, -0.68)
	_gun.add_child(_muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.light_energy = 0.0
	_flash.omni_range = 7.0
	_muzzle.add_child(_flash)
	_flash_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.85, 0.5)
	sm.material = fm
	_flash_mesh.mesh = sm
	_flash_mesh.visible = false
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle.add_child(_flash_mesh)


func _label(anchor: int, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.set_anchors_and_offsets_preset(anchor)
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hurt_rect = ColorRect.new()
	_hurt_rect.color = Color(0.8, 0.05, 0.02, 0.0)
	_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hurt_rect)
	_hp_label = _label(Control.PRESET_BOTTOM_LEFT, "", 34)
	_hp_label.offset_left = 30
	_hp_label.offset_top = -70
	layer.add_child(_hp_label)
	_ammo_label = _label(Control.PRESET_BOTTOM_RIGHT, "", 34)
	_ammo_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo_label.offset_left = -360
	_ammo_label.offset_right = -30
	_ammo_label.offset_top = -70
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(_ammo_label)
	_msg_label = _label(Control.PRESET_CENTER_TOP, "", 30)
	_msg_label.offset_top = 70
	_msg_label.offset_left = -500
	_msg_label.offset_right = 500
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_msg_label)
	_hit_label = _label(Control.PRESET_CENTER, "╳", 36)
	_hit_label.offset_left = -20
	_hit_label.offset_top = -26
	_hit_label.offset_right = 20
	_hit_label.offset_bottom = 26
	_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_label.add_theme_color_override("font_color", Color(1, 0.3, 0.2))
	_hit_label.visible = false
	layer.add_child(_hit_label)
	var center := Control.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	for i in 4:
		var r := ColorRect.new()
		r.color = Color(1, 1, 1, 0.85)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(r)
		_cross.append(r)
	_update_crosshair()


func _update_crosshair() -> void:
	var gap := 5.0 + _spread * 900.0
	_cross[0].position = Vector2(-gap - 9, -1)
	_cross[0].size = Vector2(9, 2)
	_cross[1].position = Vector2(gap, -1)
	_cross[1].size = Vector2(9, 2)
	_cross[2].position = Vector2(-1, -gap - 9)
	_cross[2].size = Vector2(2, 9)
	_cross[3].position = Vector2(-1, gap)
	_cross[3].size = Vector2(2, 9)


func _update_hud() -> void:
	_hp_label.text = "HP %d" % ceili(maxf(hp, 0.0))
	var r := "  reloading…" if reloading else ""
	_ammo_label.text = "%d / %d   ·   Grenades %d%s" % [mag, reserve, grenades, r]


func show_message(text: String, seconds: float = 2.0) -> void:
	_msg_label.text = text
	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if _msg_label.text == text:
				_msg_label.text = "")


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not dead:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		rotate_y(-rel.x * MOUSE_SENS)
		_pitch = clampf(_pitch - rel.y * MOUSE_SENS, -1.5, 1.5)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k.physical_keycode == KEY_R and dead:
			get_tree().reload_current_scene()


# ---------- per-frame ----------

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_grenade_cooldown = maxf(0.0, _grenade_cooldown - delta)
	_recoil *= exp(-7.0 * delta)
	_spread = maxf(0.0, _spread - delta * 0.04)
	_shake = maxf(0.0, _shake - delta * 2.0)
	var dir := Vector2.ZERO
	if not dead:
		dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var running := Input.is_action_pressed("run") and dir.length() > 0.1 and not dead
	var speed := Rules.RUN_SPEED if running else Rules.WALK_SPEED
	var wish := (transform.basis * Vector3(dir.x, 0, dir.y)).normalized() * speed
	var accel := 45.0 if is_on_floor() else 9.0
	velocity.x = move_toward(velocity.x, wish.x, accel * delta)
	velocity.z = move_toward(velocity.z, wish.z, accel * delta)
	if is_on_floor() and Input.is_action_just_pressed("jump") and not dead:
		velocity.y = _jump_v
	velocity.y -= Rules.GRAVITY * delta
	_fall_speed = velocity.y
	move_and_slide()
	_find_surface()
	_footsteps(delta, running)
	if is_on_floor() and not _was_on_floor and _fall_speed < -5.0:
		Sfx.play_ui(self, Sfx.step_for(_surface), -2.0, 0.8)
		noise.emit(global_position, 10.0)
	_was_on_floor = is_on_floor()
	_weapon(delta)
	_camera_feel(delta)
	_update_crosshair()


func _find_surface() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.7:
			var c := col.get_collider()
			_surface = c.get_meta("surface") if c.has_meta("surface") else "sand"
			return


func _footsteps(delta: float, running: bool) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or flat < 1.0:
		_step_dist = Rules.STEP_STRIDE * 0.7        # first step comes soon after starting to move
		return
	_step_dist += flat * delta
	if _step_dist >= Rules.STEP_STRIDE:
		_step_dist = 0.0
		Sfx.play_ui(self, Sfx.step_for(_surface), -3.0 if running else -11.0)
		noise.emit(global_position, Rules.step_noise_radius(running))


func _weapon(delta: float) -> void:
	if dead:
		return
	if Input.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_fire()
	if Input.is_action_just_pressed("reload"):
		_reload()
	if Input.is_action_just_pressed("grenade"):
		_throw_grenade()
	_gun.position = _gun.position.lerp(_gun_rest, minf(1.0, 14.0 * delta))
	if reloading:
		_gun.position.y = _gun_rest.y - 0.12


func _fire() -> void:
	if reloading or _cooldown > 0.0:
		return
	if mag <= 0:
		_cooldown = 0.25
		Sfx.play_ui(self, Sfx.pick("empty"), -6.0)
		_reload()
		return
	mag -= 1
	_cooldown = FIRE_INTERVAL
	var moving := Vector2(velocity.x, velocity.z).length()
	var s := 0.002 + _spread + moving * 0.0012 + (0.02 if not is_on_floor() else 0.0)
	var cam_basis := _camera.global_transform.basis
	var origin := _camera.global_position
	var dir := (-cam_basis.z + cam_basis.x * randf_range(-s, s) + cam_basis.y * randf_range(-s, s)).normalized()
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 200.0, 5)   # world + soldiers
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := origin + dir * 200.0
	var fx_root := get_tree().current_scene
	if not hit.is_empty():
		end = hit["position"]
		var collider: Object = hit["collider"]
		if collider.has_method("take_hit"):
			var head: bool = (end.y - (collider as Node3D).global_position.y) > 1.5
			collider.call("take_hit", Rules.HEAD_DAMAGE if head else Rules.BODY_DAMAGE, head)
			Fx.puff(fx_root, end, hit["normal"], Color(0.6, 0.05, 0.05))
			_hit_label.visible = true
			get_tree().create_timer(0.12).timeout.connect(func() -> void: _hit_label.visible = false)
			Sfx.play_ui(self, Sfx.pick("hit"), -4.0)
		else:
			Fx.bullet_mark(fx_root, end, hit["normal"])
			Fx.puff(fx_root, end, hit["normal"], Color(0.82, 0.68, 0.48))
	Fx.tracer(fx_root, _muzzle.global_position, end)
	Sfx.play_ui(self, Sfx.pick("shot"), 0.0)
	noise.emit(global_position, 45.0)
	_recoil += 0.011
	_head_kick()
	_spread = minf(_spread + 0.004, 0.03)
	_gun.position.z += 0.045
	_flash.light_energy = 3.0
	_flash_mesh.visible = true
	get_tree().create_timer(0.045).timeout.connect(func() -> void:
		_flash.light_energy = 0.0
		_flash_mesh.visible = false)
	_update_hud()


func _head_kick() -> void:
	_pitch = clampf(_pitch + 0.0035, -1.5, 1.5)
	rotate_y(randf_range(-0.0018, 0.0018))


func _reload() -> void:
	if reloading or mag >= MAG_SIZE or reserve <= 0:
		return
	reloading = true
	Sfx.play_ui(self, Sfx.pick("reload"), -4.0)
	_update_hud()
	await get_tree().create_timer(RELOAD_TIME).timeout
	if dead:
		return
	var take := mini(MAG_SIZE - mag, reserve)
	mag += take
	reserve -= take
	reloading = false
	_update_hud()


func _throw_grenade() -> void:
	if grenades <= 0 or _grenade_cooldown > 0.0:
		return
	grenades -= 1
	_grenade_cooldown = 0.6
	var g := Grenade.new()
	g.thrower = self
	get_tree().current_scene.add_child(g)
	var fwd := -_camera.global_transform.basis.z
	g.global_position = _camera.global_position + fwd * 0.6 + Vector3(0, -0.15, 0)
	g.linear_velocity = fwd * 14.0 + Vector3.UP * 2.5 + velocity * 0.6
	_update_hud()


func _camera_feel(delta: float) -> void:
	if dead:
		return
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and flat > 1.0 and not dead:
		_bob += flat * delta * 2.2
	var bob_y := sin(_bob) * 0.012 * minf(flat / Rules.RUN_SPEED, 1.0)
	_head.position.y = EYE_HEIGHT + bob_y
	if not dead:
		_head.rotation.x = _pitch + _recoil
		_head.rotation.z = 0.0
		_camera.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05


## Called by a blast: `amount` 0..1.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


# ---------- damage ----------

func take_hit(dmg: float, _head_shot: bool) -> void:
	hurt(dmg)


func hurt(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	Sfx.play_ui(self, Sfx.pick("hurt"), -2.0)
	_hurt_rect.color.a = 0.45
	create_tween().tween_property(_hurt_rect, "color:a", 0.0, 0.5)
	_update_hud()
	if hp <= 0.0:
		_die()


func _die() -> void:
	dead = true
	hp = 0.0
	_update_hud()
	show_message("You died — press R to restart", 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_head, "position:y", 0.35, 0.6)
	tw.tween_property(_head, "rotation:z", 1.2, 0.6)
	tw.tween_property(_head, "rotation:x", -0.2, 0.6)

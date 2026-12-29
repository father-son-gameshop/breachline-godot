class_name Game
extends Node3D
## The running game: owns the Sim, draws it (soldiers, first-person gun, effects), plays sounds, feeds the HUD.
## One physics tick = one sim tick (60 Hz); rendering interpolates between ticks.

const BASE_FOV := 75.0

var map: GameMap
var sim: Sim
var world: SandgateView
var hud: Hud
var difficulty := "regular"
var sens := 0.0022
var started := false
var paused := false

var _cam: Camera3D
var _gun_holder: Node3D
var _gun_node: Node3D
var _grenade_in_hand: MeshInstance3D
var _muzzle: Node3D
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _gun_shown := ""
var _soldiers: Dictionary = {}
var _fx: Node3D
var _drops: Dictionary = {}
var _crates: Dictionary = {}
var _projs: Dictionary = {}
var _clouds: Dictionary = {}
var _prev: Dictionary = {}
var _cur: Dictionary = {}
var _step_dist: Dictionary = {}
var _yaw := 0.0
var _pitch := 0.0
var _eye_h := 1.65
var _pending_buy := ""
var _spectate_id := 0
var _view_yaw := 0.0
var _view_pitch := 0.0
var _shake := 0.0
var _bob := 0.0
var _banner_t := 0.0
var _last_freeze := 0
var _fuse_ticks_played := {}


func _ready() -> void:
	map = GameMap.load_file("res://data/sandgate.json")
	world = SandgateView.new()
	add_child(world)
	world.build_from(map)
	map.build_physics(self)
	_fx = Node3D.new()
	add_child(_fx)
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.far = 1500.0
	_cam.current = true
	add_child(_cam)
	_build_first_person()
	hud = Hud.new()
	add_child(hud)
	hud.set_walls(map)
	hud.start_requested.connect(_on_start)
	hud.buy_requested.connect(_on_buy)
	hud.resume_requested.connect(func() -> void: _set_paused(false))
	hud.restart_requested.connect(_new_match)
	hud.sensitivity_changed.connect(func(v: float) -> void: sens = v)
	hud.volume_changed.connect(func(v: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001))))
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	_new_match()
	started = false
	hud.show_menu(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_first_person() -> void:
	_gun_holder = Node3D.new()
	_cam.add_child(_gun_holder)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.light_energy = 0.0
	_flash.omni_range = 7.0
	_cam.add_child(_flash)
	_flash_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.85, 0.5)
	sm.material = fm
	_flash_mesh.mesh = sm
	_flash_mesh.visible = false
	_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gun_holder.add_child(_flash_mesh)
	_grenade_in_hand = MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.045
	gs.height = 0.09
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.3, 0.2)
	gm.metallic = 0.4
	gs.material = gm
	_grenade_in_hand.mesh = gs
	_grenade_in_hand.position = Vector3(0.14, -0.14, -0.3)
	_grenade_in_hand.visible = false
	_cam.add_child(_grenade_in_hand)


# ---------- match set-up ----------

func _on_start(d: String) -> void:
	difficulty = d
	_new_match()
	started = true
	hud.show_menu(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _new_match() -> void:
	for id in _soldiers:
		_soldiers[id].queue_free()
	_soldiers.clear()
	sim = Sim.create(map, difficulty, randi())
	for a in sim.all_actors():
		var v := SoldierView.new()
		v.setup(a)
		add_child(v)
		_soldiers[a.id] = v
		_prev[a.id] = a.pos
		_cur[a.id] = a.pos
		_step_dist[a.id] = 0.0
	_yaw = sim.player.yaw
	_pitch = 0.0
	_spectate_id = 0
	_last_freeze = sim.rnd.freeze
	_gun_shown = ""
	hud.set_end("")
	hud.banner("")
	started = true
	paused = false
	hud.show_pause(false)
	hud.set_buy_visible(false)


func _set_paused(on: bool) -> void:
	paused = on
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (on or hud.buy_visible()) else Input.MOUSE_MODE_CAPTURED


func _on_buy(id: String) -> void:
	_pending_buy = id


func _ui_open() -> bool:
	return paused or hud.buy_visible() or not started or sim.phase == "ended"


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _ui_open():
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		_yaw -= rel.x * sens
		_pitch = clampf(_pitch - rel.y * sens, -Tuning.MOVE.maxPitch, Tuning.MOVE.maxPitch)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if not sim.player.alive and not _ui_open():
				_spectate_id = sim.watch_target(_spectate_id, true)
			elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not paused and not hud.buy_visible() and sim.phase != "ended":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ESCAPE:
			if hud.buy_visible():
				hud.set_buy_visible(false)
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				_set_paused(not paused)
		elif k.physical_keycode == KEY_B and not paused and sim.phase == "live":
			var on := not hud.buy_visible()
			hud.set_buy_visible(on)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
		elif k.physical_keycode == KEY_R and sim.phase == "ended":
			_new_match()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _player_frame() -> InputFrame:
	var f := InputFrame.new()
	f.yaw = _yaw
	f.pitch = _pitch
	if _pending_buy != "":
		f.buy = _pending_buy
		if sim.buy_check(_pending_buy) == "":
			Sfx.play_ui(self, Sfx.pick("buy"), -4.0)
		_pending_buy = ""
	if _ui_open() or not sim.player.alive:
		return f
	var m := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	f.move_x = m.x
	f.move_z = m.y
	var map_btn := {"fire": "fire", "ads": "ads", "run": "sprintToggle", "crouch": "crouch", "jump": "jump", "reload": "reload",
		"grenade": "grenade", "weapon1": "weapon1", "weapon2": "weapon2", "weapon3": "weapon3", "smoke": "smoke", "interact": "interact"}
	for action in map_btn:
		if Input.is_action_pressed(action):
			f.buttons |= InputFrame.mask(map_btn[action])
	return f


# ---------- the tick ----------

func _physics_process(_delta: float) -> void:
	if not started or paused or sim.phase != "live":
		return
	var frames := Bots.think_all(sim)
	frames[Actor.PLAYER_ID] = _player_frame()
	for a in sim.all_actors():
		_prev[a.id] = _cur[a.id]
	var evs := sim.step(frames)
	for a in sim.all_actors():
		_cur[a.id] = a.pos
		if a.alive and a.pos.distance_to(_prev[a.id]) > 4.0:      # a round start moved everyone: no gliding
			_prev[a.id] = a.pos
	_footsteps()
	_events(evs)
	_fuse_sounds()


func _surface_under(a: Actor) -> String:
	if a.pos.y < 0.05:
		return "sand"
	for b in map.boxes_near(a.pos.x - 0.3, a.pos.z - 0.3, a.pos.x + 0.3, a.pos.z + 0.3):
		if absf(b[4] - a.pos.y) < 0.03 and b[0] < a.pos.x + 0.3 and b[3] > a.pos.x - 0.3 and b[2] < a.pos.z + 0.3 and b[5] > a.pos.z - 0.3:
			var i := map.boxes.find(b)
			var mat: String = map.materials[i] if i >= 0 else "concrete"
			return "wood" if mat != "concrete" else "stone"
	return "stone"


func _footsteps() -> void:
	for a in sim.all_actors():
		var flat := Vector2(a.vel.x, a.vel.z).length()
		if not a.alive or not a.grounded or flat < 1.0 or a.stance == "slide":
			_step_dist[a.id] = Rules.STEP_STRIDE * 0.7
			continue
		_step_dist[a.id] += flat * Tuning.DT
		if _step_dist[a.id] >= Rules.STEP_STRIDE:
			_step_dist[a.id] = 0.0
			var quiet: bool = a.stance == "crouch"
			var db := -14.0 if quiet else (-3.0 if a.sprinting else -8.0)
			var stream := Sfx.step_for(_surface_under(a))
			if a.id == _viewed().id:
				Sfx.play_ui(self, stream, db - 3.0)
			else:
				Sfx.play_at(self, stream, a.pos, db, 7.0, 45.0)


func _fuse_sounds() -> void:
	var p := sim.player
	var fuse := 0
	if p.alive and p.grenade_fuse > 0:
		fuse = p.grenade_fuse
	else:
		for pr in sim.projectiles:
			if pr.kind == "frag" and pr.ownerId == p.id:
				fuse = pr.fuseTicks
	for mark in [120, 90, 60, 30]:
		if fuse == mark:
			Sfx.play_ui(self, Sfx.pick("tick"), -6.0)


# ---------- events -> effects and sounds ----------

func _gun_class(id: String) -> String:
	return Tuning.GUN_CLASS.get(id, "rifle")


func _events(evs: Array) -> void:
	var me := sim.player
	var shot_by: Dictionary = {}
	for e in evs:
		match e.type:
			"shot":
				shot_by[e.actorId] = e
				if e.actorId == _viewed().id:
					Sfx.play_ui(self, Sfx.shot_of(_gun_class(e.weapon)), -1.0)
					_muzzle_flash()
				else:
					Sfx.play_at(self, Sfx.shot_of(_gun_class(e.weapon)), e.pos, 1.0, 12.0, 140.0)
			"hit":
				_on_hit(e)
			"kill":
				_on_kill(e)
			"explosion":
				Fx.blast(_fx, e.pos)
				Sfx.play_at(self, Sfx.pick("boom"), e.pos, 3.0, 20.0, 170.0)
				var d: float = e.pos.distance_to(_viewed().eye())
				_shake = maxf(_shake, clampf(1.0 - d / 25.0, 0.0, 1.0))
			"smoke":
				Sfx.play_at(self, Sfx.pick("smoke"), e.pos, 0.0, 10.0, 80.0)
			"reload":
				if not e.done:
					var who := sim.actor_by_id(e.actorId)
					if who and who.id == _viewed().id:
						Sfx.play_ui(self, Sfx.pick("reload"), -5.0)
					elif who:
						Sfx.play_at(self, Sfx.pick("reload"), who.pos, -10.0, 6.0, 40.0)
			"gun_pickup":
				Sfx.play_at(self, Sfx.pick("pickup"), e.pos, -2.0, 6.0, 40.0)
			"pickup":
				Sfx.play_ui(self, Sfx.pick("pickup"), -2.0)
				hud.banner("+ AMMO", Hud.ACCENT)
				_banner_t = 1.0
			"refill":
				hud.banner("AMMO REFILLED", Hud.ACCENT)
				_banner_t = 1.5
			"round_end":
				var won: bool = e.winner == me.team
				hud.banner("ROUND WON" if won else ("ROUND DRAWN" if e.winner == "draw" else "ROUND LOST"), Hud.GREEN if won else Hud.RED)
				_banner_t = 2.8
			"match_end":
				var won2: bool = e.winner == me.team
				hud.set_end(("VICTORY  %d : %d" if won2 else "DEFEAT  %d : %d") % [e.scores[me.team], e.scores["B" if me.team == "A" else "A"]])
				hud.banner("")
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			"spawn":
				pass
	# tracers: from the muzzle to the first hit of the same shooter this tick, else along the line
	for id in shot_by:
		var s: Dictionary = shot_by[id]
		var end: Vector3 = s.pos + s.dir * 60.0
		for e in evs:
			if e.type == "hit" and e.actorId == id:
				end = e.pos
				break
		var from: Vector3 = s.pos + s.dir * 0.6 + Vector3(0, -0.1, 0)
		if id == _viewed().id and _muzzle != null:
			from = _muzzle.global_position
		Fx.tracer(_fx, from, end)
	if sim.rnd.freeze == 0 and _last_freeze > 0:
		Sfx.play_ui(self, Sfx.pick("beep"), -6.0)
		hud.banner("ROUND %d" % sim.rnd.n, Hud.ACCENT)
		_banner_t = 1.5
	_last_freeze = sim.rnd.freeze


func _on_hit(e: Dictionary) -> void:
	var me := sim.player
	if not e.has("targetId"):
		Fx.bullet_mark(_fx, e.pos, e.normal)
		Fx.puff(_fx, e.pos, e.normal, Color(0.82, 0.68, 0.48))
		return
	var target := sim.actor_by_id(e.targetId)
	Fx.puff(_fx, e.pos, e.get("normal", Vector3.UP), Color(0.6, 0.05, 0.05))
	if _soldiers.has(e.targetId):
		_soldiers[e.targetId].flash()
	if e.actorId == me.id and e.targetId != me.id:
		hud.hit_marker()
		Sfx.play_ui(self, Sfx.pick("hit"), -4.0)
	if e.targetId == me.id and target:
		Sfx.play_ui(self, Sfx.pick("hurt"), -2.0)
		_shake = maxf(_shake, 0.25)
		var from := sim.actor_by_id(e.actorId)
		var src: Vector3 = from.pos if from else e.pos
		var off := Vector2(src.x - me.pos.x, src.z - me.pos.z)
		var fw := Move.yaw_forward(_view_yaw)
		var rt := Move.yaw_right(_view_yaw)
		hud.damage_from(atan2(off.dot(rt), off.dot(fw)))


func _on_kill(e: Dictionary) -> void:
	var killer := sim.actor_by_id(e.actorId) if e.has("actorId") else null
	var victim := sim.actor_by_id(e.targetId)
	var kname := killer.name if killer else victim.name
	var kteam := killer.team if killer else victim.team
	var mine := killer != null and killer.id == sim.player.id
	hud.feed_kill(kname, kteam, victim.name, victim.team, e.weapon, e.get("zone", "") == "head", mine)
	if mine and victim.team != sim.player.team:
		hud.kill_marker()
		Sfx.play_ui(self, Sfx.pick("ding"), -3.0)


func _muzzle_flash() -> void:
	_flash.light_energy = 3.0
	_flash_mesh.visible = _muzzle != null
	get_tree().create_timer(Tuning.FEEDBACK.muzzleFlash).timeout.connect(func() -> void:
		_flash.light_energy = 0.0
		_flash_mesh.visible = false)


# ---------- rendering ----------

func _viewed() -> Actor:
	var p := sim.player
	if p.alive:
		return p
	_spectate_id = sim.watch_target(_spectate_id, false)
	if _spectate_id != 0:
		var a := sim.actor_by_id(_spectate_id)
		if a and a.alive:
			return a
	return p


func _process(delta: float) -> void:
	if sim == null:
		return
	var alpha := Engine.get_physics_interpolation_fraction()
	var viewed := _viewed()
	for a in sim.all_actors():
		var v: SoldierView = _soldiers[a.id]
		var pos: Vector3 = _prev[a.id].lerp(_cur[a.id], alpha) if started and not paused else _cur[a.id]
		v.refresh(pos, delta)
		var show: bool = a.alive or (sim.tick - a.death_tick) < Tuning.ticks(Tuning.DEATH.body)
		v.visible = show and a != viewed
	_camera(viewed, alpha, delta)
	_first_person(viewed, delta)
	_sync_world_objects()
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			hud.banner("")
	hud.update(sim, viewed, _view_yaw, delta)


func _camera(viewed: Actor, alpha: float, delta: float) -> void:
	var pos: Vector3 = _prev[viewed.id].lerp(_cur[viewed.id], alpha) if started and not paused else _cur[viewed.id]
	_eye_h = lerpf(_eye_h, viewed.eye_height(), minf(1.0, 14.0 * delta))
	if viewed.alive:
		pos.y += _eye_h
	else:
		pos.y += 0.5
	var yaw: float
	var pitch: float
	if viewed == sim.player and viewed.alive:
		yaw = _yaw + viewed.recoil_yaw
		pitch = clampf(_pitch + viewed.recoil_pitch, -1.5, 1.5)
	elif viewed.alive:
		yaw = lerp_angle(_view_yaw, viewed.aim_yaw, minf(1.0, 12.0 * delta))
		pitch = lerpf(_view_pitch, viewed.aim_pitch, minf(1.0, 12.0 * delta))
	else:
		yaw = _view_yaw
		pitch = lerpf(_view_pitch, 0.3, minf(1.0, 2.0 * delta))
	_view_yaw = yaw
	_view_pitch = pitch
	_cam.global_position = pos
	_shake = maxf(0.0, _shake - delta * 2.0)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * 0.04
	_cam.global_position += _cam.global_transform.basis * jitter
	_cam.rotation = Vector3(pitch, yaw, 0.0)
	var zoom := Weapons.zoom_of(viewed)
	_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(BASE_FOV) * 0.5) / zoom))


func _first_person(viewed: Actor, delta: float) -> void:
	if viewed.weapon != _gun_shown:
		_gun_shown = viewed.weapon
		if _gun_node:
			_gun_node.queue_free()
			_gun_node = null
		_muzzle = null
		if _gun_shown != "":
			_gun_node = GunModel.build(Tuning.GUN_CLASS[_gun_shown], _gun_shown)
			_gun_node.scale = Vector3.ONE * 0.82
			_add_arms(_gun_node, Tuning.GUN_CLASS[_gun_shown])
			_gun_holder.add_child(_gun_node)
			_muzzle = _gun_node.get_node("Muzzle")
			_flash.position = _gun_holder.position + _gun_node.position + _muzzle.position * 0.7
			_flash_mesh.position = _gun_node.position + _muzzle.position
	if _gun_node == null:
		return
	var holding_grenade := viewed.alive and viewed.grenade_fuse > 0
	_grenade_in_hand.visible = holding_grenade
	_gun_node.visible = viewed.alive and not holding_grenade and not Weapons.scope_shown(viewed)
	var rest := Vector3(0.16, -0.19, -0.32)
	var ads_pos := Vector3(0.0, -0.1, -0.28)
	var pos := rest.lerp(ads_pos, viewed.ads_t)
	var rot := Vector3.ZERO
	var flat := Vector2(viewed.vel.x, viewed.vel.z).length()
	if viewed.grounded and flat > 1.0:
		_bob += flat * delta * 2.4
		pos.y += sin(_bob) * 0.006
		pos.x += cos(_bob * 0.5) * 0.004
	if viewed.sprinting:
		rot += Vector3(-0.35, 0.5, 0.1)
		pos += Vector3(-0.03, -0.02, 0.0)
	var since := sim.tick - viewed.last_shot_tick
	if since < 12:
		var k := exp(-float(since) / 3.0)
		pos.z += 0.05 * k
		rot.x += 0.05 * k
	if viewed.reloading:
		var total := maxi(1, Tuning.ticks(Tuning.GUNS[viewed.weapon].reload))
		var prog := 1.0 - float(viewed.reload_ticks) / total
		var dip := sin(clampf(prog, 0.0, 1.0) * PI)
		pos.y -= 0.12 * dip
		rot.x += 0.6 * dip
		rot.z += 0.3 * dip
	if viewed.switch_lock > 0:
		var sw := float(viewed.switch_lock) / Tuning.ticks(Tuning.SWITCH_TIME)
		pos.y -= 0.2 * sw
	_gun_node.position = _gun_node.position.lerp(pos, minf(1.0, 18.0 * delta))
	_gun_node.rotation = _gun_node.rotation.lerp(rot, minf(1.0, 18.0 * delta))


## Sleeved forearms and gloves on the gun: the right hand on the grip, the left on the front (not on pistols).
func _add_arms(gun: Node3D, gun_class: String) -> void:
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.2, 0.25, 0.3)
	sleeve.roughness = 0.9
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.08, 0.08, 0.09)
	glove.roughness = 0.8
	var right_at := Vector3(0.0, -0.1, 0.02)
	var left_at := Vector3(0.0, -0.06, -0.3)
	match gun_class:
		"pistol":
			right_at = Vector3(0.0, -0.06, 0.0)
		"shotgun", "sniper", "marksman":
			left_at = Vector3(0.0, -0.05, -0.36)
		"launcher":
			right_at = Vector3(0.0, -0.11, -0.1)
			left_at = Vector3(0.0, -0.1, -0.45)
	for hand in [["R", right_at, 1.0], ["L", left_at, -1.0]]:
		if hand[0] == "L" and gun_class == "pistol":
			continue
		var h := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.075, 0.07, 0.11)
		hb.material = glove
		h.mesh = hb
		h.position = hand[1]
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(h)
		var a := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.085, 0.085, 0.5)
		ab.material = sleeve
		a.mesh = ab
		a.position = hand[1] + Vector3(0.12 * hand[2], -0.16, 0.3)
		a.rotation = Vector3(-0.35, -0.38 * hand[2], 0.0)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(a)


func _sync_world_objects() -> void:
	# dropped guns
	var seen := {}
	for g in sim.guns:
		seen[g.id] = true
		if not _drops.has(g.id):
			var n := GunModel.build(Tuning.GUN_CLASS[g.weapon], g.weapon)
			n.scale = Vector3.ONE * 1.1
			n.position = g.pos + Vector3(0, 0.12, 0)
			n.rotation = Vector3(0, float(g.id) * 1.3, PI * 0.5)
			add_child(n)
			_drops[g.id] = n
	for id in _drops.keys():
		if not seen.has(id):
			_drops[id].queue_free()
			_drops.erase(id)
	# ammo crates
	var seen_c := {}
	for c in sim.pickups:
		seen_c[c.id] = true
		if not _crates.has(c.id):
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 0.32, 0.36)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.3, 0.4, 0.22)
			m.roughness = 0.7
			bm.material = m
			mi.mesh = bm
			mi.position = c.pos + Vector3(0, 0.16, 0)
			var lab := Label3D.new()
			lab.text = "AMMO"
			lab.font_size = 48
			lab.pixel_size = 0.004
			lab.modulate = Color(0.95, 0.9, 0.6)
			lab.position = Vector3(0, 0.17, 0)
			lab.rotation_degrees.x = -90
			lab.shaded = false
			mi.add_child(lab)
			add_child(mi)
			_crates[c.id] = mi
	for id in _crates.keys():
		if not seen_c.has(id):
			_crates[id].queue_free()
			_crates.erase(id)
	# grenades and missiles in flight
	var seen_p := {}
	for p in sim.projectiles:
		seen_p[p.id] = true
		if not _projs.has(p.id):
			var mi2 := MeshInstance3D.new()
			var shape: Mesh
			var col := Color(0.25, 0.3, 0.2)
			if p.kind == "missile":
				var bx := BoxMesh.new()
				bx.size = Vector3(0.1, 0.1, 0.5)
				shape = bx
				col = Color(0.3, 0.32, 0.25)
			else:
				var sp := SphereMesh.new()
				sp.radius = 0.07 if p.kind == "frag" else 0.06
				sp.height = sp.radius * 2.0
				shape = sp
				if p.kind == "smoke":
					col = Color(0.6, 0.62, 0.65)
			var m2 := StandardMaterial3D.new()
			m2.albedo_color = col
			m2.metallic = 0.4
			shape.material = m2
			mi2.mesh = shape
			add_child(mi2)
			_projs[p.id] = mi2
		_projs[p.id].global_position = p.pos
		if p.kind == "missile":
			_projs[p.id].look_at(p.pos + p.vel, Vector3.UP)
	for id in _projs.keys():
		if not seen_p.has(id):
			_projs[id].queue_free()
			_projs.erase(id)
	# smoke clouds
	var seen_s := {}
	for c in sim.clouds:
		seen_s[c.id] = true
		if not _clouds.has(c.id):
			var mi3 := MeshInstance3D.new()
			var sp2 := SphereMesh.new()
			sp2.radius = Tuning.SMOKE.radius
			sp2.height = Tuning.SMOKE.radius * 2.0
			sp2.radial_segments = 24
			sp2.rings = 12
			var m3 := StandardMaterial3D.new()
			m3.albedo_color = Color(0.78, 0.78, 0.8, 0.97)
			m3.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m3.cull_mode = BaseMaterial3D.CULL_DISABLED
			m3.roughness = 1.0
			sp2.material = m3
			mi3.mesh = sp2
			mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi3)
			_clouds[c.id] = mi3
		var node: MeshInstance3D = _clouds[c.id]
		node.global_position = c.pos
		var life_total := Tuning.ticks(Tuning.SMOKE.duration)
		var age: int = life_total - c.ticksLeft
		node.scale = Vector3.ONE * clampf(float(age) / 40.0, 0.2, 1.0)
		var m4: StandardMaterial3D = (node.mesh as SphereMesh).material
		m4.albedo_color.a = clampf(float(c.ticksLeft) / 150.0, 0.0, 0.97)
	for id in _clouds.keys():
		if not seen_s.has(id):
			_clouds[id].queue_free()
			_clouds.erase(id)

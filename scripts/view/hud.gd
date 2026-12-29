class_name Hud
extends CanvasLayer
## All 2D UI, built in code: bars, ammo, crosshair, markers, damage arcs, kill feed, round info, scoreboard,
## buy menu, radar, scope, menus. Reads the Sim and the Game; writes nothing back except buy orders and menu choices.

signal buy_requested(gun_id: String)
signal start_requested(difficulty: String)
signal resume_requested
signal restart_requested
signal sensitivity_changed(value: float)
signal volume_changed(value: float)

const COL_TEXT := Color(1, 0.96, 0.85)
const COL_A := Color(0.35, 0.6, 1.0)
const COL_B := Color(1.0, 0.55, 0.25)

var _root: Control
var _hp_fill: ColorRect
var _hp_text: Label
var _armour_fill: ColorRect
var _armour_text: Label
var _gun_label: Label
var _ammo_label: Label
var _slots_label: Label
var _nades_label: Label
var _money_label: Label
var _round_label: Label
var _sub_label: Label
var _banner: Label
var _prompt: Label
var _fuse: Label
var _spectate: Label
var _feed: VBoxContainer
var _cross: Array[ColorRect] = []
var _hitmark: Label
var _killmark: Label
var _scope: ColorRect
var _vignette: ColorRect
var _arcs: ArcLayer
var _radar: Radar
var _mapbox: MapBox
var _score_panel: PanelContainer
var _score_text: RichTextLabel
var _buy_panel: PanelContainer
var _buy_title: Label
var _buy_buttons: Dictionary = {}
var _menu: PanelContainer
var _pause: PanelContainer
var _end_panel: PanelContainer
var _end_text: Label

var _prev_hp := 100.0
var _hp_cue := ""
var _hp_cue_t := 0.0
var _hit_t := 0.0
var _kill_t := 0.0
var _feed_lines: Array = []         # {label, t}


class ArcLayer extends Control:
	var arcs: Array = []             # {angle, t}

	func _process(delta: float) -> void:
		for a in arcs:
			a.t -= delta
		arcs = arcs.filter(func(a: Dictionary) -> bool: return a.t > 0.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		for a in arcs:
			var alpha: float = clampf(a.t / Tuning.FEEDBACK.arc, 0.0, 1.0)
			draw_arc(c, 150.0, a.angle - PI * 0.5 - 0.35, a.angle - PI * 0.5 + 0.35, 16, Color(1.0, 0.25, 0.2, alpha), 7.0)


class Radar extends Control:
	var walls: Array = []            # [x0, z0, x1, z1]
	var blips: Array = []            # {pos, team}
	var centre := Vector3.ZERO
	var yaw := 0.0
	var range_m := 20.0
	const RADIUS := 85.0

	func _draw() -> void:
		var c := Vector2(RADIUS, RADIUS)
		draw_circle(c, RADIUS, Color(0.05, 0.06, 0.07, 0.55))
		var scale := RADIUS / range_m
		var fw := Vector2(-sin(yaw), -cos(yaw))
		var rt := Vector2(cos(yaw), -sin(yaw))
		for w in walls:
			if w[2] < centre.x - range_m or w[0] > centre.x + range_m or w[3] < centre.z - range_m or w[1] > centre.z + range_m:
				continue
			var pts := PackedVector2Array()
			for corner in [Vector2(w[0], w[1]), Vector2(w[2], w[1]), Vector2(w[2], w[3]), Vector2(w[0], w[3])]:
				var off: Vector2 = corner - Vector2(centre.x, centre.z)
				pts.append(c + Vector2(off.dot(rt), -off.dot(fw)) * scale)
			draw_colored_polygon(pts, Color(0.55, 0.55, 0.55, 0.45))
		for b in blips:
			var off2 := Vector2(b.pos.x - centre.x, b.pos.z - centre.z)
			var p := c + Vector2(off2.dot(rt), -off2.dot(fw)) * scale
			if (p - c).length() > RADIUS - 3.0:
				p = c + (p - c).normalized() * (RADIUS - 3.0)
			draw_circle(p, 4.0 if b.team == "B" else 3.0, COL_B if b.team == "B" else COL_A)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 5), c + Vector2(-5, 5)]), Color(1, 1, 1, 0.95))
		draw_arc(c, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)


class MapBox extends Control:
	var walls: Array = []            # [x0, z0, x1, z1]
	var dots: Array = []             # {pos, team, me, yaw}
	var bounds_min := Vector2.ZERO
	var bounds_size := Vector2(90, 80)

	func _draw() -> void:
		var k := minf(size.x / bounds_size.x, size.y / bounds_size.y)
		var origin := (size - bounds_size * k) * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.07, 0.6))
		for w in walls:
			var a := origin + (Vector2(w[0], w[1]) - bounds_min) * k
			var b := origin + (Vector2(w[2], w[3]) - bounds_min) * k
			draw_rect(Rect2(a, b - a), Color(0.55, 0.55, 0.55, 0.5))
		for d in dots:
			var p := origin + (Vector2(d.pos.x, d.pos.z) - bounds_min) * k
			if d.me:
				var fw := Vector2(-sin(d.yaw), -cos(d.yaw))
				var rt := Vector2(cos(d.yaw), -sin(d.yaw))
				draw_colored_polygon(PackedVector2Array([p + fw * 7.0, p - fw * 4.0 + rt * 4.5, p - fw * 4.0 - rt * 4.5]), Color(1, 1, 1))
			else:
				draw_circle(p, 3.2, COL_A if d.team == "A" else COL_B)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.4), false, 1.5)


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_vignette = _rect(Color(0.8, 0.05, 0.02, 0.0))
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_scope()
	_arcs = ArcLayer.new()
	_arcs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_arcs)
	_build_crosshair()
	_build_bars()
	_build_top()
	_build_feed_and_radar()
	_build_panels()


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	return r


func _label(text: String, size: int, parent: Node = null) -> Label:
	var l := _make_label(text, size)
	(parent if parent else _root).add_child(l)
	return l


func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", COL_TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_scope() -> void:
	_scope = ColorRect.new()
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(uv);
	float line = step(abs(uv.x), 0.0012) + step(abs(uv.y), 0.0012);
	COLOR = vec4(0.0, 0.0, 0.0, max(step(0.78, d), line * step(d, 0.78)));
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_scope.material = m
	_scope.visible = false
	_root.add_child(_scope)


func _build_crosshair() -> void:
	var center := Control.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	for i in 4:
		var r := ColorRect.new()
		r.color = Color(1, 1, 1, 0.9)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(r)
		_cross.append(r)
	_hitmark = _label("╳", 40, center)
	_hitmark.position = Vector2(-22, -30)
	_hitmark.add_theme_color_override("font_color", Color(1, 1, 1))
	_hitmark.visible = false
	_killmark = _label("╳", 64, center)
	_killmark.position = Vector2(-34, -46)
	_killmark.add_theme_color_override("font_color", Color(1, 0.2, 0.15))
	_killmark.visible = false
	_fuse = _label("", 26, center)
	_fuse.position = Vector2(-30, 40)
	_fuse.size = Vector2(60, 30)
	_fuse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt = _label("", 24, center)
	_prompt.position = Vector2(-200, 90)
	_prompt.size = Vector2(400, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _bar(parent: Control, y: float, color: Color) -> Array:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = Vector2(32, y)
	bg.size = Vector2(260, 22)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(2, 2)
	fill.size = Vector2(256, 18)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	var txt := _label("", 16, bg)
	txt.position = Vector2(8, -4)
	return [fill, txt]


func _build_bars() -> void:
	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(anchor)
	var a := _bar(anchor, -86, Color("#4fb86a"))
	_hp_fill = a[0]
	_hp_text = a[1]
	var b := _bar(anchor, -56, Color("#5E8C87"))
	_armour_fill = b[0]
	_armour_text = b[1]
	var right := Control.new()
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right)
	_gun_label = _label("", 22, right)
	_gun_label.position = Vector2(-420, -130)
	_gun_label.size = Vector2(390, 30)
	_gun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label = _label("", 44, right)
	_ammo_label.position = Vector2(-420, -100)
	_ammo_label.size = Vector2(390, 56)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_slots_label = _label("", 18, right)
	_slots_label.position = Vector2(-420, -44)
	_slots_label.size = Vector2(390, 24)
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_nades_label = _label("", 18, right)
	_nades_label.position = Vector2(-420, -22)
	_nades_label.size = Vector2(390, 24)
	_nades_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_label = _label("", 30, anchor)
	_money_label.position = Vector2(32, -130)
	_money_label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.55))


func _build_top() -> void:
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	_round_label = _label("", 30, top)
	_round_label.position = Vector2(-300, 12)
	_round_label.size = Vector2(600, 40)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label = _label("", 20, top)
	_sub_label.position = Vector2(-300, 52)
	_sub_label.size = Vector2(600, 28)
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner = _label("", 56, top)
	_banner.position = Vector2(-500, 150)
	_banner.size = Vector2(1000, 80)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spectate = _label("", 26, top)
	_spectate.position = Vector2(-400, 100)
	_spectate.size = Vector2(800, 34)
	_spectate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_feed_and_radar() -> void:
	var left := Control.new()
	left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	_mapbox = MapBox.new()
	_mapbox.position = Vector2(20, 14)
	_mapbox.size = Vector2(190, 170)
	_mapbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_mapbox)
	var right := Control.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right)
	_feed = VBoxContainer.new()
	_feed.position = Vector2(-420, 12)
	_feed.size = Vector2(400, 120)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_feed)
	_radar = Radar.new()
	_radar.position = Vector2(-194, 150)
	_radar.size = Vector2(170, 170)
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_radar)


func _panel(w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(w, h)
	p.position = Vector2(-w * 0.5, -h * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.07, 0.86)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	_root.add_child(p)
	return p


func _build_panels() -> void:
	_score_panel = _panel(760, 420)
	_score_text = RichTextLabel.new()
	_score_text.bbcode_enabled = true
	_score_text.fit_content = true
	_score_text.custom_minimum_size = Vector2(720, 380)
	_score_text.add_theme_font_size_override("normal_font_size", 20)
	_score_text.add_theme_font_size_override("bold_font_size", 20)
	_score_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_panel.add_child(_score_text)
	_score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_buy_panel = _panel(900, 470)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	_buy_panel.add_child(bv)
	_buy_title = _label("BUY", 28, bv)
	var cats := [
		["Pistols", ["glock18", "deagle"]], ["Shotguns", ["breaker12", "xm1014"]], ["SMGs", ["p90", "hornet", "wren"]],
		["Rifles", ["kestrel", "aug", "ak47"]], ["Marksman and snipers", ["harrier", "awp", "longwatch"]],
		["Machine guns and heavy", ["gannet", "m249", "hailstone", "petrel"]],
	]
	for c in cats:
		var title := _label(c[0], 18, bv)
		title.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		bv.add_child(row)
		for id in c[1]:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(205, 44)
			btn.add_theme_font_size_override("font_size", 15)
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(func() -> void: buy_requested.emit(id))
			row.add_child(btn)
			_buy_buttons[id] = btn
	var hint := _label("Click a gun to buy it. B or Esc closes.", 16, bv)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))

	_menu = _panel(560, 360)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	_menu.add_child(mv)
	var t := _label("BREACHLINE", 52, mv)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label("5 v 5 · first to 8 rounds · Sandgate", 20, mv)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pick := _label("Choose the enemy's skill to start:", 22, mv)
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for d in ["recruit", "regular", "veteran"]:
		var b := Button.new()
		b.text = d.capitalize()
		b.custom_minimum_size = Vector2(0, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: start_requested.emit(d))
		mv.add_child(b)
	_menu.visible = true

	_pause = _panel(520, 360)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause.add_child(pv)
	var pt := _label("PAUSED", 40, pv)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rb := Button.new()
	rb.text = "Resume (click)"
	rb.custom_minimum_size = Vector2(0, 50)
	rb.focus_mode = Control.FOCUS_NONE
	rb.pressed.connect(func() -> void: resume_requested.emit())
	pv.add_child(rb)
	pv.add_child(_make_label("Mouse sensitivity", 18))
	var sens := HSlider.new()
	sens.min_value = 0.0005
	sens.max_value = 0.006
	sens.step = 0.0001
	sens.value = 0.0022
	sens.custom_minimum_size = Vector2(0, 24)
	sens.value_changed.connect(func(v: float) -> void: sensitivity_changed.emit(v))
	pv.add_child(sens)
	pv.add_child(_make_label("Volume", 18))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = 0.8
	vol.custom_minimum_size = Vector2(0, 24)
	vol.value_changed.connect(func(v: float) -> void: volume_changed.emit(v))
	pv.add_child(vol)
	var qb := Button.new()
	qb.text = "Quit"
	qb.custom_minimum_size = Vector2(0, 44)
	qb.focus_mode = Control.FOCUS_NONE
	qb.pressed.connect(func() -> void: get_tree().quit())
	pv.add_child(qb)

	_end_panel = _panel(560, 260)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 12)
	_end_panel.add_child(ev)
	_end_text = _label("", 44, ev)
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var eb := Button.new()
	eb.text = "New match (R)"
	eb.custom_minimum_size = Vector2(0, 52)
	eb.focus_mode = Control.FOCUS_NONE
	eb.pressed.connect(func() -> void: restart_requested.emit())
	ev.add_child(eb)


# ---------- called by Game ----------

func set_walls(map: GameMap) -> void:
	_mapbox.bounds_min = Vector2(map.bounds_min.x, map.bounds_min.z)
	_mapbox.bounds_size = Vector2(map.bounds_max.x - map.bounds_min.x, map.bounds_max.z - map.bounds_min.z)
	var floor_top := 2.4
	for b in map.boxes:
		var top: float = b[4]
		if top >= floor_top + 1.5 - 0.001 and (b[4] - b[1]) >= 0.5 and b[1] <= floor_top + 0.001:
			_radar.walls.append([b[0], b[2], b[3], b[5]])


func show_menu(on: bool) -> void:
	_menu.visible = on


func show_pause(on: bool) -> void:
	_pause.visible = on


func buy_visible() -> bool:
	return _buy_panel.visible


func set_buy_visible(on: bool) -> void:
	_buy_panel.visible = on


func feed_line(text: String, mine: bool) -> void:
	var l := _make_label(text, 18)
	_feed.add_child(l)
	if mine:
		l.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	_feed_lines.append({"label": l, "t": Tuning.KILL_FEED.life})
	while _feed_lines.size() > Tuning.KILL_FEED.lines:
		var old: Dictionary = _feed_lines.pop_front()
		old.label.queue_free()


func hit_marker() -> void:
	_hit_t = Tuning.FEEDBACK.hitmarker


func kill_marker() -> void:
	_kill_t = Tuning.FEEDBACK.killmarker


func damage_from(angle: float) -> void:
	_arcs.arcs.append({"angle": angle, "t": Tuning.FEEDBACK.arc})
	_vignette.color.a = 0.28


func set_end(text: String) -> void:
	_end_text.text = text
	_end_panel.visible = text != ""


func banner(text: String) -> void:
	_banner.text = text


func update(sim: Sim, viewed: Actor, view_yaw: float, delta: float) -> void:
	var p := sim.player
	var rnd: Dictionary = sim.rnd
	# round line
	var secs := int(ceil(float(sim.time_left) / Tuning.TICK_RATE))
	var mine := p.team
	var theirs := "B" if mine == "A" else "A"
	_round_label.text = "ROUND %d      %d : %d      %d:%02d" % [rnd.n, rnd.wins[mine], rnd.wins[theirs], secs / 60, secs % 60]
	if rnd.freeze > 0:
		_sub_label.text = "FREEZE  %d   ·   B to buy" % int(ceil(float(rnd.freeze) / Tuning.TICK_RATE))
	elif sim.buy_open():
		var left := Tuning.ticks(Tuning.ROUNDS.buy) - (Tuning.ticks(Tuning.ROUNDS.time) - sim.time_left)
		_sub_label.text = "Buy time %d s   ·   B" % int(ceil(float(left) / Tuning.TICK_RATE))
	else:
		_sub_label.text = ""
	_money_label.text = "$ %d" % rnd.money
	# health and armour (of the viewed soldier)
	var hp := viewed.hp
	if hp < _prev_hp - 0.01:
		_hp_cue = "damage"
		_hp_cue_t = 0.3
	elif hp > _prev_hp + 0.01:
		_hp_cue = "regen"
		_hp_cue_t = 0.3
	_prev_hp = hp
	_hp_cue_t -= delta
	var col := Color("#4fb86a")
	if _hp_cue_t > 0.0:
		col = Color("#ff5a4a") if _hp_cue == "damage" else Color("#9af0aa")
	elif hp < 35.0:
		col = Color("#e0a030")
	_hp_fill.color = col
	_hp_fill.size.x = 256.0 * clampf(hp / 100.0, 0.0, 1.0)
	_hp_text.text = ("Dead" if not viewed.alive else "HP %d%s" % [ceili(hp), "  LOW" if hp < 35.0 else ""])
	_armour_fill.size.x = 256.0 * clampf(viewed.armour / 100.0, 0.0, 1.0)
	_armour_text.text = "Armour %d" % ceili(viewed.armour)
	# weapon block
	if viewed.weapon != "":
		var g: Dictionary = Tuning.GUNS[viewed.weapon]
		_gun_label.text = Tuning.GUN_NAMES[viewed.weapon]
		_ammo_label.text = "%d / %d" % [viewed.mag, viewed.reserve[viewed.slot]]
		_ammo_label.add_theme_color_override("font_color", Color("#ff4a3a") if viewed.mag == 0 else COL_TEXT)
		var parts: Array = []
		for s in 3:
			var sg := viewed.slot_gun(s)
			if sg != "":
				parts.append(("[%d %s]" if s == viewed.slot else "%d %s") % [s + 1, Tuning.GUN_NAMES[sg]])
		_slots_label.text = "   ".join(parts) + ("   reloading…" if viewed.reloading else "")
	_nades_label.text = "G frag ×%d   H smoke ×%d" % [viewed.grenades, viewed.smokes] if viewed.id == Actor.PLAYER_ID else ""
	# crosshair
	var spread := Weapons.spread_rad(viewed)
	var gap := 4.0 + spread * 400.0
	_cross[0].position = Vector2(-gap - 10, -1)
	_cross[0].size = Vector2(10, 2)
	_cross[1].position = Vector2(gap, -1)
	_cross[1].size = Vector2(10, 2)
	_cross[2].position = Vector2(-1, -gap - 10)
	_cross[2].size = Vector2(2, 10)
	_cross[3].position = Vector2(-1, gap)
	_cross[3].size = Vector2(2, 10)
	var scoped := Weapons.scope_shown(viewed)
	_scope.visible = scoped
	for c in _cross:
		c.visible = viewed.alive and not scoped and viewed.id == Actor.PLAYER_ID
	_hit_t -= delta
	_kill_t -= delta
	_hitmark.visible = _hit_t > 0.0
	_killmark.visible = _kill_t > 0.0
	_vignette.color.a = maxf(0.0, _vignette.color.a - delta * 0.6)
	# grenade countdown under the crosshair
	var fuse := 0
	if p.alive and p.grenade_fuse > 0:
		fuse = p.grenade_fuse
	else:
		for pr in sim.projectiles:
			if pr.kind == "frag" and pr.ownerId == p.id:
				fuse = maxi(pr.fuseTicks, 1)
	_fuse.visible = fuse > 0
	if fuse > 0:
		_fuse.text = "%.1f" % (float(fuse) / Tuning.TICK_RATE)
		_fuse.add_theme_color_override("font_color", Color("#ff4a3a") if fuse < 60 else Color("#f2f2f2"))
		_fuse.add_theme_font_size_override("font_size", 32 if fuse < 60 else 26)
	# E prompt
	var reach: Variant = Weapons.gun_in_reach(sim, p) if p.alive else null
	_prompt.text = "E  take %s" % Tuning.GUN_NAMES[reach.weapon] if reach != null else ""
	# kill feed fade
	for f in _feed_lines.duplicate():
		f.t -= delta
		if f.t <= 0.0:
			f.label.queue_free()
			_feed_lines.erase(f)
		elif f.t < 1.0:
			f.label.modulate.a = f.t
	# spectate
	if not p.alive and viewed != p:
		_spectate.text = "Watching %s   ·   click for the next" % viewed.name
	elif not p.alive:
		_spectate.text = "You died"
	else:
		_spectate.text = ""
	# radar
	_radar.visible = p.alive
	if p.alive:
		_radar.centre = p.pos
		_radar.yaw = view_yaw
		_radar.range_m = Tuning.radar_range(p.weapon)
		_radar.blips = []
		for o in sim.all_actors():
			if o.alive and o.id != p.id and p.pos.distance_to(o.pos) <= _radar.range_m:
				var q: Vector3 = o.pos
				if o.team != p.team:
					q = Vector3((floorf(q.x / 3.0) + 0.5) * 3.0, q.y, (floorf(q.z / 3.0) + 0.5) * 3.0)
				_radar.blips.append({"pos": q, "team": o.team})
		_radar.queue_redraw()
	# map box: everyone, from above
	_mapbox.walls = _radar.walls
	_mapbox.dots = []
	for o in sim.all_actors():
		if o.alive:
			_mapbox.dots.append({"pos": o.pos, "team": o.team, "me": o.id == viewed.id, "yaw": view_yaw if o.id == viewed.id else o.yaw})
	_mapbox.queue_redraw()
	# panels
	_score_panel.visible = Input.is_action_pressed("scoreboard") and not _menu.visible
	if _score_panel.visible:
		_score_text.text = _score_bbcode(sim)
	if _buy_panel.visible:
		_refresh_buy(sim)


func _score_bbcode(sim: Sim) -> String:
	var s := "[center][b]SCOREBOARD[/b]   first to %d rounds   (you are team %s)[/center]\n\n" % [Tuning.ROUNDS.wins, sim.player.team]
	for team in [sim.player.team, "B" if sim.player.team == "A" else "A"]:
		var col := "#5a9aff" if team == "A" else "#ff8c40"
		s += "[color=%s][b]Team %s — %d rounds[/b][/color]\n" % [col, team, sim.rnd.wins[team]]
		s += "[table=4][cell]Name[/cell][cell]Kills[/cell][cell]Deaths[/cell][cell]Assists[/cell]\n"
		for a in sim.all_actors():
			if a.team == team:
				s += "[cell]%s%s[/cell][cell]%d[/cell][cell]%d[/cell][cell]%d[/cell]\n" % [a.name, "" if a.alive else "  ✝", a.kills, a.deaths, a.assists]
		s += "[/table]\n"
	return s


func _refresh_buy(sim: Sim) -> void:
	_buy_title.text = "BUY      $ %d%s" % [sim.rnd.money, "" if sim.buy_open() else "      (closed: you must be near your start pad in the freeze or the first 15 s)"]
	for id in _buy_buttons:
		var b: Button = _buy_buttons[id]
		var g: Dictionary = Tuning.GUNS[id]
		var reason := sim.buy_check(id)
		b.text = "%s\n$%d  ·  %d dmg  ·  %d/%d" % [Tuning.GUN_NAMES[id], Tuning.PRICES[id], g.dn, g.mag, g.reserve]
		b.disabled = reason != ""
		b.tooltip_text = reason

class_name Hud
extends CanvasLayer
## All 2D UI, drawn in code in the style of a classic tactical shooter: condensed type, dark glass panels, pale-blue icons,
## a score bar with alive pips, circular radar, health / ammo blocks, kill feed with gun icons, a five-column buy menu and a table scoreboard.
## Reads the Sim; writes nothing back except buy orders and menu choices.

signal buy_requested(gun_id: String)
signal start_requested(difficulty: String)
signal resume_requested
signal restart_requested
signal sensitivity_changed(value: float)
signal volume_changed(value: float)

const ACCENT := Color(0.62, 0.78, 1.0)
const COL_A := Color(0.42, 0.64, 1.0)
const COL_B := Color(1.0, 0.62, 0.28)
const PANEL := Color(0.06, 0.07, 0.09, 0.74)
const PANEL_LINE := Color(1, 1, 1, 0.13)
const TEXT := Color(0.96, 0.96, 0.94)
const DIM := Color(0.75, 0.8, 0.88, 0.7)
const GREEN := Color(0.55, 0.95, 0.5)
const RED := Color(1.0, 0.32, 0.27)

static var _box: StyleBoxFlat

var _root: Control
var _theme: Theme
var _topbar: TopBar
var _health: HealthBlock
var _ammo: AmmoBlock
var _slots: SlotList
var _feed: KillFeed
var _radar: Radar
var _mapbox: MapBox
var _arcs: ArcLayer
var _scoreboard: Scoreboard
var _buy: BuyMenu
var _banner: Banner
var _cross: Array[ColorRect] = []
var _hitmark: Label
var _killmark: Label
var _scope: ColorRect
var _vignette: ColorRect
var _fuse: Label
var _prompt: Label
var _spectate: Label
var _menu: PanelContainer
var _pause: PanelContainer
var _end_panel: PanelContainer
var _end_text: Label

var _hit_t := 0.0
var _kill_t := 0.0
var _prev_money := -1
var _prev_hp := 100.0


# ---------- drawing helpers shared by the custom controls ----------

static func panel(ci: CanvasItem, rect: Rect2, color: Color = PANEL, line: Color = PANEL_LINE, radius: int = 5) -> void:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.set_border_width_all(1)
		_box.anti_aliasing = true
	_box.bg_color = color
	_box.border_color = line
	_box.set_corner_radius_all(radius)
	ci.draw_style_box(_box, rect)


static func txt(ci: CanvasItem, s: String, pos: Vector2, size: int, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, _width: float = -1.0, shadow: bool = true) -> void:
	var f: Font = ci.get_theme_default_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w * 0.5
	if shadow:
		ci.draw_string(f, p + Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.7))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func text_w(ci: CanvasItem, s: String, size: int) -> float:
	return ci.get_theme_default_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


# ---------- custom controls ----------

class TopBar extends Control:
	var timer := "1:45"
	var round_n := 1
	var me_score := 0
	var them_score := 0
	var me_alive := 5
	var them_alive := 5
	var sub := ""

	func _draw() -> void:
		var cx := size.x * 0.5
		Hud.panel(self, Rect2(cx - 68, 0, 136, 58))
		Hud.txt(self, "ROUND %d" % round_n, Vector2(cx, 17), 14, Hud.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
		Hud.txt(self, timer, Vector2(cx, 50), 40, Hud.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
		draw_rect(Rect2(cx - 68, 0, 136, 3), Color(1, 1, 1, 0.35))
		Hud.panel(self, Rect2(cx - 68 - 92, 0, 88, 50), Color(0.08, 0.12, 0.2, 0.8), Color(Hud.COL_A, 0.5))
		Hud.txt(self, str(me_score), Vector2(cx - 68 - 48, 42), 42, Hud.COL_A, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
		Hud.panel(self, Rect2(cx + 68 + 4, 0, 88, 50), Color(0.2, 0.12, 0.06, 0.8), Color(Hud.COL_B, 0.5))
		Hud.txt(self, str(them_score), Vector2(cx + 68 + 48, 42), 42, Hud.COL_B, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
		for i in 5:
			var xl := cx - 68 - 92 + 8 + i * 15
			draw_rect(Rect2(xl, 56, 11, 6), Hud.COL_A if i < me_alive else Color(1, 1, 1, 0.12))
			var xr := cx + 68 + 12 + i * 15
			draw_rect(Rect2(xr, 56, 11, 6), Hud.COL_B if i < them_alive else Color(1, 1, 1, 0.12))
		if sub != "":
			Hud.txt(self, sub, Vector2(cx, 88), 20, Hud.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.0)


class HealthBlock extends Control:
	var hp := 100.0
	var armour := 100.0
	var alive := true
	var money := 0
	var cue := ""
	var cue_t := 0.0
	var pops: Array = []        # {text, t, color}

	func _process(delta: float) -> void:
		for p in pops:
			p.t -= delta
		pops = pops.filter(func(p: Dictionary) -> bool: return p.t > 0.0)
		queue_redraw()

	func _draw() -> void:
		Hud.txt(self, "$%d" % money, Vector2(4, 34), 34, Hud.GREEN)
		var w := Hud.text_w(self, "$%d" % money, 34)
		var py := 0.0
		for p in pops:
			Hud.txt(self, p.text, Vector2(w + 18, 34 - py), 26, Color(p.color, clampf(p.t * 2.0, 0.0, 1.0)))
			py += 22.0
		Hud.panel(self, Rect2(0, 46, 330, 78))
		var low := hp < 35.0 and alive
		var hp_col := Hud.TEXT
		if cue_t > 0.0 and cue == "damage":
			hp_col = Hud.RED
		elif cue_t > 0.0:
			hp_col = Hud.GREEN
		elif low:
			hp_col = Color(1.0, 0.55, 0.3)
		# cross
		var c := Vector2(26, 85)
		draw_rect(Rect2(c - Vector2(5, 14), Vector2(10, 28)), hp_col)
		draw_rect(Rect2(c - Vector2(14, 5), Vector2(28, 10)), hp_col)
		Hud.txt(self, "Dead" if not alive else str(ceili(hp)), Vector2(52, 108), 58, hp_col)
		draw_rect(Rect2(52, 114, 100, 4), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(52, 114, 100.0 * clampf(hp / 100.0, 0.0, 1.0), 4), hp_col)
		# shield
		var sx := 190.0
		var sp := PackedVector2Array([Vector2(sx, 70), Vector2(sx + 26, 70), Vector2(sx + 26, 88), Vector2(sx + 13, 102), Vector2(sx, 88)])
		draw_colored_polygon(sp, Hud.ACCENT)
		Hud.txt(self, str(ceili(armour)), Vector2(sx + 38, 108), 58, Hud.TEXT)
		draw_rect(Rect2(sx + 38, 114, 80, 4), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(sx + 38, 114, 80.0 * clampf(armour / 100.0, 0.0, 1.0), 4), Hud.ACCENT)


class AmmoBlock extends Control:
	var weapon := ""
	var mag := 0
	var reserve := 0
	var reloading := false
	var frag := 0
	var smoke := 0
	var show_grenades := true

	func _draw() -> void:
		var w := size.x
		Hud.panel(self, Rect2(0, 0, w, 78))
		if weapon == "":
			return
		GunIcon.draw(self, Rect2(12, 10, 128, 54), weapon, Hud.ACCENT)
		Hud.txt(self, Tuning.GUN_NAMES[weapon], Vector2(w - 12, 20), 16, Hud.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
		var col := Hud.RED if mag == 0 else Hud.TEXT
		var rs := "/ %d" % reserve
		var rw := Hud.text_w(self, rs, 30)
		Hud.txt(self, rs, Vector2(w - 12, 66), 30, Hud.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
		Hud.txt(self, str(mag), Vector2(w - 18 - rw, 68), 58, col, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
		if reloading:
			Hud.txt(self, "RELOADING", Vector2(150, 62), 18, Hud.ACCENT)
		if show_grenades:
			GunIcon.draw_grenade(self, Vector2(w - 150, 100), 26, false, Hud.TEXT)
			Hud.txt(self, "×%d" % frag, Vector2(w - 134, 108), 24, Hud.TEXT)
			GunIcon.draw_grenade(self, Vector2(w - 70, 100), 26, true, Hud.DIM)
			Hud.txt(self, "×%d" % smoke, Vector2(w - 54, 108), 24, Hud.DIM)


class SlotList extends Control:
	var guns: Array = []          # {key, id, selected}

	func _draw() -> void:
		var y := 0.0
		for g in guns:
			var r := Rect2(0, y, size.x, 44)
			Hud.panel(self, r, Color(0.06, 0.07, 0.09, 0.6 if not g.selected else 0.85), Color(1, 1, 1, 0.8 if g.selected else 0.1))
			Hud.txt(self, str(g.key), Vector2(10, y + 18), 16, Hud.DIM)
			GunIcon.draw(self, Rect2(30, y + 6, size.x - 40, 32), g.id, Hud.TEXT if g.selected else Hud.ACCENT)
			y += 50.0


class KillFeed extends Control:
	var rows: Array = []          # {k, kt, v, vt, w, head, mine, dead_me, t}

	func _process(delta: float) -> void:
		for r in rows:
			r.t -= delta
		rows = rows.filter(func(r: Dictionary) -> bool: return r.t > 0.0)
		queue_redraw()

	func add(row: Dictionary) -> void:
		row["t"] = Tuning.KILL_FEED.life
		rows.append(row)
		while rows.size() > Tuning.KILL_FEED.lines:
			rows.pop_front()

	func _draw() -> void:
		var y := 0.0
		for r in rows:
			var a := clampf(r.t, 0.0, 1.0)
			var kc: Color = Hud.COL_A if r.kt == "A" else Hud.COL_B
			var vc: Color = Hud.COL_A if r.vt == "A" else Hud.COL_B
			var kw := Hud.text_w(self, r.k, 19)
			var vw := Hud.text_w(self, r.v, 19)
			var iw := 62.0
			var hw := 22.0 if r.head else 0.0
			var total := kw + iw + hw + vw + 26.0
			var x := size.x - total
			Hud.panel(self, Rect2(x, y, total, 30), Color(0.05, 0.05, 0.06, 0.72 * a), Color(1, 0.25, 0.2, a) if r.mine else Color(1, 1, 1, 0.1 * a), 4)
			Hud.txt(self, r.k, Vector2(x + 8, y + 22), 19, Color(kc, a))
			GunIcon.draw(self, Rect2(x + 12 + kw, y + 5, iw - 6, 20), r.w, Color(1, 1, 1, a))
			if r.head:
				var hc := Vector2(x + 12 + kw + iw + 6, y + 15)
				draw_arc(hc, 6.0, 0.0, TAU, 16, Color(1, 0.3, 0.25, a), 1.6)
				draw_circle(hc, 1.8, Color(1, 0.3, 0.25, a))
			Hud.txt(self, r.v, Vector2(x + 14 + kw + iw + hw, y + 22), 19, Color(vc, a))
			y += 34.0


class ArcLayer extends Control:
	var arcs: Array = []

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
	var walls: Array = []
	var blips: Array = []
	var centre := Vector3.ZERO
	var yaw := 0.0
	var range_m := 20.0
	var circle := PackedVector2Array()
	const R := 95.0

	func _ready() -> void:
		for i in 64:
			var a := TAU * i / 64.0
			circle.append(Vector2(R, R) + Vector2(cos(a), sin(a)) * R)

	func _draw() -> void:
		var c := Vector2(R, R)
		draw_circle(c, R + 3.0, Color(0, 0, 0, 0.55))
		draw_circle(c, R, Color(0.1, 0.12, 0.14, 0.78))
		var k := R / range_m
		var fw := Vector2(-sin(yaw), -cos(yaw))
		var rt := Vector2(cos(yaw), -sin(yaw))
		for w in walls:
			if w[2] < centre.x - range_m or w[0] > centre.x + range_m or w[3] < centre.z - range_m or w[1] > centre.z + range_m:
				continue
			var pts := PackedVector2Array()
			for corner in [Vector2(w[0], w[1]), Vector2(w[2], w[1]), Vector2(w[2], w[3]), Vector2(w[0], w[3])]:
				var off: Vector2 = corner - Vector2(centre.x, centre.z)
				pts.append(c + Vector2(off.dot(rt), -off.dot(fw)) * k)
			for poly in Geometry2D.intersect_polygons(pts, circle):
				draw_colored_polygon(poly, Color(0.62, 0.64, 0.66, 0.55))
		for b in blips:
			var off2 := Vector2(b.pos.x - centre.x, b.pos.z - centre.z)
			var p := c + Vector2(off2.dot(rt), -off2.dot(fw)) * k
			if (p - c).length() > R - 4.0:
				p = c + (p - c).normalized() * (R - 4.0)
			draw_circle(p, 4.5, Hud.COL_B if b.team == "B" else Hud.COL_A)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 6), c, c + Vector2(-6, 6)]), Color(1, 1, 1))
		draw_arc(c, R, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 2.0)
		draw_arc(c, R * 0.5, 0.0, TAU, 48, Color(1, 1, 1, 0.1), 1.0)


class MapBox extends Control:
	var walls: Array = []
	var dots: Array = []
	var bounds_min := Vector2.ZERO
	var bounds_size := Vector2(90, 80)

	func _draw() -> void:
		var k := minf(size.x / bounds_size.x, size.y / bounds_size.y)
		var origin := (size - bounds_size * k) * 0.5
		Hud.panel(self, Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.08, 0.7))
		for w in walls:
			var a := origin + (Vector2(w[0], w[1]) - bounds_min) * k
			var b := origin + (Vector2(w[2], w[3]) - bounds_min) * k
			draw_rect(Rect2(a, b - a), Color(0.62, 0.64, 0.66, 0.5))
		for d in dots:
			var p := origin + (Vector2(d.pos.x, d.pos.z) - bounds_min) * k
			if d.me:
				var fw := Vector2(-sin(d.yaw), -cos(d.yaw))
				var rt := Vector2(cos(d.yaw), -sin(d.yaw))
				draw_colored_polygon(PackedVector2Array([p + fw * 7.0, p - fw * 4.0 + rt * 4.5, p - fw * 4.0 - rt * 4.5]), Color(1, 1, 1))
			else:
				draw_circle(p, 3.2, Hud.COL_A if d.team == "A" else Hud.COL_B)


class Banner extends Control:
	var text := ""
	var color := Color.WHITE

	func _draw() -> void:
		if text == "":
			return
		var w := Hud.text_w(self, text, 54) + 80.0
		var x := (size.x - w) * 0.5
		draw_rect(Rect2(x, 0, w, 76), Color(0.03, 0.03, 0.04, 0.7))
		draw_rect(Rect2(x, 0, w, 3), color)
		draw_rect(Rect2(x, 73, w, 3), color)
		Hud.txt(self, text, Vector2(size.x * 0.5, 58), 54, color, HORIZONTAL_ALIGNMENT_CENTER, 0.0)


class Scoreboard extends Control:
	var sim: Sim

	func _draw() -> void:
		if sim == null:
			return
		var w := 780.0
		var x0 := (size.x - w) * 0.5
		var y0 := 60.0
		var h := 590.0
		Hud.panel(self, Rect2(x0, y0, w, h), Color(0.04, 0.05, 0.07, 0.88))
		Hud.txt(self, "SANDGATE", Vector2(x0 + 22, y0 + 40), 36, Hud.TEXT)
		Hud.txt(self, "First to %d rounds   ·   Round %d" % [Tuning.ROUNDS.wins, sim.rnd.n], Vector2(x0 + 24, y0 + 64), 18, Hud.DIM)
		var secs := int(ceil(float(sim.time_left) / Tuning.TICK_RATE))
		Hud.txt(self, "%d:%02d" % [secs / 60, secs % 60], Vector2(x0 + w - 22, y0 + 46), 40, Hud.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 0.0)
		var y := y0 + 90.0
		var me := sim.player.team
		for team in [me, "B" if me == "A" else "A"]:
			var col: Color = Hud.COL_A if team == "A" else Hud.COL_B
			var cc := Vector2(x0 + 50, y + 62)
			draw_circle(cc, 34, Color(col, 0.25))
			draw_arc(cc, 34, 0.0, TAU, 40, col, 2.5)
			Hud.txt(self, str(sim.rnd.wins[team]), cc + Vector2(0, 16), 44, col, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
			var alive := 0
			for a in sim.all_actors():
				if a.team == team and a.alive:
					alive += 1
			Hud.txt(self, "Alive %d/5" % alive, Vector2(x0 + 50, y + 118), 15, Hud.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
			var cols := [x0 + w - 250, x0 + w - 190, x0 + w - 130, x0 + w - 60]
			for i in 4:
				Hud.txt(self, ["KILLS", "ASSISTS", "DEATHS", "MONEY"][i] if team == me and i == 3 else ["KILLS", "ASSISTS", "DEATHS", ""][i], Vector2(cols[i], y + 18), 14, Hud.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
			var ry := y + 26.0
			for a in sim.all_actors():
				if a.team != team:
					continue
				var mine: bool = a.id == sim.player.id
				var r := Rect2(x0 + 100, ry, w - 120, 32)
				Hud.panel(self, r, Color(0.95, 0.82, 0.4, 0.22) if mine else Color(1, 1, 1, 0.06), Color(0.95, 0.82, 0.4, 0.5) if mine else Color(1, 1, 1, 0.05), 3)
				var a_col := Hud.TEXT if a.alive else Color(Hud.TEXT, 0.4)
				Hud.txt(self, a.name + ("" if a.alive else "   ✝"), Vector2(r.position.x + 12, ry + 23), 21, a_col)
				Hud.txt(self, str(a.kills), Vector2(cols[0], ry + 23), 21, a_col, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
				Hud.txt(self, str(a.assists), Vector2(cols[1], ry + 23), 21, a_col, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
				Hud.txt(self, str(a.deaths), Vector2(cols[2], ry + 23), 21, a_col, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
				if mine:
					Hud.txt(self, "$%d" % sim.rnd.money, Vector2(cols[3], ry + 23), 21, Hud.GREEN, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
				ry += 36.0
			y += 256.0


class BuyCell extends Control:
	signal picked(id: String)
	var gun_id := ""
	var key := 1
	var hot := false
	var state := "ok"             # ok, owned, poor, closed
	var selected := false

	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			hot = false
			queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and state == "ok":
			picked.emit(gun_id)

	func _draw() -> void:
		var enabled := state == "ok" or state == "owned"
		var bg := Color(0.17, 0.19, 0.23, 0.92) if not hot else Color(0.24, 0.3, 0.4, 0.95)
		Hud.panel(self, Rect2(Vector2.ZERO, size), bg, Color(1, 1, 1, 0.9) if (selected or hot) else Color(1, 1, 1, 0.12), 3)
		Hud.txt(self, str(key), Vector2(10, 22), 17, Hud.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
		Hud.txt(self, Tuning.GUN_NAMES[gun_id], Vector2(size.x - 10, 22), 16, Hud.ACCENT if enabled else Color(Hud.ACCENT, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 0.0, false)
		GunIcon.draw(self, Rect2(16, 28, size.x - 32, 36), gun_id, Hud.ACCENT if state == "ok" else (Color(1, 0.9, 0.5) if state == "owned" else Color(Hud.ACCENT, 0.28)))
		var pcol := Hud.TEXT if state == "ok" else (Hud.RED if state == "poor" else Color(Hud.TEXT, 0.4))
		Hud.txt(self, "$%d" % Tuning.PRICES[gun_id], Vector2(size.x - 10, size.y - 8), 17, pcol, HORIZONTAL_ALIGNMENT_RIGHT, 0.0, false)
		if state == "owned":
			Hud.txt(self, "OWNED", Vector2(10, size.y - 8), 14, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)


class BuyMenu extends Control:
	signal picked(id: String)
	const COLUMNS := [
		["Pistols", ["glock18", "deagle"]],
		["Mid-tier", ["breaker12", "xm1014", "p90", "hornet", "wren"]],
		["Rifles", ["aug", "kestrel", "ak47"]],
		["Snipers", ["awp", "longwatch", "harrier"]],
		["Heavy", ["gannet", "m249", "hailstone", "petrel"]],
	]
	var cells: Dictionary = {}
	var header := ""
	var money := 0
	var column := 0                # 0 = none chosen; 1..5 after pressing a column key
	var x0 := 0.0
	var y0 := 0.0

	func build() -> void:
		for i in COLUMNS.size():
			var items: Array = COLUMNS[i][1]
			for j in items.size():
				var c := BuyCell.new()
				c.gun_id = items[j]
				c.key = j + 1
				c.size = Vector2(164, 78)
				c.picked.connect(func(id: String) -> void: picked.emit(id))
				add_child(c)
				cells[items[j]] = c

	func layout() -> void:
		x0 = (size.x - (5 * 170.0)) * 0.5
		y0 = (size.y - 520.0) * 0.5 + 56.0
		for i in COLUMNS.size():
			var items: Array = COLUMNS[i][1]
			for j in items.size():
				cells[items[j]].position = Vector2(x0 + i * 170.0, y0 + 56.0 + j * 84.0)

	func _draw() -> void:
		layout()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		Hud.panel(self, Rect2(x0 - 8, y0 - 56, 5 * 170.0 + 6, 540), Color(0.05, 0.06, 0.08, 0.7))
		Hud.txt(self, header, Vector2(size.x * 0.5, y0 - 26), 24, Hud.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.0)
		for i in COLUMNS.size():
			var chosen := column == i + 1
			Hud.txt(self, "%d" % (i + 1), Vector2(x0 + i * 170.0 + 4, y0 + 32), 18, Hud.DIM, HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)
			Hud.txt(self, COLUMNS[i][0], Vector2(x0 + i * 170.0 + 82, y0 + 34), 26, Hud.TEXT if chosen else Hud.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 0.0, false)
		Hud.txt(self, "$%d" % money, Vector2(x0 + 5 * 170.0 - 12, y0 - 22), 36, Hud.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
		Hud.txt(self, "[1-5] COLUMN, THEN [1-5] ITEM      [CLICK] BUY      [B] / [ESC] CLOSE", Vector2(size.x * 0.5, size.y - 30), 18, Hud.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.0)


# ---------- set-up ----------

func _make_theme() -> Theme:
	var th := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DIN Condensed", "Avenir Next Condensed", "Arial Narrow", "Helvetica Neue", "Arial"])
	f.font_weight = 700
	th.default_font = f
	th.default_font_size = 20
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.13, 0.15, 0.19, 0.95), "hover": Color(0.22, 0.3, 0.42, 1.0), "pressed": Color(0.3, 0.4, 0.55, 1.0), "disabled": Color(0.1, 0.1, 0.12, 0.6)}[state]
		sb.border_color = Color(1, 1, 1, 0.18)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(10)
		th.set_stylebox(state, "Button", sb)
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_font_size("font_size", "Button", 24)
	return th


func _ready() -> void:
	layer = 10
	_theme = _make_theme()
	_root = Control.new()
	_root.theme = _theme
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_vignette = ColorRect.new()
	_vignette.color = Color(0.8, 0.05, 0.02, 0.0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)
	_build_scope()
	_arcs = ArcLayer.new()
	_arcs.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_arcs)
	_build_crosshair()
	_build_corners()
	_build_overlays()
	_build_menus()


func _anchor(preset: int, pos: Vector2, sz: Vector2, node: Control) -> void:
	node.set_anchors_preset(preset)
	node.offset_left = pos.x
	node.offset_top = pos.y
	node.offset_right = pos.x + sz.x
	node.offset_bottom = pos.y + sz.y
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(node)


func _label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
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
		r.color = Color(0.0, 0.4, 0.08, 1.0)   # deep green core, light outline: visible on bright sand and in shadow
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var edge := ColorRect.new()
		edge.color = Color(1, 1, 1, 0.85)
		edge.show_behind_parent = true
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(edge)
		center.add_child(r)
		_cross.append(r)
	_hitmark = _label("╳", 40)
	_hitmark.position = Vector2(-22, -30)
	_hitmark.visible = false
	center.add_child(_hitmark)
	_killmark = _label("╳", 64, Color(1, 0.2, 0.15))
	_killmark.position = Vector2(-34, -46)
	_killmark.visible = false
	center.add_child(_killmark)
	_fuse = _label("", 26)
	_fuse.position = Vector2(-30, 42)
	_fuse.size = Vector2(60, 30)
	_fuse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_fuse)
	_prompt = _label("", 24)
	_prompt.position = Vector2(-200, 100)
	_prompt.size = Vector2(400, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_prompt)


func _build_corners() -> void:
	_topbar = TopBar.new()
	_anchor(Control.PRESET_CENTER_TOP, Vector2(-300, 10), Vector2(600, 100), _topbar)
	_radar = Radar.new()
	_anchor(Control.PRESET_TOP_LEFT, Vector2(18, 14), Vector2(196, 196), _radar)
	_health = HealthBlock.new()
	_anchor(Control.PRESET_BOTTOM_LEFT, Vector2(24, -140), Vector2(340, 130), _health)
	_ammo = AmmoBlock.new()
	_anchor(Control.PRESET_BOTTOM_RIGHT, Vector2(-380, -150), Vector2(356, 130), _ammo)
	_slots = SlotList.new()
	_anchor(Control.PRESET_CENTER_RIGHT, Vector2(-200, -80), Vector2(176, 150), _slots)
	_feed = KillFeed.new()
	_anchor(Control.PRESET_TOP_RIGHT, Vector2(-440, 14), Vector2(420, 190), _feed)
	_mapbox = MapBox.new()
	_anchor(Control.PRESET_TOP_RIGHT, Vector2(-210, 216), Vector2(190, 170), _mapbox)
	_banner = Banner.new()
	_anchor(Control.PRESET_CENTER_TOP, Vector2(-500, 170), Vector2(1000, 80), _banner)
	_spectate = _label("", 28)
	_spectate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate.offset_left = -400
	_spectate.offset_right = 400
	_spectate.offset_top = -190
	_spectate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_spectate)


func _build_overlays() -> void:
	_scoreboard = Scoreboard.new()
	_scoreboard.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scoreboard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard.visible = false
	_root.add_child(_scoreboard)
	_buy = BuyMenu.new()
	_buy.set_anchors_preset(Control.PRESET_FULL_RECT)
	_buy.build()
	_buy.picked.connect(func(id: String) -> void: buy_requested.emit(id))
	_buy.visible = false
	_root.add_child(_buy)


func _panel(w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(w, h)
	p.position = Vector2(-w * 0.5, -h * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.9)
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	_root.add_child(p)
	return p


func _build_menus() -> void:
	_menu = _panel(600, 420)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	_menu.add_child(mv)
	var t := _label("BREACHLINE", 76, TEXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(t)
	var sub := _label("5 v 5   ·   first to 8 rounds   ·   SANDGATE", 22, ACCENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(sub)
	var pick := _label("CHOOSE THE ENEMY'S SKILL", 20, DIM)
	pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(pick)
	for d in ["recruit", "regular", "veteran"]:
		var b := Button.new()
		b.text = d.to_upper()
		b.custom_minimum_size = Vector2(0, 54)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: start_requested.emit(d))
		mv.add_child(b)
	_menu.visible = true

	_pause = _panel(520, 380)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_pause.add_child(pv)
	var pt := _label("PAUSED", 52, TEXT)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	var rb := Button.new()
	rb.text = "RESUME"
	rb.custom_minimum_size = Vector2(0, 50)
	rb.focus_mode = Control.FOCUS_NONE
	rb.pressed.connect(func() -> void: resume_requested.emit())
	pv.add_child(rb)
	pv.add_child(_label("MOUSE SENSITIVITY", 18, DIM))
	var sens := HSlider.new()
	sens.min_value = 0.0005
	sens.max_value = 0.006
	sens.step = 0.0001
	sens.value = 0.0022
	sens.custom_minimum_size = Vector2(0, 24)
	sens.value_changed.connect(func(v: float) -> void: sensitivity_changed.emit(v))
	pv.add_child(sens)
	pv.add_child(_label("VOLUME", 18, DIM))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = 0.8
	vol.custom_minimum_size = Vector2(0, 24)
	vol.value_changed.connect(func(v: float) -> void: volume_changed.emit(v))
	pv.add_child(vol)
	var qb := Button.new()
	qb.text = "QUIT"
	qb.custom_minimum_size = Vector2(0, 46)
	qb.focus_mode = Control.FOCUS_NONE
	qb.pressed.connect(func() -> void: get_tree().quit())
	pv.add_child(qb)

	_end_panel = _panel(560, 260)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 14)
	_end_panel.add_child(ev)
	_end_text = _label("", 60, TEXT)
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_text)
	var eb := Button.new()
	eb.text = "NEW MATCH  (R)"
	eb.custom_minimum_size = Vector2(0, 54)
	eb.focus_mode = Control.FOCUS_NONE
	eb.pressed.connect(func() -> void: restart_requested.emit())
	ev.add_child(eb)


# ---------- called by Game ----------

func set_walls(map: GameMap) -> void:
	_mapbox.bounds_min = Vector2(map.bounds_min.x, map.bounds_min.z)
	_mapbox.bounds_size = Vector2(map.bounds_max.x - map.bounds_min.x, map.bounds_max.z - map.bounds_min.z)
	var floor_top := 2.4
	for b in map.boxes:
		if b[4] >= floor_top + 1.5 - 0.001 and (b[4] - b[1]) >= 0.5 and b[1] <= floor_top + 0.001:
			_radar.walls.append([b[0], b[2], b[3], b[5]])


func show_menu(on: bool) -> void:
	_menu.visible = on
	for n in [_topbar, _radar, _health, _ammo, _slots, _feed, _mapbox, _banner, _spectate]:
		n.visible = not on


func show_pause(on: bool) -> void:
	_pause.visible = on


func buy_visible() -> bool:
	return _buy.visible


func set_buy_visible(on: bool) -> void:
	_buy.visible = on
	_buy.column = 0


## A kill line: killer, victim, gun, headshot, and whether the player is the killer.
func feed_kill(killer_name: String, killer_team: String, victim_name: String, victim_team: String, weapon: String, head: bool, mine: bool) -> void:
	var w := weapon if Tuning.GUNS.has(weapon) else "kestrel"
	if weapon == "frag" or weapon == "petrel":
		w = "petrel"
	_feed.add({"k": killer_name, "kt": killer_team, "v": victim_name, "vt": victim_team, "w": w, "head": head, "mine": mine})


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


func banner(text: String, color: Color = TEXT) -> void:
	_banner.text = text
	_banner.color = color
	_banner.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not _buy.visible or not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo:
		return
	var k := (e as InputEventKey).physical_keycode
	if k >= KEY_1 and k <= KEY_5:
		var n: int = k - KEY_0
		if _buy.column == 0:
			_buy.column = n
		else:
			var items: Array = BuyMenu.COLUMNS[_buy.column - 1][1]
			if n <= items.size():
				buy_requested.emit(items[n - 1])
			_buy.column = 0
		get_viewport().set_input_as_handled()


func update(sim: Sim, viewed: Actor, view_yaw: float, delta: float) -> void:
	var p := sim.player
	var rnd: Dictionary = sim.rnd
	var mine := p.team
	var theirs := "B" if mine == "A" else "A"
	var secs := int(ceil(float(sim.time_left) / Tuning.TICK_RATE))
	_topbar.timer = "%d:%02d" % [secs / 60, secs % 60]
	_topbar.round_n = rnd.n
	_topbar.me_score = rnd.wins[mine]
	_topbar.them_score = rnd.wins[theirs]
	var me_alive := 0
	var them_alive := 0
	for o in sim.all_actors():
		if o.alive:
			if o.team == mine:
				me_alive += 1
			else:
				them_alive += 1
	_topbar.me_alive = me_alive
	_topbar.them_alive = them_alive
	if rnd.freeze > 0:
		_topbar.sub = "FREEZE  %d   ·   B  BUY" % int(ceil(float(rnd.freeze) / Tuning.TICK_RATE))
	elif sim.buy_open():
		var left := Tuning.ticks(Tuning.ROUNDS.buy) - (Tuning.ticks(Tuning.ROUNDS.time) - sim.time_left)
		_topbar.sub = "BUY TIME  %d" % int(ceil(float(left) / Tuning.TICK_RATE))
	else:
		_topbar.sub = ""
	_topbar.queue_redraw()
	# health, armour, money
	var hp := viewed.hp
	if hp < _prev_hp - 0.01:
		_health.cue = "damage"
		_health.cue_t = 0.3
	elif hp > _prev_hp + 0.01:
		_health.cue = "regen"
		_health.cue_t = 0.3
	_prev_hp = hp
	_health.cue_t -= delta
	_health.hp = hp
	_health.armour = viewed.armour
	_health.alive = viewed.alive
	if _prev_money >= 0 and rnd.money != _prev_money:
		var d: int = rnd.money - _prev_money
		_health.pops.append({"text": ("+$%d" if d > 0 else "-$%d") % absi(d), "t": 1.6, "color": GREEN if d > 0 else RED})
	_prev_money = rnd.money
	_health.money = rnd.money
	# weapon blocks
	_ammo.weapon = viewed.weapon
	_ammo.mag = viewed.mag
	_ammo.reserve = viewed.reserve[viewed.slot]
	_ammo.reloading = viewed.reloading
	_ammo.frag = viewed.grenades
	_ammo.smoke = viewed.smokes
	_ammo.show_grenades = viewed.id == Actor.PLAYER_ID
	_ammo.queue_redraw()
	var slots: Array = []
	for s in 3:
		var sg := viewed.slot_gun(s)
		if sg != "":
			slots.append({"key": s + 1, "id": sg, "selected": s == viewed.slot})
	_slots.guns = slots
	_slots.queue_redraw()
	# crosshair
	var spread := Weapons.spread_rad(viewed)
	var gap := 4.0 + spread * 400.0
	_cross[0].position = Vector2(-gap - 16, -2)
	_cross[0].size = Vector2(16, 4)
	_cross[1].position = Vector2(gap, -2)
	_cross[1].size = Vector2(16, 4)
	_cross[2].position = Vector2(-2, -gap - 16)
	_cross[2].size = Vector2(4, 16)
	_cross[3].position = Vector2(-2, gap)
	_cross[3].size = Vector2(4, 16)
	for c in _cross:
		var edge: ColorRect = c.get_child(0)
		edge.position = Vector2(-1.5, -1.5)
		edge.size = c.size + Vector2(3, 3)
	var scoped := Weapons.scope_shown(viewed)
	_scope.visible = scoped
	for c in _cross:
		c.visible = viewed.alive and not scoped and viewed.id == Actor.PLAYER_ID
	_hit_t -= delta
	_kill_t -= delta
	_hitmark.visible = _hit_t > 0.0
	_killmark.visible = _kill_t > 0.0
	_vignette.color.a = maxf(0.0, _vignette.color.a - delta * 0.6)
	# grenade countdown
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
	var reach: Variant = Weapons.gun_in_reach(sim, p) if p.alive else null
	_prompt.text = "[E]  TAKE %s" % Tuning.GUN_NAMES[reach.weapon].to_upper() if reach != null else ""
	if not p.alive and viewed != p:
		_spectate.text = "SPECTATING   %s      ·      CLICK FOR NEXT" % viewed.name.to_upper()
	elif not p.alive:
		_spectate.text = "YOU DIED"
	else:
		_spectate.text = ""
	# radar and map box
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
	_mapbox.walls = _radar.walls
	_mapbox.dots = []
	for o in sim.all_actors():
		if o.alive:
			_mapbox.dots.append({"pos": o.pos, "team": o.team, "me": o.id == viewed.id, "yaw": view_yaw if o.id == viewed.id else o.yaw})
	_mapbox.queue_redraw()
	# panels
	_scoreboard.visible = Input.is_action_pressed("scoreboard") and not _menu.visible and not _buy.visible
	if _scoreboard.visible:
		_scoreboard.sim = sim
		_scoreboard.queue_redraw()
	if _buy.visible:
		_buy.money = rnd.money
		var open := sim.buy_open()
		var left2: int = rnd.freeze if rnd.freeze > 0 else Tuning.ticks(Tuning.ROUNDS.buy) - (Tuning.ticks(Tuning.ROUNDS.time) - sim.time_left)
		var s2 := maxi(0, int(ceil(float(left2) / Tuning.TICK_RATE)))
		_buy.header = ("BUY TIME REMAINING   00:%02d" % s2) if open else "BUYING IS CLOSED  (stand at your start pad during the freeze or the first 15 s)"
		for id in _buy.cells:
			var cell: BuyCell = _buy.cells[id]
			var reason := sim.buy_check(id)
			cell.state = "ok" if reason == "" else ("owned" if reason == "owned" else ("poor" if reason == "not_enough_money" else "closed"))
			cell.selected = _buy.column > 0 and BuyMenu.COLUMNS[_buy.column - 1][1].has(id)
			cell.queue_redraw()
		_buy.queue_redraw()

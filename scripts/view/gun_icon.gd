class_name GunIcon
extends RefCounted
## Side-view gun silhouettes drawn in code (own shapes, one per gun class, small tweaks per gun). Unit box 100 x 40, muzzle to the right.

# Each part: [kind, ...numbers]; "r" = rect x y w h, "p" = polygon x1 y1 x2 y2 ...
const SHAPES := {
	"pistol": [["r", 14, 8, 56, 10], ["r", 70, 10, 8, 6], ["p", 14, 18, 36, 18, 32, 38, 14, 38], ["r", 36, 18, 14, 3]],
	"smg": [["r", 14, 8, 56, 10], ["r", 70, 10, 24, 5], ["r", 36, 18, 7, 20], ["p", 52, 18, 62, 18, 58, 34, 50, 34], ["r", 2, 9, 14, 7], ["r", 28, 5, 22, 3]],
	"rifle": [["r", 22, 10, 50, 9], ["r", 72, 12, 26, 4], ["r", 58, 8, 20, 4], ["p", 46, 19, 54, 19, 52, 36, 42, 36], ["p", 30, 19, 38, 19, 36, 34, 28, 34], ["p", 0, 10, 22, 9, 22, 21, 4, 22], ["r", 90, 8, 4, 4]],
	"marksman": [["r", 22, 10, 48, 9], ["r", 70, 12, 28, 4], ["r", 34, 4, 24, 5], ["p", 46, 19, 54, 19, 52, 34, 42, 34], ["p", 30, 19, 38, 19, 36, 34, 28, 34], ["p", 0, 10, 22, 9, 22, 22, 4, 22]],
	"sniper": [["r", 20, 12, 60, 5], ["r", 80, 13, 20, 3], ["r", 32, 3, 30, 6], ["r", 38, 9, 3, 3], ["r", 54, 9, 3, 3], ["p", 44, 17, 52, 17, 50, 28, 42, 28], ["p", 26, 17, 34, 17, 32, 30, 24, 30], ["p", 0, 11, 20, 12, 20, 22, 4, 22], ["r", 76, 17, 2, 10]],
	"shotgun": [["r", 28, 10, 22, 9], ["r", 50, 11, 48, 4], ["r", 54, 16, 24, 5], ["p", 0, 10, 28, 10, 28, 20, 4, 24], ["p", 34, 19, 42, 19, 40, 33, 32, 33]],
	"lmg": [["r", 14, 9, 52, 10], ["r", 66, 11, 32, 4], ["r", 34, 19, 22, 15], ["p", 0, 10, 14, 9, 14, 22, 4, 22], ["p", 22, 19, 30, 19, 28, 33, 20, 33], ["r", 82, 15, 2, 10], ["r", 88, 15, 2, 10]],
	"launcher": [["r", 6, 8, 88, 13], ["r", 0, 9, 8, 11], ["r", 90, 6, 8, 17], ["r", 30, 2, 14, 6], ["p", 42, 21, 50, 21, 48, 36, 40, 36]],
}


static func shape_for(gun_id: String) -> Array:
	var cls: String = Tuning.GUN_CLASS.get(gun_id, "rifle")
	return SHAPES[cls]


## Draws the silhouette of a gun scaled into `rect` (keeps the 100 : 40 proportion, centred).
static func draw(ci: CanvasItem, rect: Rect2, gun_id: String, color: Color) -> void:
	if GunIcons.tex.has(gun_id):
		var t: Texture2D = GunIcons.tex[gun_id]
		var ts := t.get_size()
		var f := minf(rect.size.x / ts.x, rect.size.y / ts.y)
		var sz := ts * f
		ci.draw_texture_rect(t, Rect2(rect.position + (rect.size - sz) * 0.5, sz), false, color)
		return
	var k := minf(rect.size.x / 100.0, rect.size.y / 40.0)
	var origin := rect.position + (rect.size - Vector2(100, 40) * k) * 0.5
	var shape := shape_for(gun_id)
	var big := gun_id == "deagle" or gun_id == "awp" or gun_id == "m249" or gun_id == "hailstone"
	for part in shape:
		if part[0] == "r":
			var r := Rect2(origin + Vector2(part[1], part[2]) * k, Vector2(part[3], part[4]) * k)
			if big:
				r = r.grow(0.6 * k)
			ci.draw_rect(r, color)
		else:
			var pts := PackedVector2Array()
			for i in range(1, part.size(), 2):
				pts.append(origin + Vector2(part[i], part[i + 1]) * k)
			ci.draw_colored_polygon(pts, color)


## A round grenade icon: frag (with a lever) or smoke (a can).
static func draw_grenade(ci: CanvasItem, centre: Vector2, size: float, smoke: bool, color: Color) -> void:
	var key := "smoke" if smoke else "frag"
	if GunIcons.tex.has(key):
		var t: Texture2D = GunIcons.tex[key]
		var f := size * 1.3 / maxf(t.get_size().x, t.get_size().y)
		var sz := t.get_size() * f
		ci.draw_texture_rect(t, Rect2(centre - sz * 0.5, sz), false, color)
		return
	if smoke:
		ci.draw_rect(Rect2(centre - Vector2(size * 0.28, size * 0.42), Vector2(size * 0.56, size * 0.84)), color)
		ci.draw_rect(Rect2(centre - Vector2(size * 0.18, size * 0.56), Vector2(size * 0.36, size * 0.14)), color)
	else:
		ci.draw_circle(centre + Vector2(0, size * 0.08), size * 0.4, color)
		ci.draw_rect(Rect2(centre - Vector2(size * 0.1, size * 0.52), Vector2(size * 0.2, size * 0.16)), color)
		ci.draw_rect(Rect2(centre + Vector2(size * 0.1, -size * 0.52), Vector2(size * 0.26, size * 0.07)), color)

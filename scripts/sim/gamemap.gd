class_name GameMap
extends RefCounted
## Map data (the web game's Sandgate JSON): solid boxes, spawn pads, waypoint graph, cover points.
## Boxes are PackedFloat64Array [minx, miny, minz, maxx, maxy, maxz]. Rays go through Godot's physics world.

const CELL := 10.0

var id := ""
var bounds_min := Vector3.ZERO
var bounds_max := Vector3.ZERO
var boxes: Array = []
var materials: Array = []
var spawns: Array = []            # {team, pos, yaw}
var wp_pos: Array = []            # Vector3
var adj: Array = []               # PackedInt32Array per waypoint
var cover: Array = []             # Vector3
var capture_points: Array = []
var elimination := true
var rounds := true
var _grid: Dictionary = {}        # Vector2i -> PackedInt32Array of box indices
var _stamp: PackedInt32Array
var _stamp_n := 0
var _cover_snaps: PackedInt32Array
var holder: Node3D                # physics world owner, set by build_physics()


static func load_file(path: String) -> GameMap:
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var m := GameMap.new()
	m.id = d["id"]
	m.bounds_min = _v(d["bounds"]["min"])
	m.bounds_max = _v(d["bounds"]["max"])
	m.elimination = d.get("elimination", false)
	m.rounds = d.get("rounds", false)
	for b in d["boxes"]:
		var pb := PackedFloat64Array([b["min"][0], b["min"][1], b["min"][2], b["max"][0], b["max"][1], b["max"][2]])
		m.boxes.append(pb)
		m.materials.append(b.get("material", "concrete"))
	for s in d["spawns"]:
		m.spawns.append({"team": s["team"], "pos": _v(s["pos"]), "yaw": s["yaw"]})
	var index := {}
	for i in d["waypoints"].size():
		var w: Dictionary = d["waypoints"][i]
		index[int(w["id"])] = i
		m.wp_pos.append(_v(w["pos"]))
		m.adj.append(PackedInt32Array())
	for e in d["edges"]:
		var a: int = index[int(e[0])]
		var b: int = index[int(e[1])]
		m.adj[a].append(b)
		m.adj[b].append(a)
	for c in d["coverPoints"]:
		m.cover.append(_v(c["pos"]))
	m.capture_points = d["capturePoints"]
	m._build_grid()
	return m


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _build_grid() -> void:
	for i in boxes.size():
		var b: PackedFloat64Array = boxes[i]
		for cx in range(int(floor(b[0] / CELL)), int(floor(b[3] / CELL)) + 1):
			for cz in range(int(floor(b[2] / CELL)), int(floor(b[5] / CELL)) + 1):
				var key := Vector2i(cx, cz)
				if not _grid.has(key):
					_grid[key] = PackedInt32Array()
				_grid[key].append(i)
	_stamp = PackedInt32Array()
	_stamp.resize(boxes.size())


## Boxes whose cells touch the rectangle (each once).
func boxes_near(x0: float, z0: float, x1: float, z1: float) -> Array:
	_stamp_n += 1
	var out: Array = []
	for cx in range(int(floor(x0 / CELL)), int(floor(x1 / CELL)) + 1):
		for cz in range(int(floor(z0 / CELL)), int(floor(z1 / CELL)) + 1):
			var list: Variant = _grid.get(Vector2i(cx, cz))
			if list == null:
				continue
			for i in list:
				if _stamp[i] != _stamp_n:
					_stamp[i] = _stamp_n
					out.append(boxes[i])
	return out


# ---------- physics world (rays) ----------

## Solid copies of every box (and the ground) in the physics world so rays can hit them.
func build_physics(parent: Node3D) -> void:
	holder = Node3D.new()
	holder.name = "WorldColliders"
	parent.add_child(holder)
	for i in boxes.size():
		var b: PackedFloat64Array = boxes[i]
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.position = Vector3((b[0] + b[3]) * 0.5, (b[1] + b[4]) * 0.5, (b[2] + b[5]) * 0.5)
		body.set_meta("material", materials[i])
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])
		cs.shape = bs
		body.add_child(cs)
		holder.add_child(body)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.position = Vector3((bounds_min.x + bounds_max.x) * 0.5, bounds_min.y - 0.5, (bounds_min.z + bounds_max.z) * 0.5)
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(bounds_max.x - bounds_min.x + 20.0, 1.0, bounds_max.z - bounds_min.z + 20.0)
	gs.shape = gb
	ground.add_child(gs)
	holder.add_child(ground)


## First world hit along from -> to: {t (0..1 of the segment), position, normal}, or {}.
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.hit_from_inside = true
	var hit := holder.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var len := from.distance_to(to)
	return {"t": from.distance_to(hit["position"]) / maxf(len, 1e-9), "position": hit["position"], "normal": hit["normal"]}


func segment_clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.hit_from_inside = true
	return holder.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------- navigation ----------

static func lift(p: Vector3) -> Vector3:
	return p + Vector3(0, Tuning.BOT.snapHeight, 0)


## Nearest waypoint with a clear line to the point; the nearest overall if none sees it.
func snap(p: Vector3) -> int:
	var from := lift(p)
	var tried := {}
	var first := -1
	for attempt in 12:
		var best := -1
		var best_d := INF
		for i in wp_pos.size():
			if tried.has(i):
				continue
			var d := p.distance_squared_to(wp_pos[i])
			if d < best_d:
				best_d = d
				best = i
		if best < 0:
			break
		if first < 0:
			first = best
		if segment_clear(from, lift(wp_pos[best])):
			return best
		tried[best] = true
	return first


## Shortest path of waypoint indexes (both ends included), or [] when unreachable.
func astar(from: int, to: int) -> Array:
	if from == to:
		return [from]
	var n := wp_pos.size()
	var g := PackedFloat64Array()
	g.resize(n)
	g.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var goal: Vector3 = wp_pos[to]
	var open: Array = [from]
	var f := {from: wp_pos[from].distance_to(goal)}
	g[from] = 0.0
	while not open.is_empty():
		var bi := 0
		var bf: float = f[open[0]]
		for k in range(1, open.size()):
			var fv: float = f[open[k]]
			if fv < bf:
				bf = fv
				bi = k
		var cur: int = open[bi]
		open.remove_at(bi)
		if cur == to:
			var path := [to]
			while path[path.size() - 1] != from:
				path.append(parent[path[path.size() - 1]])
			path.reverse()
			return path
		closed[cur] = 1
		for nb in adj[cur]:
			if closed[nb] == 1:
				continue
			var ng: float = g[cur] + wp_pos[cur].distance_to(wp_pos[nb])
			if ng < g[nb]:
				g[nb] = ng
				parent[nb] = cur
				f[nb] = ng + wp_pos[nb].distance_to(goal)
				if not open.has(nb):
					open.append(nb)
	return []


func path_length(path: Array) -> float:
	var s := 0.0
	for i in range(1, path.size()):
		s += wp_pos[path[i - 1]].distance_to(wp_pos[path[i]])
	return s


## Shortest path length from a waypoint to every waypoint (INF when unreachable).
func distances_from(from: int) -> PackedFloat64Array:
	var d := PackedFloat64Array()
	d.resize(wp_pos.size())
	d.fill(INF)
	var done := PackedByteArray()
	done.resize(wp_pos.size())
	d[from] = 0.0
	var open: Array = [from]
	while not open.is_empty():
		var bi := 0
		for k in range(1, open.size()):
			if d[open[k]] < d[open[bi]]:
				bi = k
		var cur: int = open[bi]
		open.remove_at(bi)
		if done[cur] == 1:
			continue
		done[cur] = 1
		for nb in adj[cur]:
			var nd: float = d[cur] + wp_pos[cur].distance_to(wp_pos[nb])
			if nd < d[nb]:
				d[nb] = nd
				open.append(nb)
	return d


func cover_snaps() -> PackedInt32Array:
	if _cover_snaps.is_empty():
		_cover_snaps.resize(cover.size())
		for i in cover.size():
			_cover_snaps[i] = snap(cover[i])
	return _cover_snaps


## The cover point with the shortest path from `from`, skipping points `skip` (a Callable) refuses; null if none.
func nearest_cover(from: Vector3, skip: Callable) -> Variant:
	var snaps := cover_snaps()
	var d := distances_from(snap(from))
	var best: Variant = null
	var best_len := INF
	for i in cover.size():
		if skip.is_valid() and skip.call(cover[i]):
			continue
		if d[snaps[i]] < best_len:
			best_len = d[snaps[i]]
			best = cover[i]
	return best

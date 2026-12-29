class_name SmokeCloud
extends Node3D
## A smoke grenade cloud: many soft billboard puffs that burst out of the canister, roll slowly, then fade.
## The sim decides where sight is blocked (a sphere); this only draws it, filling the same radius.

const PUFFS := 48
static var _tex: ImageTexture

var _puffs: Array = []   # {node, dir, size, spin, phase, mat}
var _radius: float = 4.0


static func _texture() -> ImageTexture:
	if _tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.035
		n.fractal_octaves = 4
		var size := 128
		var img := Image.create(size, size, false, Image.FORMAT_LA8)
		var c := (size - 1) / 2.0
		for y in size:
			for x in size:
				var d := Vector2(x - c, y - c).length() / c
				var edge := 1.0 - smoothstep(0.35, 1.0, d)
				var nv := 0.55 + 0.45 * n.get_noise_2d(x, y)
				var a := clampf(edge * nv * 1.25, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_tex = ImageTexture.create_from_image(img)
	return _tex


func setup(radius: float) -> void:
	_radius = radius
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in PUFFS:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = _texture()
		var shade := rng.randf_range(0.70, 0.88)
		m.albedo_color = Color(shade, shade, shade + 0.02, 0.85)
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 1.0
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 0.4
		m.distance_fade_max_distance = 1.6
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# Random spot inside a ball, flattened a little, biased to the middle so the core is dense.
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn())
		dir = dir.normalized() * pow(rng.randf(), 0.6)
		_puffs.append({"node": mi, "mat": m, "dir": dir, "size": rng.randf_range(0.85, 1.35) * radius * 0.85,
			"spin": rng.randf_range(-0.25, 0.25), "phase": rng.randf() * TAU})


## age_s: seconds since the canister popped. left_s: seconds until the cloud is gone.
func update_cloud(age_s: float, left_s: float) -> void:
	var burst := 1.0 - pow(1.0 - clampf(age_s / 1.5, 0.0, 1.0), 3.0)   # fast out, then settles
	var fade := clampf(left_s / 4.0, 0.0, 1.0)
	for p in _puffs:
		var node: MeshInstance3D = p.node
		var t: float = age_s * 0.35 + p.phase
		var roll := Vector3(sin(t), cos(t * 0.8) * 0.4, cos(t * 1.1)) * 0.25   # slow boil
		node.position = (p.dir as Vector3) * _radius * 0.75 * burst + roll + Vector3(0, 1.4 * burst, 0)
		node.scale = Vector3.ONE * (p.size as float) * (0.35 + 0.65 * burst)
		var m: StandardMaterial3D = p.mat
		m.albedo_color.a = 0.85 * fade * clampf(age_s / 0.25, 0.0, 1.0)

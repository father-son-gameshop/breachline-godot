class_name MapB
extends Node3D
## Site B slice of our own desert map ("Sandgate"). Yard x -12..12, z -10..10, north is -z.
## South: a tunnel mouth (x -6). East: arched wooden doors and a window onto the mid-side corridor.

const SPAWN := Vector3(-6.0, 0.1, 24.5)          # inside the tunnel, facing north
const PATROL: Array[Vector3] = [Vector3(-8, 0, 5), Vector3(0, 0, -1), Vector3(8, 0, 4), Vector3(0, 0, 7)]
const WALL_H := 5.0

var _stone: Material
var _wood: StandardMaterial3D
var _sand: StandardMaterial3D
var _crate: StandardMaterial3D
var _dark_wood: StandardMaterial3D
var _rust: StandardMaterial3D
var centre := Vector3.ZERO      # where the mountain ring is centred


func build() -> void:
	_make_materials()
	_environment()
	_ground()
	_walls()
	_tunnel()
	_corridor()
	_doors_and_window()
	_beams()
	_crates()
	_props()
	_mountains()


# ---------- textures and materials (made in code, CC0-free of any outside file) ----------

func _make_materials() -> void:
	_stone = _stone_mat()
	_wood = _tri_mat(_wood_tex(), 0.5, 0.85)
	_dark_wood = _tri_mat(_wood_tex(), 0.5, 0.85)
	_dark_wood.albedo_color = Color(0.55, 0.45, 0.38)
	_sand = _sand_mat()
	_crate = StandardMaterial3D.new()
	_crate.albedo_texture = _crate_tex()
	_crate.roughness = 0.85
	_rust = StandardMaterial3D.new()
	_rust.albedo_color = Color(0.42, 0.27, 0.2)
	_rust.metallic = 0.4
	_rust.roughness = 0.6


func _stone_mat() -> Material:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_noise : filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.2;
varying vec3 wpos;
varying vec3 wnormal;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = abs(wnormal);
	n = n / (n.x + n.y + n.z);
	vec3 c = texture(albedo_tex, wpos.zy * tex_scale).rgb * n.x
		+ texture(albedo_tex, wpos.xz * tex_scale).rgb * n.y
		+ texture(albedo_tex, wpos.xy * tex_scale).rgb * n.z;
	float blotch = texture(dirt_noise, wpos.xz * 0.045 + wpos.y * 0.03).r;
	float fine = texture(dirt_noise, wpos.xy * 0.4 + wpos.zy * 0.4).r;
	float low = smoothstep(2.2, 0.0, wpos.y);
	c *= mix(0.72, 1.12, blotch) * mix(0.9, 1.05, fine) * (1.0 - low * 0.35);
	c = mix(c, c * vec3(0.9, 0.82, 0.72), low * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo_tex", _stone_tex())
	var nt := NoiseTexture2D.new()
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	nz.fractal_octaves = 4
	nt.noise = nz
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	m.set_shader_parameter("dirt_noise", nt)
	return m


func _tri_mat(tex: Texture2D, scale: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _stone_tex() -> Texture2D:
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	img.fill(Color(0.40, 0.33, 0.26))                       # mortar
	for row in 8:
		var y := row * 64
		var x := 0
		while x < 512:
			var w := rng.randi_range(110, 190)
			if 512 - (x + w) < 100:
				w = 512 - x                                   # last block ends exactly at the edge: seamless
			var s := rng.randf_range(0.86, 1.1)
			img.fill_rect(Rect2i(x + 3, y + 3, w - 6, 58), Color(0.80 * s, 0.67 * s, 0.48 * s))
			x += w
	for i in 9000:                                            # grain
		var px := rng.randi_range(0, 511)
		var py := rng.randi_range(0, 511)
		var c := img.get_pixel(px, py)
		img.set_pixel(px, py, c.darkened(0.14) if rng.randf() < 0.6 else c.lightened(0.1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _wood_tex() -> Texture2D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for p in 8:
		var s := rng.randf_range(0.8, 1.1)
		img.fill_rect(Rect2i(p * 32, 0, 32, 256), Color(0.52 * s, 0.35 * s, 0.2 * s))
		img.fill_rect(Rect2i(p * 32, 0, 2, 256), Color(0.2, 0.13, 0.08))
		for g in 5:
			var gx := p * 32 + rng.randi_range(4, 28)
			var gy := rng.randi_range(0, 200)
			img.fill_rect(Rect2i(gx, gy, 1, rng.randi_range(20, 56)), Color(0.36 * s, 0.24 * s, 0.13))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _crate_tex() -> Texture2D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for p in 8:
		var s := rng.randf_range(0.85, 1.08)
		img.fill_rect(Rect2i(0, p * 32, 256, 32), Color(0.56 * s, 0.4 * s, 0.24 * s))
		img.fill_rect(Rect2i(0, p * 32, 256, 2), Color(0.25, 0.17, 0.1))
	var frame := Color(0.36, 0.24, 0.13)
	img.fill_rect(Rect2i(0, 0, 256, 20), frame)
	img.fill_rect(Rect2i(0, 236, 256, 20), frame)
	img.fill_rect(Rect2i(0, 0, 20, 256), frame)
	img.fill_rect(Rect2i(236, 0, 20, 256), frame)
	for i in range(20, 236, 2):                               # diagonal brace
		img.fill_rect(Rect2i(i - 6, i - 6, 12, 12), frame)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _sand_mat() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.60, 0.47, 0.31), Color(0.80, 0.66, 0.46)])
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.color_ramp = grad
	var bump := NoiseTexture2D.new()
	var n2 := FastNoiseLite.new()
	n2.frequency = 0.09
	bump.noise = n2
	bump.width = 512
	bump.height = 512
	bump.seamless = true
	bump.as_normal_map = true
	bump.bump_strength = 4.0
	var m := _tri_mat(tex, 0.125, 1.0)
	m.normal_enabled = true
	m.normal_texture = bump
	return m


# ---------- sky, sun, haze ----------

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.30, 0.66)
	sky_mat.sky_horizon_color = Color(0.80, 0.78, 0.72)
	sky_mat.ground_horizon_color = Color(0.78, 0.68, 0.52)
	sky_mat.ground_bottom_color = Color(0.6, 0.5, 0.36)
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_exposure = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.78, 0.64)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.light_angular_distance = 0.6
	add_child(sun)


func _ground() -> void:
	var b := _box(Vector3(0, -0.5, 0), Vector3(1200, 1, 1200), _sand, "sand")
	b.set_meta("is_ground", true)


# ---------- building helpers ----------

func _box(pos: Vector3, size: Vector3, mat: Material, surface: String = "stone", yaw_deg: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees.y = yaw_deg
	body.set_meta("surface", surface)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


## A wall along local x (thickness along z), base on the ground. Openings are cut with CSG.
## opening: { x, w, h, sill?, arch? } with x along the wall, h = height of the straight part.
func _wall(pos: Vector3, length: float, thick: float, yaw_deg: float, height: float = WALL_H, openings: Array = []) -> void:
	if openings.is_empty():
		_box(pos + Vector3(0, height * 0.5, 0), Vector3(length, height, thick), _stone, "stone", yaw_deg)
		return
	var root := CSGCombiner3D.new()
	root.use_collision = true
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var base := CSGBox3D.new()
	base.size = Vector3(length, height, thick)
	base.position = Vector3(0, height * 0.5, 0)
	base.material = _stone
	root.add_child(base)
	for o in openings:
		var sill: float = o.get("sill", 0.0)
		var cut := CSGBox3D.new()
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		cut.size = Vector3(o.w, o.h - sill, thick + 0.2)
		cut.position = Vector3(o.x, sill + (o.h - sill) * 0.5, 0)
		cut.material = _stone
		root.add_child(cut)
		if o.get("arch", false):
			var cyl := CSGCylinder3D.new()
			cyl.operation = CSGShape3D.OPERATION_SUBTRACTION
			cyl.radius = o.w * 0.5
			cyl.height = thick + 0.2
			cyl.sides = 24
			cyl.rotation_degrees.x = 90
			cyl.position = Vector3(o.x, o.h, 0)
			cyl.material = _stone
			root.add_child(cyl)


func _walls() -> void:
	_wall(Vector3(0, 0, -10.5), 26, 1, 0)                                   # north
	_wall(Vector3(-12.5, 0, 0), 20, 1, 90)                                  # west
	# east wall (local x runs toward -z): doorway at world z=+2, window at z=-6
	_wall(Vector3(12.5, 0, 0), 20, 1, 90, WALL_H, [
		{"x": -2.0, "w": 3.0, "h": 2.6, "arch": true},
		{"x": 6.0, "w": 2.2, "h": 2.9, "sill": 1.2},
	])
	_wall(Vector3(0, 0, 10.5), 26, 1, 0, WALL_H, [{"x": -6.0, "w": 4.0, "h": 2.6, "arch": true}])   # south, tunnel mouth
	# wall caps
	for c in [[Vector3(0, WALL_H + 0.12, -10.5), Vector3(26.6, 0.25, 1.5)], [Vector3(-12.5, WALL_H + 0.12, 0), Vector3(1.5, 0.25, 21.6)]]:
		_box(c[0], c[1], _stone, "stone")


func _tunnel() -> void:
	_wall(Vector3(-8.5, 0, 18.75), 17.5, 1, 90, 5.0)                        # west side
	_wall(Vector3(-3.5, 0, 18.75), 17.5, 1, 90, 5.0)                        # east side
	_wall(Vector3(-6, 0, 27.0), 6, 1, 0, 5.0)                               # end
	_box(Vector3(-6, 4.8, 18.7), Vector3(6, 0.4, 16.6), _stone, "stone")    # roof
	_box(Vector3(-6, -0.03, 18.5), Vector3(4, 0.1, 17), _stone, "stone")    # stone floor
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-6, 3.4, 18)
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.2
	lamp.omni_range = 9.0
	add_child(lamp)


func _corridor() -> void:
	_wall(Vector3(19.5, 0, 0), 21, 1, 90)                                   # outer wall
	_wall(Vector3(16.5, 0, -10.5), 8, 1, 0)
	_wall(Vector3(16.5, 0, 10.5), 8, 1, 0)


func _doors_and_window() -> void:
	# Two door leaves swung open flat against the yard face, with iron straps.
	for zc in [-0.3, 4.3]:
		_box(Vector3(11.93, 1.3, zc), Vector3(0.1, 2.6, 1.6), _wood, "wood").get_child(0).disabled = true
		for sy in [0.6, 2.0]:
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.04, 0.12, 1.6)
			strap.mesh = sm
			strap.material_override = _rust
			strap.position = Vector3(11.86, sy, zc)
			add_child(strap)
	# Window frame: sill and lintel beams, two posts, a shutter flat on the corridor side.
	_box(Vector3(12.5, 1.14, -6), Vector3(1.4, 0.12, 2.4), _dark_wood, "wood")
	_box(Vector3(12.5, 2.96, -6), Vector3(1.4, 0.14, 2.6), _dark_wood, "wood")
	_box(Vector3(13.15, 2.05, -7.85), Vector3(0.08, 1.7, 1.1), _wood, "wood").get_child(0).disabled = true


func _beams() -> void:
	# Roof beams poking through the wall tops, as on old desert buildings.
	var y := WALL_H - 0.55
	for z in [-8, -4, 8]:
		_box(Vector3(12.5, y, z), Vector3(1.7, 0.22, 0.22), _dark_wood, "wood")
	for z in range(-8, 9, 4):
		_box(Vector3(-12.5, y, z), Vector3(1.7, 0.22, 0.22), _dark_wood, "wood")
	for x in range(-10, 11, 4):
		_box(Vector3(x, y, -10.5), Vector3(0.22, 0.22, 1.7), _dark_wood, "wood")
		if x < -9 or x > -3:
			_box(Vector3(x, y, 10.5), Vector3(0.22, 0.22, 1.7), _dark_wood, "wood")


func _crates() -> void:
	# [x, z, levels, yaw degrees]; 1.1 m each, a second level can be reached from the first by a jump.
	var list := [
		[-6.0, -4.0, 2, 5.0], [-6.0, -5.2, 1, -4.0], [-7.2, -4.0, 1, 0.0],
		[3.0, -3.0, 1, 10.0], [3.0, -4.15, 1, 0.0], [4.15, -3.0, 2, -6.0],
		[-2.0, -7.5, 2, 0.0],
		[8.0, -6.0, 1, 12.0], [8.0, -7.1, 1, 0.0],
		[-9.0, 7.0, 1, 0.0], [-9.0, 8.1, 1, 3.0], [9.0, 7.0, 1, -10.0],
		[15.0, -4.0, 1, 0.0], [16.2, -4.0, 1, 0.0], [16.0, 5.0, 2, 0.0],
	]
	for c in list:
		for lvl in int(c[2]):
			_box(Vector3(c[0], Rules.CRATE_HEIGHT * (lvl + 0.5), c[1]), Vector3.ONE * Rules.CRATE_HEIGHT, _crate, "wood", c[3])


func _props() -> void:
	for p in [Vector2(10.5, 8.5), Vector2(11.3, 8.3), Vector2(-11, -8.5), Vector2(14, 8)]:
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, 0.45, p.y)
		body.set_meta("surface", "wood")
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = 0.9
		cs.shape = cyl
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.3
		cm.bottom_radius = 0.3
		cm.height = 0.9
		mi.mesh = cm
		mi.material_override = _rust
		body.add_child(mi)
		add_child(body)
	# Site marker painted on the sand.
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 4.0
	rm.bottom_radius = 4.0
	rm.height = 0.01
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.85, 0.45, 0.15, 0.22)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.material = rmat
	ring.mesh = rm
	ring.position = Vector3(0, 0.012, 0)
	add_child(ring)
	var label := Label3D.new()
	label.text = "B"
	label.font_size = 700
	label.pixel_size = 0.004
	label.modulate = Color(0.9, 0.5, 0.15, 0.85)
	label.shaded = false
	label.outline_size = 0
	label.double_sided = true
	label.rotation_degrees.x = -90
	label.position = Vector3(0, 0.03, 0)
	add_child(label)


func _mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.40, 0.28, 0.22)
	rock.roughness = 1.0
	var base := StandardMaterial3D.new()
	base.albedo_color = Color(0.58, 0.44, 0.30)
	base.roughness = 1.0
	for i in 24:
		var ang := TAU * i / 24.0 + rng.randf_range(-0.08, 0.08)
		var dist := rng.randf_range(230.0, 320.0)
		var h := rng.randf_range(110.0, 200.0)
		var r := rng.randf_range(90.0, 150.0)
		var origin := centre + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var yaw := rng.randf_range(0, 360)
		# a sandy foot, a rocky peak, and a smaller shoulder so the outline is not one triangle
		_cone(origin, r, 2.0, h * 0.45, base, yaw)
		_cone(origin + Vector3(0, h * 0.3, 0), r * 0.62, rng.randf_range(0.0, 8.0), h * 0.7, rock, yaw + 20.0)
		for k in 3:
			var off := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 0.8
			_cone(origin + off, r * rng.randf_range(0.3, 0.55), rng.randf_range(0.0, 5.0), h * rng.randf_range(0.45, 0.85), rock if k != 1 else base, yaw + 55.0 * k)


func _cone(pos: Vector3, bottom_r: float, top_r: float, height: float, mat: Material, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = height
	cm.radial_segments = 7
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, height * 0.5 - 3.0, 0)
	mi.rotation_degrees.y = yaw
	add_child(mi)

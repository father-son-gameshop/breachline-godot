class_name SandgateView
extends MapB
## Draws the Sandgate boxes of the map data in the desert look: CC0 photo plaster, paving and cracked ground, a photographed sky,
## soft warm light, a skyline of distant buildings, domes and palms. Visual only: rays use GameMap's own colliders.

const TEX := "res://assets/textures/"

var _plaster: Texture2D
var _paving: Texture2D
var _dirt_noise: NoiseTexture2D
var _container: StandardMaterial3D
var _wall_mat: ShaderMaterial


func build_from(map: GameMap) -> void:
	centre = Vector3((map.bounds_min.x + map.bounds_max.x) * 0.5, 0.0, (map.bounds_min.z + map.bounds_max.z) * 0.5)
	_make_materials()
	_sky_and_light()
	_ground_plane()
	for i in map.boxes.size():
		_draw_box(map.boxes[i], map.materials[i])
	_ridge_ring()
	_skyline(map)


func _tex(name: String) -> Texture2D:
	return load(TEX + name) as Texture2D


# ---------- materials ----------

func _make_materials() -> void:
	_plaster = _tex("yellow_plaster_diff_1k.jpg")
	_paving = _tex("concrete_floor_worn_001_diff_1k.jpg")
	_dirt_noise = NoiseTexture2D.new()
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.02
	nz.fractal_octaves = 4
	_dirt_noise.noise = nz
	_dirt_noise.width = 256
	_dirt_noise.height = 256
	_dirt_noise.seamless = true
	_wall_mat = _surface_material()
	_stone = _wall_mat
	_crate = StandardMaterial3D.new()
	_crate.albedo_texture = _crate_tex()
	_crate.roughness = 0.85
	_dark_wood = StandardMaterial3D.new()
	_dark_wood.albedo_texture = _tex("wood_planks_grey_diff_1k.jpg")
	_dark_wood.normal_enabled = true
	_dark_wood.normal_texture = _tex("wood_planks_grey_nor_gl_1k.jpg")
	_dark_wood.albedo_color = Color(0.62, 0.42, 0.28)
	_dark_wood.uv1_triplanar = true
	_dark_wood.uv1_world_triplanar = true
	_dark_wood.uv1_scale = Vector3.ONE * 0.5
	_dark_wood.roughness = 0.85
	_wood = _dark_wood
	_container = StandardMaterial3D.new()
	_container.albedo_texture = _crate.albedo_texture
	_container.albedo_color = Color(0.55, 0.68, 0.62)
	_container.roughness = 0.7
	_rust = StandardMaterial3D.new()
	_rust.albedo_color = Color(0.42, 0.27, 0.2)
	_rust.metallic = 0.4
	_sand = _ground_material()


## Sand colour in broad patches, with the cracked-earth photo only as faint relief and its normal map.
func _ground_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = wpos.xz * 0.11;
	float l = dot(texture(ground_tex, uv).rgb, vec3(0.3, 0.59, 0.11));
	float patch1 = texture(noise_tex, wpos.xz * 0.02).r;
	float fine = texture(noise_tex, wpos.xz * 0.7).r;
	vec3 sand = mix(vec3(0.58, 0.46, 0.31), vec3(0.72, 0.59, 0.41), patch1);
	ALBEDO = sand * mix(0.86, 1.1, clamp(l * 1.8, 0.0, 1.0)) * mix(0.94, 1.05, fine);
	ROUGHNESS = 1.0;
	NORMAL_MAP = texture(ground_nor, uv).rgb;
	NORMAL_MAP_DEPTH = 0.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("ground_tex", _tex("dry_ground_01_diff_1k.jpg"))
	m.set_shader_parameter("ground_nor", _tex("dry_ground_01_nor_gl_1k.jpg"))
	m.set_shader_parameter("noise_tex", _dirt_noise)
	return m


## Plaster on the sides, worn paving on top faces above the ground, a little dirt at the foot and big soft stains.
func _surface_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D wall_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wnormal;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 tan_plaster(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 d = mix(vec3(l), c, 0.45);
	return d * vec3(1.85, 1.62, 1.28);
}
void fragment() {
	vec3 n = abs(wnormal);
	float down = smoothstep(0.5, 0.8, -wnormal.y);
	float wx = n.x;
	float wz = n.z;
	float wy = n.y * down;
	float wsum = max(wx + wz + wy, 0.001);
	float s = 0.28;
	vec3 wall = (texture(wall_tex, wpos.zy * s).rgb * wx + texture(wall_tex, wpos.xy * s).rgb * wz + texture(wall_tex, wpos.xz * s).rgb * wy) / wsum;
	wall = tan_plaster(wall);
	float blotch = texture(noise_tex, wpos.xz * 0.05 + wpos.y * 0.04).r;
	float fine = texture(noise_tex, wpos.xy * 0.35 + wpos.zy * 0.35).r;
	wall *= mix(0.78, 1.12, blotch) * mix(0.92, 1.06, fine);
	float course = floor(wpos.y / 0.6);
	float along = wpos.x * wz + wpos.z * wx;
	float seam_h = smoothstep(0.0, 0.035, fract(wpos.y / 0.6)) * (1.0 - smoothstep(0.965, 1.0, fract(wpos.y / 0.6)));
	float seam_v = smoothstep(0.0, 0.02, fract(along / 1.2 + course * 0.37)) * (1.0 - smoothstep(0.98, 1.0, fract(along / 1.2 + course * 0.37)));
	wall *= mix(0.86, 1.0, seam_h * seam_v);
	float low = smoothstep(1.6, 0.0, wpos.y);
	wall *= 1.0 - low * 0.28;
	vec3 top = texture(floor_tex, wpos.xz * 0.22).rgb;
	float tl = dot(top, vec3(0.3, 0.59, 0.11));
	top = vec3(tl) * vec3(0.98, 0.86, 0.68) * mix(0.8, 1.1, blotch);
	float up = smoothstep(0.5, 0.8, wnormal.y);
	ALBEDO = mix(wall, top, up);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("wall_tex", _plaster)
	m.set_shader_parameter("floor_tex", _paving)
	m.set_shader_parameter("noise_tex", _dirt_noise)
	return m


# ---------- sky, sun, haze ----------

func _sky_and_light() -> void:
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = _tex("kloofendal_48d_partly_cloudy_puresky_1k.hdr")
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.76, 0.68)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.95
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -40, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 130.0
	sun.light_angular_distance = 1.0
	add_child(sun)


func _ground_plane() -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1200, 1, 1200)
	mi.mesh = bm
	mi.material_override = _sand
	mi.position = Vector3(centre.x, -0.5, centre.z)
	add_child(mi)


# ---------- the boxes ----------

func _draw_box(b: PackedFloat64Array, material: String) -> void:
	var size := Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])
	var pos := Vector3((b[0] + b[3]) * 0.5, (b[1] + b[4]) * 0.5, (b[2] + b[5]) * 0.5)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var thin_door: bool = material == "wood" and size.y > 2.0
	match material:
		"wood":
			mi.material_override = _dark_wood if thin_door else _crate
		"container":
			mi.material_override = _container
		_:
			mi.material_override = _wall_mat
	add_child(mi)
	if material == "concrete" and absf(b[4] - 6.0) < 0.01 and size.x > 1.0 and size.z > 1.0:
		_parapet(pos, size)


## A cap and small merlons on the 6 m house walls, as on the Dust walls.
func _parapet(pos: Vector3, size: Vector3) -> void:
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(size.x + 0.2, 0.16, size.z + 0.2)
	cap.mesh = cm
	cap.material_override = _wall_mat
	cap.position = Vector3(pos.x, 6.08, pos.z)
	add_child(cap)
	var long_x := size.x >= size.z
	var length := size.x if long_x else size.z
	if length < 3.0 or minf(size.x, size.z) > 2.2:
		return
	var n := int(length / 1.6)
	for i in n:
		var t := -length * 0.5 + (i + 0.5) * length / n
		var m := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.38, 0.38, 0.38)
		m.mesh = mm
		m.material_override = _wall_mat
		m.position = Vector3(pos.x + (t if long_x else 0.0), 6.35, pos.z + (0.0 if long_x else t))
		m.rotation_degrees.y = 45.0
		add_child(m)


# ---------- scenery ----------

## A ring of noisy mountain ridges around the map: one mesh, vertex colours sand -> rock.
func _ridge_ring() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.9
	noise.fractal_octaves = 4
	var detail := FastNoiseLite.new()
	detail.seed = 9
	detail.frequency = 6.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 220
	var rings := 14
	var r0 := 300.0
	var r1 := 620.0
	var pts: Array = []
	for j in rings + 1:
		var row: Array = []
		var f := float(j) / rings
		var r := lerpf(r0, r1, f)
		for i in segs + 1:
			var ang := TAU * float(i % segs) / segs
			var ridge := 0.5 + 0.5 * noise.get_noise_2d(cos(ang) * 3.0, sin(ang) * 3.0)
			var crest := 60.0 + 150.0 * ridge * ridge
			var profile := sin(clampf(f * 1.25, 0.0, 1.0) * PI * 0.5) * (1.0 - 0.45 * maxf(f - 0.55, 0.0))
			var rough := 0.5 + 0.5 * detail.get_noise_3d(cos(ang) * 40.0, r * 0.05, sin(ang) * 40.0)
			var h := crest * profile * (0.75 + 0.5 * rough) - 6.0
			row.append(Vector3(centre.x + cos(ang) * r, h, centre.z + sin(ang) * r))
		pts.append(row)
	for j in rings:
		for i in segs:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			for tri in [[a, c, b], [b, c, d]]:
				for v in tri:
					var t := clampf(v.y / 150.0, 0.0, 1.0)
					var col := Color(0.72, 0.60, 0.43).lerp(Color(0.55, 0.40, 0.30), smoothstep(0.0, 0.45, t)).lerp(Color(0.40, 0.30, 0.25), smoothstep(0.45, 1.0, t))
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Distant town (blocky buildings with domes) and palms around the walls, so the horizon is not empty.
func _skyline(map: GameMap) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.2, 0.3, 0.5)
	dome_mat.metallic = 0.35
	dome_mat.roughness = 0.45
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.68, 0.3)
	gold.metallic = 0.8
	gold.roughness = 0.35
	for i in 46:
		var ang := TAU * i / 46.0 + rng.randf_range(-0.05, 0.05)
		var dist := rng.randf_range(95.0, 190.0)
		var w := rng.randf_range(12.0, 30.0)
		var d := rng.randf_range(12.0, 30.0)
		var h := rng.randf_range(10.0, 26.0)
		var p := centre + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		mi.mesh = bm
		mi.material_override = _wall_mat
		mi.position = p + Vector3(0, h * 0.5 - 1.0, 0)
		mi.rotation_degrees.y = rng.randf_range(0, 90)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if rng.randf() < 0.3:
			var dm := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = minf(w, d) * 0.4
			sm.height = sm.radius * 2.0
			dm.mesh = sm
			dm.material_override = dome_mat
			dm.position = p + Vector3(0, h - 1.0, 0)
			dm.scale = Vector3(1.0, 0.8, 1.0)
			dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(dm)
			var tip := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.0
			tm.bottom_radius = 0.5
			tm.height = 3.0
			tip.mesh = tm
			tip.material_override = gold
			tip.position = p + Vector3(0, h - 1.0 + sm.radius * 0.8 + 1.0, 0)
			add_child(tip)
	# palms just outside the walls: their crowns show above the 6 m perimeter
	var spots: Array = []
	for i in 22:
		var side := i % 4
		var t := rng.randf()
		var off := rng.randf_range(6.0, 22.0)
		match side:
			0: spots.append(Vector3(map.bounds_min.x + t * (map.bounds_max.x - map.bounds_min.x), 0, map.bounds_min.z - off))
			1: spots.append(Vector3(map.bounds_min.x + t * (map.bounds_max.x - map.bounds_min.x), 0, map.bounds_max.z + off))
			2: spots.append(Vector3(map.bounds_min.x - off, 0, map.bounds_min.z + t * (map.bounds_max.z - map.bounds_min.z)))
			_: spots.append(Vector3(map.bounds_max.x + off, 0, map.bounds_min.z + t * (map.bounds_max.z - map.bounds_min.z)))
	for sp in spots:
		_palm(sp, rng)


func _palm(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(9.0, 13.0)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18
	tm.bottom_radius = 0.34
	tm.height = h
	tm.radial_segments = 8
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.45, 0.36, 0.26)
	tmat.roughness = 1.0
	tm.material = tmat
	trunk.mesh = tm
	trunk.position = pos + Vector3(0, h * 0.5, 0)
	trunk.rotation_degrees = Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
	add_child(trunk)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.2, 0.36, 0.16)
	leaf_mat.roughness = 0.8
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 9:
		var leaf := MeshInstance3D.new()
		var qm := PrismMesh.new()
		qm.size = Vector3(0.9, 4.2, 0.05)
		qm.left_to_right = 0.5
		qm.material = leaf_mat
		leaf.mesh = qm
		leaf.position = pos + Vector3(0, h, 0)
		leaf.rotation_degrees = Vector3(rng.randf_range(62, 80), i * 40.0 + rng.randf_range(-10, 10), 0)
		leaf.translate_object_local(Vector3(0, 2.0, 0))
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(leaf)

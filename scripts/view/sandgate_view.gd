class_name SandgateView
extends MapB
## Draws the Sandgate boxes of the map data in the desert look. Visual only: rays use GameMap's own colliders.

var _tint_cache: Dictionary = {}
var _sand_tex: NoiseTexture2D


func build_from(map: GameMap) -> void:
	centre = Vector3((map.bounds_min.x + map.bounds_max.x) * 0.5, 0.0, (map.bounds_min.z + map.bounds_max.z) * 0.5)
	_make_materials()
	_environment()
	_ground_plane()
	for i in map.boxes.size():
		_draw_box(map.boxes[i], map.materials[i])
	_ridge_ring()


## A ring of noisy mountain ridges around the map (replaces the step-1 cones): one mesh, vertex colours sand -> rock.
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
	var r0 := 230.0
	var r1 := 520.0
	var pts: Array = []
	for j in rings + 1:
		var row: Array = []
		var f := float(j) / rings
		var r := lerpf(r0, r1, f)
		for i in segs + 1:
			var ang := TAU * float(i % segs) / segs
			var ridge := 0.5 + 0.5 * noise.get_noise_2d(cos(ang) * 3.0, sin(ang) * 3.0)
			var crest := 70.0 + 190.0 * ridge * ridge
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
					var t := clampf(v.y / 180.0, 0.0, 1.0)
					var col := Color(0.70, 0.56, 0.38).lerp(Color(0.52, 0.36, 0.27), smoothstep(0.0, 0.45, t)).lerp(Color(0.33, 0.24, 0.2), smoothstep(0.45, 1.0, t))
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _ground_plane() -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1200, 1, 1200)
	mi.mesh = bm
	mi.material_override = _sand
	mi.position = Vector3(centre.x, -0.5, centre.z)
	add_child(mi)


## The stone shader of MapB plus sand on every upward face, so floors and roofs read as sandy ground.
func _stone_mat() -> Material:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	float down = smoothstep(0.5, 0.8, -wnormal.y);
	float wx = n.x;
	float wz = n.z;
	float wy = n.y * down;
	float wsum = max(wx + wz + wy, 0.001);
	vec3 wall = (texture(albedo_tex, wpos.zy * tex_scale).rgb * wx + texture(albedo_tex, wpos.xy * tex_scale).rgb * wz + texture(albedo_tex, wpos.xz * tex_scale).rgb * wy) / wsum;
	float blotch = texture(dirt_noise, wpos.xz * 0.045 + wpos.y * 0.03).r;
	float fine = texture(dirt_noise, wpos.xy * 0.4 + wpos.zy * 0.4).r;
	float low = smoothstep(2.2, 0.0, wpos.y);
	wall *= mix(0.72, 1.12, blotch) * mix(0.9, 1.05, fine) * (1.0 - low * 0.35);
	wall = mix(wall, wall * vec3(0.9, 0.82, 0.72), low * 0.5);
	vec3 top = texture(sand_tex, wpos.xz * 0.125).rgb * mix(0.85, 1.1, blotch);
	float up = smoothstep(0.5, 0.8, wnormal.y);
	ALBEDO = mix(wall, top, up);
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
	_sand_tex = NoiseTexture2D.new()
	var sn := FastNoiseLite.new()
	sn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	sn.frequency = 0.035
	sn.fractal_octaves = 4
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.60, 0.47, 0.31), Color(0.80, 0.66, 0.46)])
	_sand_tex.noise = sn
	_sand_tex.width = 512
	_sand_tex.height = 512
	_sand_tex.seamless = true
	_sand_tex.color_ramp = grad
	m.set_shader_parameter("sand_tex", _sand_tex)
	return m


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
			mi.material_override = _container_mat()
		_:
			mi.material_override = _stone
	add_child(mi)
	# a darker cap on the 6 m house walls, as on old adobe buildings
	if material == "concrete" and absf(b[4] - 6.0) < 0.01 and size.x > 1.0 and size.z > 1.0:
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(size.x + 0.16, 0.14, size.z + 0.16)
		cap.mesh = cm
		cap.material_override = _stone
		cap.position = Vector3(pos.x, 6.07, pos.z)
		add_child(cap)


func _container_mat() -> Material:
	if not _tint_cache.has("container"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _crate.albedo_texture
		m.albedo_color = Color(0.55, 0.68, 0.62)
		m.roughness = 0.7
		_tint_cache["container"] = m
	return _tint_cache["container"]

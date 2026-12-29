extends SceneTree
## Run (opens a window): godot --path . --resolution 1800x900 --script tools/gun_row.gd
## Saves shots/gun_row.png: all 18 guns side-on (muzzle direction = screen right), a red dot on the Muzzle node.

const IDS := ["kestrel", "ak47", "aug", "harrier", "longwatch", "awp", "hornet", "wren", "p90", "breaker12", "xm1014", "gannet", "m249", "hailstone", "p10", "glock18", "deagle", "petrel"]


func _initialize() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://shots")
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.85, 0.87, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 0.9)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	world.add_child(sun)
	var cols := 3
	for i in IDS.size():
		var g := GunModel.build(Tuning.GUN_CLASS[IDS[i]], IDS[i])
		g.position = Vector3(0, -(i / cols) * 0.42, -(i % cols) * 1.5)   # screen right is -Z, so columns go leftwards
		world.add_child(g)
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.025
		sm.height = 0.05
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.RED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mat
		dot.mesh = sm
		g.add_child(dot)
		dot.position = (g.get_node("Muzzle") as Node3D).position
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.7
	world.add_child(cam)
	cam.current = true
	cam.position = Vector3(5, -1.05, -1.5)
	cam.look_at(Vector3(0, -1.05, -1.5), Vector3.UP)
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png("res://shots/gun_row.png")
	print("saved gun_row")
	quit()

extends SceneTree
## Run (opens a window): godot --path . --script tools/shots.gd
## Saves screenshots of the real game to shots/ so the look can be checked without playing.

const VIEWS := [
	["01_tunnel_spawn", Vector3(-6, 0, 24.5), 0.0, 0.0],
	["02_tunnel_mouth", Vector3(-6, 0, 14), 0.0, 0.0],
	["03_yard_entry", Vector3(-6, 0, 9.5), 0.0, -0.05],
	["04_doors_window", Vector3(-2, 0, 0), -90.0, 0.0],
	["05_crates_nw", Vector3(2, 0, 6), 35.0, -0.05],
	["06_site_b_north", Vector3(0, 0, 8), 0.0, 0.1],
	["07_sky_mountains", Vector3(-3, 1.1, 3), 0.0, 0.3],
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	var player: Player = null
	var enemy: Enemy = null
	for c in scene.get_children():
		if c is Player:
			player = c
		elif c is Enemy:
			enemy = c
	enemy.global_position = Vector3(40, 0, 40)     # out of the way for the scenery shots
	enemy.set_physics_process(false)
	player.set_physics_process(false)
	for v in VIEWS:
		player.global_position = v[1]
		player.rotation.y = deg_to_rad(v[2])
		player._pitch = v[3]
		player._head.rotation.x = v[3]
		for i in 6:
			await process_frame
		_save(v[0])
	# Enemy in view + muzzle flash + grenade blast.
	player.global_position = Vector3(-6, 0, 9.5)
	player.rotation.y = 0.0
	player._pitch = 0.0
	enemy.global_position = Vector3(-4, 0, -2)
	enemy._model.rotation.y = PI
	for i in 6:
		await process_frame
	_save("08_enemy_far")
	enemy.global_position = Vector3(-5, 0, 2)
	for i in 6:
		await process_frame
	_save("09_enemy_near")
	player._flash.light_energy = 3.0
	player._flash_mesh.visible = true
	Fx.tracer(scene, player._muzzle.global_position, Vector3(-5, 1.3, 2))
	for i in 2:
		await process_frame
	_save("10_muzzle_flash")
	player._flash.light_energy = 0.0
	player._flash_mesh.visible = false
	Fx.blast(scene, Vector3(-6, 0, 3))
	for i in 12:
		await process_frame
	_save("11_blast")
	quit()


func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("res://shots/%s.png" % name)
	print("saved ", name, " ", img.get_size())

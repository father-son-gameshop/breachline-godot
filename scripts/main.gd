extends Node3D
## Step 1: site B, one player, one enemy.


func _ready() -> void:
	var map := MapB.new()
	add_child(map)
	map.build()
	var player := Player.new()
	add_child(player)
	player.global_position = MapB.SPAWN
	var enemy := Enemy.new()
	enemy.setup(player, MapB.PATROL)
	add_child(enemy)
	player.noise.connect(enemy.hear)
	enemy.killed.connect(func() -> void: player.show_message("Enemy down — he comes back in 5 s", 3.0))
	player.show_message("Site B — WASD move, Shift run, Space jump, click fire, R reload, G grenade", 6.0)

class_name Grenade
extends RigidBody3D
## Frag grenade: bounces, explodes after the fuse. Damage by distance (Rules.grenade_damage), blocked by walls.

var thrower: Node
var _fuse := Rules.GRENADE_FUSE
var _bounce_cd := 0.0
var _done := false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	mass = 0.4
	continuous_cd = true
	linear_damp = 0.25
	angular_damp = 1.0
	contact_monitor = true
	max_contacts_reported = 4
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.45
	pm.friction = 0.8
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.08
	cs.shape = ss
	add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.3, 0.2)
	m.roughness = 0.5
	m.metallic = 0.4
	sm.material = m
	mi.mesh = sm
	add_child(mi)
	body_entered.connect(_on_bounce)


func _on_bounce(_body: Node) -> void:
	if _bounce_cd <= 0.0 and linear_velocity.length() > 1.0:
		_bounce_cd = 0.12
		Sfx.play_at(get_tree().current_scene, Sfx.pick("bounce"), global_position, -3.0, 6.0, 40.0)


func _physics_process(delta: float) -> void:
	_bounce_cd -= delta
	_fuse -= delta
	if _fuse <= 0.0 and not _done:
		_explode()


func _explode() -> void:
	_done = true
	var root := get_tree().current_scene
	var space := get_world_3d().direct_space_state
	for t in get_tree().get_nodes_in_group("damageable"):
		var target := t as Node3D
		var center := target.global_position + Vector3(0, 0.9, 0)
		var dist := global_position.distance_to(center)
		if dist >= Rules.GRENADE_REACH_M:
			continue
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.1, 0), center, 1)  # walls block the blast
		if not space.intersect_ray(q).is_empty():
			continue
		target.call("hurt", Rules.grenade_damage(dist))
		if target is Player:
			(target as Player).shake(clampf(1.0 - dist / 25.0, 0.2, 1.0))
	for e in get_tree().get_nodes_in_group("enemies"):
		e.call("hear", global_position, 45.0)
	Fx.blast(root, global_position)
	Sfx.play_at(root, Sfx.pick("boom"), global_position, 3.0, 20.0, 160.0)
	queue_free()

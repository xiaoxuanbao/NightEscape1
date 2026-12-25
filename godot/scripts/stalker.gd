extends CharacterBody3D
class_name Stalker

enum State { PATROL, INVESTIGATE, CHASE, SEARCH }
@export var patrol_speed := 1.25
@export var chase_speed := 3.0
@export var sight_distance := 12.0
var state := State.PATROL
var player: Node3D
var waypoints: Array[Vector3] = []
var waypoint_index := 0
var last_known_position := Vector3.ZERO
var search_timer := 0.0
var alert_timer := 0.0
var gravity := 18.0
var eye_light: OmniLight3D

func _ready() -> void:
	add_to_group("stalker")
	_build_model()

func _build_model() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.9
	shape.shape = capsule
	shape.position.y = 0.95
	add_child(shape)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.34
	mesh.height = 1.9
	body.mesh = mesh
	body.position.y = 0.95
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.055, 0.045, 0.052)
	mat.roughness = 0.92
	mat.metallic = 0.05
	body.material_override = mat
	add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position = Vector3(0, 1.72, -0.03)
	head.material_override = mat
	add_child(head)
	for x in [-0.085, 0.085]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.035
		eye_mesh.height = 0.07
		eye.mesh = eye_mesh
		eye.position = Vector3(x, 1.74, -0.235)
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(0.9, 0.015, 0.008)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(0.8, 0.005, 0.002)
		eye.material_override = eye_mat
		add_child(eye)
	eye_light = OmniLight3D.new()
	eye_light.position = Vector3(0, 1.72, -0.25)
	eye_light.light_color = Color(0.8, 0.01, 0.005)
	eye_light.light_energy = 0.25
	eye_light.omni_range = 1.4
	add_child(eye_light)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var distance := global_position.distance_to(player.global_position)
	var visible_player := distance < sight_distance and _can_see_player()
	if visible_player:
		state = State.CHASE
		last_known_position = player.global_position
		alert_timer = 4.0
	elif state == State.CHASE:
		alert_timer -= delta
		if alert_timer <= 0.0:
			state = State.SEARCH
			search_timer = 4.0
	var target := global_position
	var speed := patrol_speed
	if state == State.PATROL:
		if waypoints.size() > 0:
			target = waypoints[waypoint_index]
			if global_position.distance_to(target) < 0.65:
				waypoint_index = (waypoint_index + 1) % waypoints.size()
	elif state == State.INVESTIGATE:
		target = last_known_position
		speed = patrol_speed * 1.25
	elif state == State.CHASE:
		target = player.global_position
		speed = chase_speed
	elif state == State.SEARCH:
		target = last_known_position
		speed = patrol_speed
		search_timer -= delta
		if search_timer <= 0.0:
			state = State.PATROL
	var flat := target - global_position
	flat.y = 0.0
	if flat.length() > 0.12:
		var direction := flat.normalized()
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		look_at(global_position + direction, Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 3.0 * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if distance < 1.15:
		get_tree().call_group("game_manager", "player_caught")

func _can_see_player() -> bool:
	var from := global_position + Vector3.UP * 1.55
	var to := player.global_position + Vector3.UP * 1.35
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player

func hear_noise(position: Vector3, radius: float) -> void:
	if global_position.distance_to(position) <= radius and state != State.CHASE:
		last_known_position = position
		state = State.INVESTIGATE

extends CharacterBody3D
class_name EscapePlayer

@export var walk_speed := 3.2
@export var run_speed := 5.4
@export var mouse_sensitivity := 0.0018
@export var gravity := 18.0
var can_move := true
var is_hidden := false
var stamina := 100.0
var flashlight_on := true
var inventory: Array[String] = []
var pitch := 0.0
var joystick := Vector2.ZERO
var wants_run := false
var wants_crouch := false

var camera: Camera3D
var flashlight: SpotLight3D
var prompt_label: Label
var hud_label: Label

func _ready() -> void:
	_build_body()
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.83
	add_child(collision)
	camera = Camera3D.new()
	camera.position.y = 1.48
	camera.fov = 78
	camera.current = true
	add_child(camera)
	flashlight = SpotLight3D.new()
	flashlight.position = Vector3(0, -0.08, -0.15)
	flashlight.rotation_degrees.x = -4
	flashlight.light_color = Color(0.78, 0.86, 1.0)
	flashlight.light_energy = 2.2
	flashlight.spot_range = 13.0
	flashlight.spot_angle = 34.0
	flashlight.shadow_enabled = true
	camera.add_child(flashlight)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_move:
		rotate_y(-event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.25, 1.15)
		camera.rotation.x = pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	if not can_move or is_hidden:
		velocity = Vector3.ZERO
		return
	var input_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	) + joystick
	input_dir = input_dir.limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var running := (wants_run or Input.is_action_pressed("run")) and stamina > 0.0 and input_dir.length() > 0.1
	var speed := run_speed if running else walk_speed
	if wants_crouch:
		speed *= 0.58
	if running:
		stamina = maxf(0.0, stamina - 24.0 * delta)
	else:
		stamina = minf(100.0, stamina + 14.0 * delta)
	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 5.0 * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if running and direction.length() > 0.1:
		get_tree().call_group("stalker", "hear_noise", global_position, 8.0)
	if Input.is_action_just_pressed("flashlight"):
		toggle_flashlight()

func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	flashlight.visible = flashlight_on

func add_item(item_id: String) -> void:
	if not inventory.has(item_id):
		inventory.append(item_id)

func has_item(item_id: String) -> bool:
	return inventory.has(item_id)

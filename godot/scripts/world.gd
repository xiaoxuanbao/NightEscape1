extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const STALKER_SCRIPT = preload("res://scripts/stalker.gd")
var player: EscapePlayer
var stalker: Stalker
var status_label: Label
var inventory_label: Label
var message_label: Label
var elapsed := 0.0
var caught_count := 0
var fuse_count := 0
var key_found := false
var pliers_found := false
var power_on := false
var door_open := false
var pickups: Array[Dictionary] = []
var interactables: Array[Dictionary] = []
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var look_touch := -1
var move_touch := -1
var last_look := Vector2.ZERO

func _ready() -> void:
	_setup_input()
	_build_environment()
	_build_level()
	_spawn_player()
	_spawn_stalker()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not OS.has_feature("mobile") else Input.MOUSE_MODE_VISIBLE

func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_forward", KEY_UP)
	_add_key("move_back", KEY_S)
	_add_key("move_back", KEY_DOWN)
	_add_key("move_left", KEY_A)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D)
	_add_key("move_right", KEY_RIGHT)
	_add_key("run", KEY_SHIFT)
	_add_key("flashlight", KEY_F)
	_add_key("interact", KEY_E)
	_add_key("hide", KEY_C)

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func _setup_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.13, 0.16, 0.19)
	e.ambient_light_energy = 0.22
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.035, 0.045, 0.055)
	e.fog_density = 0.035
	env.environment = e
	add_child(env)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, -25, 0)
	moon.light_color = Color(0.42, 0.5, 0.62)
	moon.light_energy = 0.18
	moon.shadow_enabled = true
	add_child(moon)

func _build_environment() -> void:
	_setup_environment()

func _material(color: Color, roughness := 0.9, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, collision := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		add_child(body)
	return instance

func _build_level() -> void:
	var floor_mat := _material(Color(0.19, 0.17, 0.15))
	var wall_mat := _material(Color(0.105, 0.115, 0.12))
	var ceiling_mat := _material(Color(0.055, 0.062, 0.068))
	var trim_mat := _material(Color(0.24, 0.19, 0.15))
	_box(self, Vector3(0, -0.18, 0), Vector3(34, 0.35, 26), floor_mat)
	_box(self, Vector3(0, 3.2, 0), Vector3(34, 0.25, 26), ceiling_mat, false)
	# Perimeter walls
	_box(self, Vector3(0, 1.5, -13), Vector3(34, 3, 0.35), wall_mat)
	_box(self, Vector3(0, 1.5, 13), Vector3(34, 3, 0.35), wall_mat)
	_box(self, Vector3(-17, 1.5, 0), Vector3(0.35, 3, 26), wall_mat)
	_box(self, Vector3(17, 1.5, 0), Vector3(0.35, 3, 26), wall_mat)
	# Internal walls with deliberate openings connecting rooms.
	for spec in [
		[Vector3(-5,1.5,-7),Vector3(0.3,3,11)],
		[Vector3(5,1.5,7),Vector3(0.3,3,11)],
		[Vector3(0,1.5,-3),Vector3(10,3,0.3)],
		[Vector3(-10,1.5,4),Vector3(8,3,0.3)],
		[Vector3(10,1.5,-4),Vector3(8,3,0.3)],
		[Vector3(0,1.5,10),Vector3(10,3,0.3)]
	]:
		_box(self, spec[0], spec[1], wall_mat)
	# Room dressing: old furniture, shelves, mattresses, cabinets.
	for p in [Vector3(-12,0.7,-8),Vector3(11,0.7,-9),Vector3(-12,0.7,8),Vector3(12,0.7,8)]:
		_box(self,p,Vector3(2.4,1.4,1.1),trim_mat)
		_box(self,p+Vector3(0,0.78,0),Vector3(2.5,0.16,1.2),_material(Color(0.28,0.25,0.22)))
	for p in [Vector3(-10,1.2,-10),Vector3(9,1.2,10),Vector3(13,1.2,-8)]:
		_box(self,p,Vector3(0.7,2.4,0.7),_material(Color(0.16,0.12,0.1)))
	# Ceiling lamps with weak pools of warm light.
	for p in [Vector3(-11,2.8,-8),Vector3(0,2.8,-8),Vector3(11,2.8,-8),Vector3(-11,2.8,7),Vector3(0,2.8,7),Vector3(11,2.8,7)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(1.0,0.69,0.42)
		lamp.light_energy = 0.38
		lamp.omni_range = 5.2
		lamp.shadow_enabled = true
		add_child(lamp)
		var bulb := _box(self,p,Vector3(0.18,0.06,0.18),_material(Color(0.55,0.37,0.19),0.4),false)
	# Door frame and locked front exit.
	_box(self,Vector3(0,1.35,12.7),Vector3(2.0,2.7,0.18),trim_mat,false)
	_add_pickup("basement_key", "储藏室钥匙", Vector3(-13,0.45,-8), Color(0.8,0.62,0.22))
	_add_pickup("fuse_a", "保险丝 A", Vector3(12,0.35,-9), Color(0.55,0.8,0.95))
	_add_pickup("fuse_b", "保险丝 B", Vector3(13,0.35,8), Color(0.55,0.8,0.95))
	_add_pickup("pliers", "钳子", Vector3(-13,0.35,8), Color(0.8,0.38,0.16))
	_add_pickup("medkit", "急救包", Vector3(1,0.35,-10), Color(0.85,0.1,0.12))
	_add_interactable("storage_door", "储藏室门", Vector3(0,1.1,0))
	_add_interactable("breaker", "地下室电闸", Vector3(0,1.0,11))
	_add_interactable("exit", "正门", Vector3(0,1.0,12.0))

func _add_pickup(id: String, label: String, pos: Vector3, color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	root.set_meta("item_id", id)
	root.set_meta("label", label)
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	mesh.mesh = sphere
	mesh.material_override = _material(color,0.25,0.45)
	root.add_child(mesh)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 0.45
	glow.omni_range = 2.2
	root.add_child(glow)
	add_child(root)
	pickups.append({"node":root,"id":id,"label":label})

func _add_interactable(id: String, label: String, pos: Vector3) -> void:
	interactables.append({"id":id,"label":label,"position":pos})

func _spawn_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	player.position = Vector3(-14,0.1,-11)
	add_child(player)

func _spawn_stalker() -> void:
	stalker = STALKER_SCRIPT.new()
	stalker.name = "TheWatcher"
	stalker.position = Vector3(0,0.1,0)
	stalker.player = player
	stalker.waypoints = [Vector3(0,0.1,-8),Vector3(13,0.1,-8),Vector3(13,0.1,8),Vector3(-12,0.1,8)]
	add_child(stalker)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18,18)
	panel.custom_minimum_size = Vector2(340,72)
	var box := VBoxContainer.new()
	panel.add_child(box)
	status_label = Label.new()
	status_label.text = "第一夜  ·  找到储藏室钥匙"
	status_label.add_theme_font_size_override("font_size",20)
	box.add_child(status_label)
	inventory_label = Label.new()
	inventory_label.text = "背包：空"
	box.add_child(inventory_label)
	layer.add_child(panel)
	message_label = Label.new()
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.anchor_top = 0.82
	message_label.anchor_bottom = 0.82
	message_label.position = Vector2(-230,0)
	message_label.custom_minimum_size = Vector2(460,45)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size",22)
	layer.add_child(message_label)
	var help := Label.new()
	help.text = "WASD 移动 · Shift 奔跑 · E 交互 · F 手电筒"
	help.anchor_left = 0.5
	help.anchor_right = 0.5
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(-250,-42)
	help.size = Vector2(500,30)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(help)

func _process(delta: float) -> void:
	elapsed += delta
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("hide"):
		_toggle_hide()
	_update_hud()
	if message_label.text != "":
		message_label.modulate.a = maxf(0.0,message_label.modulate.a-delta*0.35)
		if message_label.modulate.a <= 0.01:
			message_label.text = ""

func _update_hud() -> void:
	var task := "找到储藏室钥匙"
	if key_found and fuse_count < 2:
		task = "搜集两块保险丝和钳子"
	elif key_found and fuse_count == 2 and not power_on:
		task = "前往地下室启动电闸"
	elif power_on:
		task = "正门已解锁，逃出老宅"
	status_label.text = "第一夜  ·  " + task
	var names: Array[String] = []
	for p in pickups:
		if p.get("taken",false):
			names.append(p.label)
	inventory_label.text = "背包：" + ("、".join(names) if names.size()>0 else "空") + "   |   " + str(int(elapsed)) + " 秒"

func _show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0

func _interact() -> void:
	var nearest: Dictionary = {}
	var nearest_d := 2.4
	for pickup in pickups:
		if not pickup.get("taken", false):
			var d: float = player.global_position.distance_to(pickup.node.global_position)
			if d < nearest_d:
				nearest_d = d
				nearest = pickup
	if not nearest.is_empty():
		var item_id: String = nearest.id
		nearest.node.queue_free()
		nearest["taken"] = true
		if item_id == "basement_key":
			key_found = true
			_show_message("获得储藏室钥匙")
		elif item_id == "fuse_a" or item_id == "fuse_b":
			fuse_count += 1
			_show_message("获得保险丝（%d/2）" % fuse_count)
		elif item_id == "pliers":
			pliers_found = true
			_show_message("获得钳子")
		elif item_id == "medkit":
			_show_message("找到急救包，生命恢复")
		return
	for obj in interactables:
		if player.global_position.distance_to(obj.position) < 2.5:
			if obj.id == "storage_door":
				if key_found:
					_show_message("储藏室门锁已经打开（场景通道待完善）")
				else:
					_show_message("门锁着，需要储藏室钥匙")
			elif obj.id == "breaker":
				if not pliers_found:
					_show_message("电闸被铁丝缠住，需要钳子")
				elif fuse_count < 2:
					_show_message("电闸还缺少保险丝")
				else:
					power_on = true
					_show_message("电闸启动！正门解锁")
			elif obj.id == "exit":
				if power_on:
					_show_message("你冲出老宅，成功逃脱！")
					player.can_move = false
				else:
					_show_message("正门没有电，先启动地下室电闸")
			return
	_show_message("附近没有可交互的物品")

func _toggle_hide() -> void:
	player.is_hidden = not player.is_hidden
	_show_message("你躲进了阴影" if player.is_hidden else "你离开了藏身处")

func player_caught() -> void:
	caught_count += 1
	player.global_position = Vector3(-14,0.1,-11)
	player.is_hidden = false
	_show_message("看守抓住了你！你侥幸挣脱，快躲起来。")
	if caught_count >= 3:
		player.can_move = false
		_show_message("你被看守拖进黑暗……游戏结束。")

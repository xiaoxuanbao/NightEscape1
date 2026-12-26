extends Node3D

const InventorySystemScript = preload("res://scripts/systems/inventory_system.gd")
const SurvivalSystemScript = preload("res://scripts/systems/survival_system.gd")

const WORLD_SIZE := 64
const CHUNK_SIZE := 16
const MAX_HEIGHT := 14
const REACH := 5.5
const BLOCKS := {
	1: {"name":"草方块","color":Color(0.30,0.56,0.24),"icon":"草"},
	2: {"name":"泥土","color":Color(0.43,0.29,0.18),"icon":"土"},
	3: {"name":"石头","color":Color(0.48,0.51,0.54),"icon":"石"},
	4: {"name":"原木","color":Color(0.48,0.31,0.16),"icon":"木"},
	5: {"name":"树叶","color":Color(0.17,0.40,0.18),"icon":"叶"},
	6: {"name":"沙子","color":Color(0.78,0.70,0.48),"icon":"沙"},
	7: {"name":"木板","color":Color(0.66,0.46,0.25),"icon":"板"},
	8: {"name":"煤矿石","color":Color(0.16,0.17,0.19),"icon":"煤"},
	9: {"name":"铁矿石","color":Color(0.69,0.48,0.34),"icon":"铁"},
	10: {"name":"钻石矿石","color":Color(0.20,0.83,0.82),"icon":"钻"},
	11: {"name":"浆果灌木","color":Color(0.35,0.62,0.28),"icon":"灌"},
	12: {"name":"星球浆果","color":Color(0.78,0.22,0.42),"icon":"果"},
	13: {"name":"远古遗迹砖","color":Color(0.43,0.39,0.34),"icon":"遗"},
	14: {"name":"异星水晶","color":Color(0.18,0.88,0.92),"icon":"晶"},
	15: {"name":"铜矿石","color":Color(0.72,0.39,0.19),"icon":"铜"},
	16: {"name":"冰晶方块","color":Color(0.68,0.88,0.98),"icon":"冰"},
	17: {"name":"火山岩","color":Color(0.22,0.19,0.20),"icon":"岩"}
}
const HOTBAR := [1,2,3,4,7,6]
var blocks: Dictionary = {}
var inventory_system
var survival_system
var selected_slot := 0
var player: CharacterBody3D
var camera: Camera3D
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var chunk_root: Node3D
var chunk_nodes: Dictionary = {}
var hud: CanvasLayer
var info_label: Label
var inventory_label: Label
var message_label: Label
var stick_vector := Vector2.ZERO
var stick_pointer := -1
var look_pointer := -1
var last_touch := Vector2.ZERO
var jump_requested := false
var day_clock := 0.22
var elapsed := 0.0
var is_paused := false
var save_timer := 0.0
var hud_timer := 0.0
var game_started := false
var rocket_in_flight := false
var rocket_node: Node3D
var rocket_pad: Node3D
var tech_panel: Panel
var rocket_engine_built := false
var fuel_cell_built := false
var alien_mobs: Array[Node3D] = []
var alien_attack_cooldowns: Dictionary = {}
var alien_spawn_timer := 8.0
var oxygen_stations: Array[Node3D] = []
var solar_panels: Array[Node3D] = []
var battery_banks: Array[Node3D] = []
var base_energy := 0.0

var current_planet := 0
var planet_panel: Panel
var suit_panel: Panel
var oxygen_level := 100.0
var suit_equipped := false
var oxygen_tank := false
var oxygen_hud: Label
var planet_defs := [
	{"name":"地球","gravity":22.0,"sky":Color(0.16,0.36,0.66),"grass":Color(0.30,0.56,0.24),"stone":Color(0.48,0.51,0.54),"height":1.0,"day":420.0},
	{"name":"月球","gravity":3.6,"sky":Color(0.025,0.03,0.07),"grass":Color(0.48,0.48,0.50),"stone":Color(0.34,0.35,0.39),"height":0.65,"day":300.0},
	{"name":"火星","gravity":8.2,"sky":Color(0.30,0.10,0.07),"grass":Color(0.65,0.25,0.12),"stone":Color(0.48,0.25,0.20),"height":1.35,"day":380.0},
	{"name":"金星","gravity":8.9,"sky":Color(0.55,0.30,0.10),"grass":Color(0.72,0.48,0.20),"stone":Color(0.56,0.37,0.22),"height":1.1,"day":520.0},
	{"name":"冰封星","gravity":11.0,"sky":Color(0.10,0.28,0.42),"grass":Color(0.65,0.82,0.88),"stone":Color(0.38,0.55,0.66),"height":1.5,"day":460.0},
	{"name":"异星丛林","gravity":15.0,"sky":Color(0.12,0.30,0.22),"grass":Color(0.20,0.58,0.35),"stone":Color(0.38,0.32,0.50),"height":1.8,"day":340.0}
]

func _ready() -> void:
	_setup_input()
	inventory_system = InventorySystemScript.new()
	inventory_system.name = "InventorySystem"
	add_child(inventory_system)
	survival_system = SurvivalSystemScript.new()
	survival_system.name = "SurvivalSystem"
	add_child(survival_system)
	_create_player()
	if not _load_world():
		_generate_world()
	_build_environment()
	_build_hud()
	_rebuild_world_mesh()
	game_started = true
	_update_hud()

func _setup_input() -> void:
	for action in ["move_forward","move_back","move_left","move_right","jump","run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_add_key("move_forward", KEY_W)
	_add_key("move_forward", KEY_UP)
	_add_key("move_back", KEY_S)
	_add_key("move_back", KEY_DOWN)
	_add_key("move_left", KEY_A)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D)
	_add_key("move_right", KEY_RIGHT)
	_add_key("jump", KEY_SPACE)
	_add_key("run", KEY_SHIFT)

func _add_key(action: String, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	InputMap.action_add_event(action, event)

func _build_environment() -> void:
	if is_instance_valid(world_environment):
		world_environment.queue_free()
	if is_instance_valid(sun):
		sun.queue_free()
	world_environment = WorldEnvironment.new()
	var environment_node := world_environment
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = planet_defs[current_planet]["sky"]
	sky_material.sky_horizon_color = planet_defs[current_planet]["sky"].lightened(0.35)
	sky_material.ground_bottom_color = Color(0.12,0.15,0.12)
	sky_material.ground_horizon_color = Color(0.48,0.55,0.43)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	add_child(environment_node)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-35,0)
	sun.light_energy = 1.15
	# 移动端关闭实时方向光阴影，降低 GPU 开销
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(32, 10, 32)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	player.add_child(collision)
	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.fov = 78.0
	camera.far = 100.0
	camera.current = true
	player.add_child(camera)
	add_child(player)

func _generate_world() -> void:
	blocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	rng.seed = 20261226 + current_planet * 9187
	for x in range(WORLD_SIZE):
		for z in range(WORLD_SIZE):
			var h := _terrain_height(x,z)
			for y in range(h+1):
				var block_id := 3
				if y == h:
					if current_planet == 4:
						block_id = 16
					elif current_planet == 3:
						block_id = 17
					else:
						block_id = 6 if h <= 3 else 1
				elif y >= h-3:
					block_id = 6 if h <= 3 else 2
				elif y <= h-2:
					var ore_roll := rng.randf()
					if y <= 2 and ore_roll < 0.006:
						block_id = 10
					elif ore_roll < 0.018:
						block_id = 14
					elif ore_roll < 0.035:
						block_id = 9
					elif ore_roll < 0.055:
						block_id = 15
					elif ore_roll < 0.11:
						block_id = 8
				blocks[Vector3i(x,y,z)] = block_id
			if rng.randf() > 0.982 and h > 4 and Vector2(x-32,z-32).length() > 5:
				_make_tree(Vector3i(x,h+1,z),rng)
			elif rng.randf() > 0.988 and h > 3:
				var bush_pos := Vector3i(x,h+1,z)
				if not blocks.has(bush_pos):
					blocks[bush_pos] = 11
	# 地下随机挖出洞室，并用短隧道连接，形成可探索的矿洞空间
	for cave_index in range(42):
		var cx := rng.randi_range(3,WORLD_SIZE-4)
		var cz := rng.randi_range(3,WORLD_SIZE-4)
		var cy := rng.randi_range(1,3)
		var radius := rng.randf_range(1.8,3.2)
		for step in range(7):
			var center := Vector3i(cx+step-3,cy+rng.randi_range(-1,1),cz+rng.randi_range(-1,1))
			for ox in range(-4,5):
				for oy in range(-3,4):
					for oz in range(-4,5):
						var cave_pos := center+Vector3i(ox,oy,oz)
						if Vector3(ox,oy,oz).length() <= radius and cave_pos.y >= 1 and cave_pos.y < _terrain_height(cave_pos.x,cave_pos.z)-1:
							if blocks.get(cave_pos,0) == 3:
								blocks.erase(cave_pos)
	# 每个星球生成数座可进入的远古遗迹，作为探索和稀有材料来源
	for ruin_index in range(8):
		var ruin_x := rng.randi_range(8,WORLD_SIZE-9)
		var ruin_z := rng.randi_range(8,WORLD_SIZE-9)
		if Vector2(ruin_x-32,ruin_z-32).length() > 12:
			_make_ruin(Vector3i(ruin_x,_terrain_height(ruin_x,ruin_z)+1,ruin_z))
	player.position = Vector3(32,_terrain_height(32,32)+2,32)

func _terrain_height(x: int,z: int) -> int:
	var scale: float = planet_defs[current_planet]["height"]
	var wave := (sin(float(x)*0.22)*1.5 + cos(float(z)*0.19)*1.35 + sin(float(x+z)*0.11)*1.0) * scale
	return clampi(5+int(round(wave)),3,11)

func _make_tree(base: Vector3i,rng: RandomNumberGenerator) -> void:
	var trunk_height := rng.randi_range(3,5)
	for y in range(trunk_height):
		blocks[base+Vector3i(0,y,0)] = 4
	for x in range(-2,3):
		for z in range(-2,3):
			for y in range(trunk_height-1,trunk_height+3):
				if abs(x)+abs(z)+int(y==trunk_height+2) <= 4 and rng.randf() > 0.08:
					var p := base+Vector3i(x,y,z)
					if not blocks.has(p):
						blocks[p] = 5

func _make_ruin(origin: Vector3i) -> void:
	for x in range(7):
		for z in range(7):
			blocks[origin+Vector3i(x,0,z)] = 13
			for y in range(1,4):
				if x == 0 or x == 6 or z == 0 or z == 6:
					if not (x == 3 and z == 0 and y <= 2):
						blocks[origin+Vector3i(x,y,z)] = 13
	for y in range(1,4):
		blocks[origin+Vector3i(0,y,0)] = 13
		blocks[origin+Vector3i(6,y,0)] = 13
		blocks[origin+Vector3i(0,y,6)] = 13
		blocks[origin+Vector3i(6,y,6)] = 13
	blocks[origin+Vector3i(3,1,3)] = 13
	blocks[origin+Vector3i(3,2,3)] = 14
	blocks[origin+Vector3i(3,3,3)] = 14

func _block_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	return material

func _rebuild_world_mesh() -> void:
	if is_instance_valid(chunk_root):
		chunk_root.queue_free()
	chunk_root = Node3D.new()
	chunk_root.name = "ChunkWorld"
	chunk_nodes.clear()
	add_child(chunk_root)

	var chunk_vertices: Dictionary = {}
	var chunk_normals: Dictionary = {}
	var chunk_colors: Dictionary = {}
	var faces := [
		{"n":Vector3i(0,1,0),"v":[Vector3(0,1,0),Vector3(1,1,0),Vector3(1,1,1),Vector3(0,1,0),Vector3(1,1,1),Vector3(0,1,1)],"shade":1.0},
		{"n":Vector3i(0,-1,0),"v":[Vector3(0,0,1),Vector3(1,0,1),Vector3(1,0,0),Vector3(0,0,1),Vector3(1,0,0),Vector3(0,0,0)],"shade":0.55},
		{"n":Vector3i(0,0,1),"v":[Vector3(0,0,1),Vector3(1,0,1),Vector3(1,1,1),Vector3(0,0,1),Vector3(1,1,1),Vector3(0,1,1)],"shade":0.82},
		{"n":Vector3i(0,0,-1),"v":[Vector3(1,0,0),Vector3(0,0,0),Vector3(0,1,0),Vector3(1,0,0),Vector3(0,1,0),Vector3(1,1,0)],"shade":0.68},
		{"n":Vector3i(1,0,0),"v":[Vector3(1,0,1),Vector3(1,0,0),Vector3(1,1,0),Vector3(1,0,1),Vector3(1,1,0),Vector3(1,1,1)],"shade":0.76},
		{"n":Vector3i(-1,0,0),"v":[Vector3(0,0,0),Vector3(0,0,1),Vector3(0,1,1),Vector3(0,0,0),Vector3(0,1,1),Vector3(0,1,0)],"shade":0.72}
	]

	for block_position in blocks:
		var block_id: int = blocks[block_position]
		var key := Vector2i(floori(float(block_position.x) / CHUNK_SIZE), floori(float(block_position.z) / CHUNK_SIZE))
		if not chunk_vertices.has(key):
			chunk_vertices[key] = []
			chunk_normals[key] = []
			chunk_colors[key] = []
		var verts: Array = chunk_vertices[key]
		var norms: Array = chunk_normals[key]
		var cols: Array = chunk_colors[key]
		var base_color: Color = _planet_block_color(block_id)
		for face in faces:
			if blocks.has(block_position + face["n"]):
				continue
			for vertex in face["v"]:
				verts.append(Vector3(block_position) + vertex)
				norms.append(Vector3(face["n"]))
				var shade: float = face["shade"]
				cols.append(Color(base_color.r * shade, base_color.g * shade, base_color.b * shade))
		chunk_vertices[key] = verts
		chunk_normals[key] = norms
		chunk_colors[key] = cols

	for key in chunk_vertices:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		for vertex in chunk_vertices[key]:
			vertices.append(vertex)
		for normal in chunk_normals[key]:
			normals.append(normal)
		for color in chunk_colors[key]:
			colors.append(color)
		if vertices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var chunk := Node3D.new()
		chunk.name = "Chunk_%d_%d" % [key.x, key.y]
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.material_override = _block_material()
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(mesh_instance)
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(vertices)
		collision.shape = shape
		body.add_child(collision)
		chunk.add_child(body)
		chunk_root.add_child(chunk)
		chunk_nodes[key] = chunk

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	hud.add_child(root)
	info_label = Label.new()
	info_label.position = Vector2(18,14)
	info_label.add_theme_font_size_override("font_size",20)
	info_label.add_theme_color_override("font_color",Color.WHITE)
	root.add_child(info_label)
	inventory_label = Label.new()
	inventory_label.position = Vector2(18,45)
	inventory_label.add_theme_font_size_override("font_size",15)
	inventory_label.add_theme_color_override("font_color",Color.WHITE)
	root.add_child(inventory_label)
	message_label = Label.new()
	message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	message_label.position = Vector2(-180,76)
	message_label.size = Vector2(360,40)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size",18)
	root.add_child(message_label)
	var stick := Panel.new()
	stick.name = "TouchStick"
	stick.position = Vector2(22,-170)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick.size = Vector2(142,142)
	stick.modulate = Color(1,1,1,0.28)
	root.add_child(stick)
	var stick_label := Label.new()
	stick_label.text = "移动"
	stick_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stick.add_child(stick_label)
	_add_button(root,"跳跃",Vector2(-88,-180),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_jump"))
	_add_button(root,"挖掘",Vector2(-170,-260),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_mine"))
	_add_button(root,"放置",Vector2(-88,-260),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_place"))
	_add_button(root,"合成",Vector2(-252,-180),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_craft"))
	_add_button(root,"进食",Vector2(-252,-260),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_eat_berries"))
	_add_button(root,"攻击",Vector2(-170,-180),Vector2(72,66),Control.PRESET_BOTTOM_RIGHT,Callable(self,"_attack_alien"))
	_add_button(root,"星际火箭",Vector2(-105,70),Vector2(100,48),Control.PRESET_TOP_RIGHT,Callable(self,"_open_planet_panel"))
	_add_button(root,"宇航装备",Vector2(-210,70),Vector2(100,48),Control.PRESET_TOP_RIGHT,Callable(self,"_open_suit_panel"))
	_add_button(root,"科技制造",Vector2(-315,70),Vector2(100,48),Control.PRESET_TOP_RIGHT,Callable(self,"_open_tech_panel"))
	oxygen_hud = Label.new()
	oxygen_hud.position = Vector2(18,72)
	oxygen_hud.add_theme_font_size_override("font_size",16)
	oxygen_hud.add_theme_color_override("font_color",Color(0.55,0.9,1.0))
	root.add_child(oxygen_hud)
	_add_button(root,"暂停",Vector2(-18,14),Vector2(70,48),Control.PRESET_TOP_RIGHT,Callable(self,"_toggle_pause"))
	var hotbar := HBoxContainer.new()
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.position = Vector2(-190,-70)
	hotbar.size = Vector2(380,58)
	hotbar.add_theme_constant_override("separation",5)
	root.add_child(hotbar)
	for i in range(HOTBAR.size()):
		var id: int = HOTBAR[i]
		var button := Button.new()
		button.text = str(i+1)+"\n"+BLOCKS[id]["icon"]
		button.custom_minimum_size = Vector2(56,54)
		button.pressed.connect(_select_slot.bind(i))
		hotbar.add_child(button)
	_add_button(root,"继续",Vector2(-110,-80),Vector2(100,52),Control.PRESET_CENTER,Callable(self,"_resume"))
	_add_button(root,"保存并返回",Vector2(-110,-20),Vector2(140,48),Control.PRESET_CENTER,Callable(self,"_save_world"))
	for child in root.get_children():
		if child is Button and child.text in ["继续","保存并返回"]:
			child.visible = false

func _add_button(parent: Control,text: String,offset: Vector2,size: Vector2,preset: Control.LayoutPreset,callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = size
	button.size = size
	button.set_anchors_preset(preset)
	button.position = offset
	button.add_theme_font_size_override("font_size",16)
	button.pressed.connect(callback)
	parent.add_child(button)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if p.x < 190 and p.y > get_viewport().get_visible_rect().size.y-190:
				stick_pointer = event.index
				_update_stick(p)
			else:
				look_pointer = event.index
				last_touch = p
		else:
			if event.index == stick_pointer:
				stick_pointer = -1
				stick_vector = Vector2.ZERO
			if event.index == look_pointer:
				look_pointer = -1
	elif event is InputEventScreenDrag:
		if event.index == stick_pointer:
			_update_stick(event.position)
		elif event.index == look_pointer and not is_paused:
			_apply_look(event.position-last_touch)
			last_touch = event.position
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not is_paused:
		_apply_look(event.relative)

func _update_stick(position: Vector2) -> void:
	var center := Vector2(93,get_viewport().get_visible_rect().size.y-99)
	stick_vector = ((position-center)/54.0).limit_length(1.0)

func _apply_look(delta: Vector2) -> void:
	if player == null:
		return
	player.rotate_y(-delta.x*0.004)
	camera.rotation.x = clampf(camera.rotation.x-delta.y*0.003,-1.35,1.25)

func _physics_process(delta: float) -> void:
	if player == null or is_paused:
		return
	var keyboard := Vector2(Input.get_action_strength("move_right")-Input.get_action_strength("move_left"),Input.get_action_strength("move_back")-Input.get_action_strength("move_forward"))
	var input_dir := (keyboard+stick_vector).limit_length(1.0)
	var direction := (player.transform.basis*Vector3(input_dir.x,0,input_dir.y)).normalized()
	var gravity: float = planet_defs[current_planet]["gravity"]
	var speed := 6.2 if Input.is_action_pressed("run") else 4.5
	player.velocity.x = direction.x*speed
	player.velocity.z = direction.z*speed
	if not player.is_on_floor():
		player.velocity.y -= gravity*delta
	else:
		player.velocity.y = 0.0
		if jump_requested or Input.is_action_just_pressed("jump"):
			player.velocity.y = 7.5
	jump_requested = false
	player.move_and_slide()
	var breathable := current_planet == 0 or (suit_equipped and oxygen_tank) or _near_oxygen_station()
	survival_system.tick(delta, breathable)
	oxygen_level = survival_system.oxygen
	if survival_system.health <= 0.0:
		_survival_death()

func _process(delta: float) -> void:
	if is_paused:
		return
	elapsed += delta
	_tick_alien_mobs(delta)
	_tick_solar_power(delta)
	day_clock = fposmod(day_clock+delta/float(planet_defs[current_planet]["day"]),1.0)
	sun.rotation_degrees.x = -90.0+day_clock*360.0
	sun.light_energy = 0.12+maxf(0.0,sin(day_clock*TAU))*1.2
	save_timer += delta
	if save_timer >= 30.0:
		save_timer = 0.0
		_save_world()
	hud_timer += delta
	if hud_timer >= 0.25:
		hud_timer = 0.0
		_update_hud()

func _update_hud() -> void:
	var phase := "白天" if sun.light_energy > 0.65 else "夜晚"
	info_label.text = "%s  |  %s  |  生命 %s  |  饥饿 %s" % [planet_defs[current_planet]["name"],phase,_bar(survival_system.health),_bar(survival_system.hunger)]
	oxygen_hud.text = "氧气 %d%%  | 宇航服：%s" % [int(survival_system.oxygen), "完整" if suit_equipped and oxygen_tank else "未完整"]
	var pieces: Array[String] = []
	for id in HOTBAR:
		pieces.append("%s:%d" % [BLOCKS[id]["icon"],inventory_system.count(id)])
	pieces.append("煤:%d" % inventory_system.count(8))
	pieces.append("铁:%d" % inventory_system.count(9))
	pieces.append("钻:%d" % inventory_system.count(10))
	pieces.append("果:%d" % inventory_system.count(12))
	pieces.append("铜:%d" % inventory_system.count(15))
	pieces.append("晶:%d" % inventory_system.count(14))
	pieces.append("合金:%d" % inventory_system.count(18))
	pieces.append("电路:%d" % inventory_system.count(19))
	pieces.append("外星核心:%d" % inventory_system.count(22))
	pieces.append("生物纤维:%d" % inventory_system.count(23))
	pieces.append("供氧站:%d" % inventory_system.count(24))
	pieces.append("太阳能板:%d" % inventory_system.count(25))
	pieces.append("储能电池:%d" % inventory_system.count(26))
	pieces.append("基地电量:%d/%d" % [int(base_energy),int(_energy_capacity())])
	inventory_label.text = "背包  "+ "   ".join(pieces)



func _bar(value: float) -> String:
	var filled := clampi(int(round(value / 4.0)), 0, 5)
	return "■".repeat(filled) + "□".repeat(5-filled)

func _survival_death() -> void:
	survival_system.health = 20.0
	survival_system.hunger = 12.0
	survival_system.oxygen = 100.0
	oxygen_level = 100.0
	player.velocity = Vector3.ZERO
	player.position = Vector3(32, _terrain_height(32,32)+3, 32)
	_show_message("你已倒下，返回本星球安全区域")
	_save_world()

func _planet_block_color(id: int) -> Color:
	var base: Color = BLOCKS[id]["color"]
	if id == 1 or id == 6:
		return planet_defs[current_planet]["grass"]
	if id == 3 or id == 8 or id == 9 or id == 10 or id == 15:
		return planet_defs[current_planet]["stone"]
	return base


func _open_suit_panel() -> void:
	if is_instance_valid(suit_panel):
		suit_panel.queue_free()
	suit_panel = Panel.new()
	suit_panel.set_anchors_preset(Control.PRESET_CENTER)
	suit_panel.position = Vector2(-160,-170)
	suit_panel.size = Vector2(320,340)
	hud.add_child(suit_panel)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation",8)
	suit_panel.add_child(layout)
	var title := Label.new()
	title.text = "宇航装备工作台"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)
	var status := Label.new()
	status.text = "宇航服："+("已制作" if suit_equipped else "未制作")+"\n氧气罐："+("已安装" if oxygen_tank else "未安装")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(status)
	var recipe := Label.new()
	recipe.text = "宇航服：铁矿石8 + 钻石2\n氧气罐：铁矿石5 + 煤炭3"
	recipe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(recipe)
	var a := Button.new()
	a.text = "制作宇航服"
	a.pressed.connect(_craft_spacesuit)
	layout.add_child(a)
	var b := Button.new()
	b.text = "制作氧气罐"
	b.pressed.connect(_craft_oxygen_tank)
	layout.add_child(b)
	var close := Button.new()
	close.text = "关闭"
	close.pressed.connect(func(): suit_panel.queue_free())
	layout.add_child(close)

func _craft_spacesuit() -> void:
	if suit_equipped:
		_show_message("已经拥有宇航服")
	elif inventory_system.count(9) >= 8 and inventory_system.count(10) >= 2:
		inventory_system.consume({9:8,10:2})
		suit_equipped = true
		_show_message("宇航服制作完成")
	else:
		_show_message("材料不足：铁矿石8、钻石2")

func _craft_oxygen_tank() -> void:
	if oxygen_tank:
		_show_message("氧气罐已经安装")
	elif inventory_system.count(9) >= 5 and inventory_system.count(8) >= 3:
		inventory_system.consume({9:5,8:3})
		oxygen_tank = true
		oxygen_level = 100.0
		_show_message("氧气罐安装完成")
	else:
		_show_message("材料不足：铁矿石5、煤炭3")

func _open_planet_panel() -> void:
	if is_instance_valid(planet_panel):
		planet_panel.queue_free()
	planet_panel = Panel.new()
	planet_panel.set_anchors_preset(Control.PRESET_CENTER)
	planet_panel.position = Vector2(-155,-190)
	planet_panel.size = Vector2(310,380)
	hud.add_child(planet_panel)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation",7)
	planet_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "星际航行 · 选择目的地"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(heading)
	var note := Label.new()
	note.text = "火箭燃料：煤炭 ×3 + 铁锭 ×2"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(note)
	for i in range(planet_defs.size()):
		var b := Button.new()
		b.text = str(planet_defs[i]["name"])+"  | 重力 "+str(planet_defs[i]["gravity"])
		b.disabled = i == current_planet
		b.pressed.connect(_launch_to_planet.bind(i))
		layout.add_child(b)
	var close := Button.new()
	close.text = "关闭"
	close.pressed.connect(func(): planet_panel.queue_free())
	layout.add_child(close)

func _launch_to_planet(destination: int) -> void:
	if destination == current_planet or rocket_in_flight:
		return
	if not rocket_engine_built or not fuel_cell_built:
		_show_message("火箭尚未完成：先制造火箭引擎和燃料电池")
		return
	inventory_system.consume({20:1,21:1})
	rocket_engine_built = false
	fuel_cell_built = false
	_save_planet_world()
	if is_instance_valid(planet_panel):
		planet_panel.queue_free()
	_start_rocket_launch(destination)

func _make_rocket_material(color: Color, metallic: float = 0.0, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.32
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 2.0
	return material

func _start_rocket_launch(destination: int) -> void:
	rocket_in_flight = true
	player.velocity = Vector3.ZERO
	var forward := -player.global_transform.basis.z.normalized()
	var launch_position := player.global_position + forward * 3.5
	launch_position.y = maxf(launch_position.y, float(_terrain_height(int(player.position.x), int(player.position.z))) + 1.0)
	rocket_pad = Node3D.new()
	rocket_pad.name = "RocketLaunchPad"
	rocket_pad.position = launch_position
	add_child(rocket_pad)
	var platform := MeshInstance3D.new()
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 2.7
	platform_mesh.bottom_radius = 2.9
	platform_mesh.height = 0.38
	platform.mesh = platform_mesh
	platform.position.y = -2.35
	platform.material_override = _make_rocket_material(Color(0.20,0.24,0.29),0.78)
	rocket_pad.add_child(platform)
	for tower_index in range(4):
		var angle := float(tower_index) * PI * 0.5
		var tower := MeshInstance3D.new()
		var tower_mesh := BoxMesh.new()
		tower_mesh.size = Vector3(0.22,4.8,0.22)
		tower.mesh = tower_mesh
		tower.position = Vector3(cos(angle)*1.75,0.0,sin(angle)*1.75)
		tower.material_override = _make_rocket_material(Color(0.36,0.40,0.45),0.72)
		rocket_pad.add_child(tower)
		var warning_light := OmniLight3D.new()
		warning_light.position = tower.position + Vector3(0,2.35,0)
		warning_light.light_color = Color(1.0,0.32,0.08)
		warning_light.light_energy = 1.1
		warning_light.omni_range = 3.0
		rocket_pad.add_child(warning_light)
	var gantry := MeshInstance3D.new()
	var gantry_mesh := BoxMesh.new()
	gantry_mesh.size = Vector3(3.8,0.2,0.2)
	gantry.mesh = gantry_mesh
	gantry.position = Vector3(0,1.2,-1.75)
	gantry.material_override = _make_rocket_material(Color(0.58,0.61,0.66),0.7)
	rocket_pad.add_child(gantry)

	rocket_node = Node3D.new()
	rocket_node.name = "PlayerRocket"
	rocket_node.position = launch_position
	add_child(rocket_node)

	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.48
	body_mesh.bottom_radius = 0.58
	body_mesh.height = 4.2
	body.mesh = body_mesh
	body.material_override = _make_rocket_material(Color(0.78,0.82,0.88),0.72)
	rocket_node.add_child(body)

	var nose := MeshInstance3D.new()
	var nose_mesh := CylinderMesh.new()
	nose_mesh.top_radius = 0.0
	nose_mesh.bottom_radius = 0.49
	nose_mesh.height = 1.35
	nose.mesh = nose_mesh
	nose.position.y = 2.72
	nose.material_override = _make_rocket_material(Color(0.82,0.18,0.12),0.35)
	rocket_node.add_child(nose)

	var window := MeshInstance3D.new()
	var window_mesh := SphereMesh.new()
	window_mesh.radius = 0.22
	window_mesh.height = 0.44
	window.mesh = window_mesh
	window.position = Vector3(0,0.85,0.49)
	window.material_override = _make_rocket_material(Color(0.12,0.68,0.95),0.65)
	rocket_node.add_child(window)

	for fin_index in range(4):
		var fin := MeshInstance3D.new()
		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(0.12,1.05,0.95)
		fin.mesh = fin_mesh
		fin.position = Vector3(0,-1.35,0.52)
		fin.rotation.y = float(fin_index) * PI * 0.5
		fin.material_override = _make_rocket_material(Color(0.72,0.16,0.12),0.45)
		rocket_node.add_child(fin)

	var flame := MeshInstance3D.new()
	flame.name = "EngineFlame"
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.12
	flame_mesh.bottom_radius = 0.42
	flame_mesh.height = 1.65
	flame.mesh = flame_mesh
	flame.position.y = -2.75
	flame.material_override = _make_rocket_material(Color(1.0,0.48,0.08),0.0,Color(1.0,0.25,0.025))
	rocket_node.add_child(flame)

	var engine_light := OmniLight3D.new()
	engine_light.position.y = -2.7
	engine_light.light_color = Color(1.0,0.42,0.12)
	engine_light.light_energy = 3.5
	engine_light.omni_range = 9.0
	rocket_node.add_child(engine_light)

	_show_message("点火成功！火箭正在升空……")
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(rocket_node,"position:y",rocket_node.position.y+55.0,4.5)
	await tween.finished
	if is_instance_valid(rocket_node):
		rocket_node.queue_free()
	rocket_node = null
	if is_instance_valid(rocket_pad):
		rocket_pad.queue_free()
	rocket_pad = null
	_finish_rocket_flight(destination)

func _finish_rocket_flight(destination: int) -> void:
	_clear_alien_mobs()
	current_planet = destination
	_build_environment()
	blocks.clear()
	if not _load_planet_world():
		_generate_world()
	_rebuild_world_mesh()
	day_clock = 0.22
	player.velocity = Vector3.ZERO
	rocket_in_flight = false
	_show_message("成功着陆："+str(planet_defs[current_planet]["name"]))
	_update_hud()

func _load_planet_world() -> bool:
	var path := "user://planets/planet_"+str(current_planet)+".json"
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary or not parsed.has("blocks"):
		return false
	blocks.clear()
	for row in parsed["blocks"]:
		blocks[Vector3i(int(row[0]),int(row[1]),int(row[2]))] = int(row[3])
	if parsed.has("player") and parsed["player"].size() >= 3:
		var p: Array = parsed["player"]
		player.position = Vector3(float(p[0]),float(p[1]),float(p[2]))
	_restore_oxygen_stations(parsed.get("oxygen_stations",[]))
	_restore_solar_panels(parsed.get("solar_panels",[]))
	_restore_battery_banks(parsed.get("battery_banks",[]))
	base_energy = float(parsed.get("base_energy",0.0))
	day_clock = float(parsed.get("day_clock",0.22))
	oxygen_level = float(parsed.get("oxygen",100.0))
	survival_system.load_data({"oxygen":oxygen_level,"health":float(parsed.get("health",20.0)),"hunger":float(parsed.get("hunger",20.0))})
	suit_equipped = bool(parsed.get("suit",false))
	oxygen_tank = bool(parsed.get("tank",false))
	return true

func _save_planet_world() -> void:
	var folder := "user://planets/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://planets"))
	var rows: Array = []
	for p in blocks:
		rows.append([p.x,p.y,p.z,blocks[p]])
	var panel_rows: Array = []
	for panel in solar_panels:
		if is_instance_valid(panel): panel_rows.append([panel.position.x,panel.position.y,panel.position.z])
	var station_rows: Array = []
	for station in oxygen_stations:
		if is_instance_valid(station): station_rows.append([station.position.x,station.position.y,station.position.z])
	var battery_rows: Array = []
	for bank in battery_banks:
		if is_instance_valid(bank): battery_rows.append([bank.position.x,bank.position.y,bank.position.z])
	var data := {"blocks":rows,"solar_panels":panel_rows,"oxygen_stations":station_rows,"battery_banks":battery_rows,"base_energy":base_energy,"inventory":inventory_system.to_data(),"player":[player.position.x,player.position.y,player.position.z],"day_clock":day_clock,"planet":current_planet,"oxygen":survival_system.oxygen,"health":survival_system.health,"hunger":survival_system.hunger,"suit":suit_equipped,"tank":oxygen_tank}
	var f := FileAccess.open(folder+"planet_"+str(current_planet)+".json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func _show_message(text: String) -> void:
	message_label.text = text
	get_tree().create_timer(1.7).timeout.connect(func(): if is_instance_valid(message_label): message_label.text = "")

func _jump() -> void:
	jump_requested = true

func _mine() -> void:
	var hit := _target_block()
	if hit.is_empty():
		_show_message("准星没有对准方块")
		return
	var p: Vector3i = hit["position"]
	var id: int = blocks[p]
	blocks.erase(p)
	if id == 11:
		inventory_system.add(12,2)
		_show_message("采集到星球浆果 ×2")
	else:
		inventory_system.add(id,1)
		_show_message("采集到 "+BLOCKS[id]["name"])
	_rebuild_world_mesh()

func _place() -> void:
	var hit := _target_block()
	if hit.is_empty():
		_show_message("先瞄准一个方块侧面")
		return
	var target: Vector3i = hit["position"]+hit["normal"]
	var id: int = HOTBAR[selected_slot]
	if inventory_system.count(id) <= 0:
		_show_message("背包里的"+BLOCKS[id]["name"]+"不够")
		return
	if target.distance_to(Vector3i(roundi(player.position.x),roundi(player.position.y),roundi(player.position.z))) < 2:
		_show_message("不能把方块放在自己身上")
		return
	blocks[target] = id
	inventory_system.consume({id:1})
	_rebuild_world_mesh()

func _target_block() -> Dictionary:
	var from := camera.global_position
	var to := from+(-camera.global_transform.basis.z)*REACH
	var query := PhysicsRayQueryParameters3D.create(from,to)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var pos: Vector3 = hit.position-hit.normal*0.015
	return {"position":Vector3i(floori(pos.x),floori(pos.y),floori(pos.z)),"normal":Vector3i(roundi(hit.normal.x),roundi(hit.normal.y),roundi(hit.normal.z))}

func _select_slot(index: int) -> void:
	selected_slot = index
	_show_message("选中 "+BLOCKS[HOTBAR[index]]["name"])

func _eat_berries() -> void:
	if inventory_system.count(12) <= 0:
		_show_message("没有星球浆果，寻找浆果灌木采集")
		return
	if survival_system.hunger >= 19.5:
		_show_message("暂时不饿，不需要进食")
		return
	inventory_system.consume({12:1})
	survival_system.eat(6.0)
	_show_message("食用星球浆果，饥饿值恢复")

func _craft() -> void:
	if inventory_system.count(4) >= 1:
		inventory_system.consume({4:1})
		inventory_system.add(7,4)
		_show_message("1 个原木合成 4 个木板")
	else:
		_show_message("需要先采集原木")

func _spawn_alien() -> void:
	if current_planet == 0 or alien_mobs.size() >= 4 or rocket_in_flight:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spawn_x := clampi(roundi(player.position.x) + rng.randi_range(-11,11),3,WORLD_SIZE-4)
	var spawn_z := clampi(roundi(player.position.z) + rng.randi_range(-11,11),3,WORLD_SIZE-4)
	if Vector2(spawn_x-player.position.x,spawn_z-player.position.z).length() < 6.0:
		spawn_x = clampi(spawn_x+8,3,WORLD_SIZE-4)
	var alien := Node3D.new()
	alien.name = "AlienStalker"
	alien.position = Vector3(spawn_x,_terrain_height(spawn_x,spawn_z)+1.0,spawn_z)
	add_child(alien)
	var skin := _make_rocket_material(Color(0.20,0.68,0.48),0.15,Color(0.04,0.22,0.10))
	var dark := _make_rocket_material(Color(0.07,0.16,0.14),0.05)
	var body := MeshInstance3D.new()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.48
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.position.y = 0.55
	body.material_override = skin
	alien.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.34
	head_mesh.height = 0.68
	head.mesh = head_mesh
	head.position = Vector3(0,1.22,-0.08)
	head.material_override = skin
	alien.add_child(head)
	for eye_side in [-1.0,1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.085
		eye_mesh.height = 0.13
		eye.mesh = eye_mesh
		eye.position = Vector3(eye_side*0.14,1.28,-0.36)
		eye.material_override = _make_rocket_material(Color(1.0,0.25,0.08),0.0,Color(1.0,0.08,0.015))
		alien.add_child(eye)
	for leg_side in [-1.0,1.0]:
		var leg := MeshInstance3D.new()
		var leg_mesh := CylinderMesh.new()
		leg_mesh.top_radius = 0.09
		leg_mesh.bottom_radius = 0.07
		leg_mesh.height = 0.62
		leg.mesh = leg_mesh
		leg.position = Vector3(leg_side*0.23,0.12,0.02)
		leg.rotation.z = leg_side*0.22
		leg.material_override = dark
		alien.add_child(leg)
	alien_mobs.append(alien)
	alien_attack_cooldowns[alien.get_instance_id()] = 0.0
	_show_message("警告：附近发现异星掠食者！")

func _tick_alien_mobs(delta: float) -> void:
	alien_spawn_timer -= delta
	if alien_spawn_timer <= 0.0:
		alien_spawn_timer = 18.0
		_spawn_alien()
	for index in range(alien_mobs.size()-1,-1,-1):
		var alien := alien_mobs[index]
		if not is_instance_valid(alien):
			alien_mobs.remove_at(index)
			continue
		var offset := player.global_position-alien.global_position
		var distance := offset.length()
		if distance > 1.8:
			var direction := Vector3(offset.x,0.0,offset.z).normalized()
			alien.global_position += direction*delta*1.65
			alien.global_position.y = move_toward(alien.global_position.y,float(_terrain_height(roundi(alien.position.x),roundi(alien.position.z)))+1.0,delta*4.0)
			if direction.length() > 0.1:
				alien.look_at(alien.global_position+direction,Vector3.UP)
		else:
			var key := alien.get_instance_id()
			var cooldown := float(alien_attack_cooldowns.get(key,0.0))-delta
			if cooldown <= 0.0:
				survival_system.health = maxf(0.0,survival_system.health-2.0)
				cooldown = 1.6
				_show_message("异星掠食者攻击了你！生命值 -2")
			alien_attack_cooldowns[key] = cooldown

func _attack_alien() -> void:
	var nearest: Node3D = null
	var nearest_distance := 4.2
	for alien in alien_mobs:
		if not is_instance_valid(alien):
			continue
		var distance := player.global_position.distance_to(alien.global_position)
		if distance < nearest_distance:
			nearest = alien
			nearest_distance = distance
	if nearest == null:
		_show_message("附近没有可攻击的外星生物")
		return
	alien_attack_cooldowns.erase(nearest.get_instance_id())
	alien_mobs.erase(nearest)
	nearest.queue_free()
	inventory_system.add(22,1)
	if randf() < 0.55:
		inventory_system.add(23,1)
	_show_message("击退异星掠食者：获得外星核心，可能掉落生物纤维")

func _clear_alien_mobs() -> void:
	for alien in alien_mobs:
		if is_instance_valid(alien):
			alien.queue_free()
	alien_mobs.clear()
	alien_attack_cooldowns.clear()
	alien_spawn_timer = 8.0

func _open_tech_panel() -> void:
	if is_instance_valid(tech_panel):
		tech_panel.queue_free()
	tech_panel = Panel.new()
	tech_panel.set_anchors_preset(Control.PRESET_CENTER)
	tech_panel.position = Vector2(-175,-205)
	tech_panel.size = Vector2(350,410)
	hud.add_child(tech_panel)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation",7)
	tech_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "星际科技制造台"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(heading)
	var details := Label.new()
	details.text = "合金：铜矿石×4 + 铁矿石×2\n电路板：异星水晶×2 + 铜矿石×2\n火箭引擎：合金×3 + 电路板×2 + 铁矿石×4\n燃料电池：煤炭×5 + 铜矿石×3\n储能电池：合金×2 + 电路板×1 + 铁矿石×4"
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(details)
	_add_tech_recipe_button(layout,"制造合金 ×2",Callable(self,"_craft_alloy"))
	_add_tech_recipe_button(layout,"制造电路板",Callable(self,"_craft_circuit"))
	_add_tech_recipe_button(layout,"组装火箭引擎",Callable(self,"_craft_rocket_engine"))
	_add_tech_recipe_button(layout,"制造燃料电池",Callable(self,"_craft_fuel_cell"))
	_add_tech_recipe_button(layout,"制造便携供氧站",Callable(self,"_craft_oxygen_station"))
	_add_tech_recipe_button(layout,"部署供氧站",Callable(self,"_deploy_oxygen_station"))
	_add_tech_recipe_button(layout,"制造太阳能板",Callable(self,"_craft_solar_panel"))
	_add_tech_recipe_button(layout,"部署太阳能板",Callable(self,"_deploy_solar_panel"))
	_add_tech_recipe_button(layout,"制造储能电池",Callable(self,"_craft_battery_bank"))
	_add_tech_recipe_button(layout,"部署储能电池",Callable(self,"_deploy_battery_bank"))
	var close := Button.new()
	close.text = "关闭"
	close.pressed.connect(func(): tech_panel.queue_free())
	layout.add_child(close)

func _add_tech_recipe_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.pressed.connect(action)
	parent.add_child(button)

func _craft_alloy() -> void:
	if inventory_system.consume({15:4,9:2}):
		inventory_system.add(18,2)
		_show_message("获得星际合金 ×2")
	else:
		_show_message("材料不足：铜矿石4、铁矿石2")

func _craft_circuit() -> void:
	if inventory_system.consume({14:2,15:2}):
		inventory_system.add(19,1)
		_show_message("获得高能电路板 ×1")
	else:
		_show_message("材料不足：异星水晶2、铜矿石2")

func _craft_rocket_engine() -> void:
	if rocket_engine_built:
		_show_message("火箭引擎已经组装")
	elif inventory_system.consume({18:3,19:2,9:4}):
		inventory_system.add(20,1)
		rocket_engine_built = true
		_show_message("火箭引擎组装完成")
	else:
		_show_message("材料不足：合金3、电路板2、铁矿石4")


func _craft_oxygen_station() -> void:
	if inventory_system.consume({18:4,19:2,23:3}):
		inventory_system.add(24,1)
		_show_message("便携供氧站制造完成")
	else:
		_show_message("材料不足：星际合金4、电路板2、生物纤维3")

func _deploy_oxygen_station() -> void:
	if inventory_system.count(24) <= 0:
		_show_message("先制造便携供氧站")
		return
	var station := _create_oxygen_station(Vector3(roundi(player.position.x),_terrain_height(roundi(player.position.x),roundi(player.position.z))+1,roundi(player.position.z)))
	inventory_system.consume({24:1})
	oxygen_stations.append(station)
	_show_message("供氧站已部署：附近 8 米范围可安全呼吸")
	_save_world()

func _create_oxygen_station(position: Vector3) -> Node3D:
	var station := Node3D.new()
	station.name = "OxygenRecycler"
	station.position = position
	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(1.25,1.5,1.0)
	shell.mesh = shell_mesh
	shell.position.y = 0.75
	shell.material_override = _make_rocket_material(Color(0.35,0.48,0.58),0.3,Color(0.08,0.22,0.32))
	station.add_child(shell)
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.28
	core_mesh.height = 0.56
	core.mesh = core_mesh
	core.position = Vector3(0,0.82,-0.56)
	core.material_override = _make_rocket_material(Color(0.25,0.9,1.0),0.05,Color(0.08,0.65,1.0))
	station.add_child(core)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,1.45,-0.65)
	lamp.light_color = Color(0.2,0.8,1.0)
	lamp.light_energy = 1.1
	lamp.omni_range = 5.0
	station.add_child(lamp)
	add_child(station)
	return station

func _near_oxygen_station() -> bool:
	for station in oxygen_stations:
		if is_instance_valid(station) and player.global_position.distance_to(station.global_position) <= 8.0:
			return true
	return false

func _restore_oxygen_stations(saved_positions: Array) -> void:
	for station in oxygen_stations:
		if is_instance_valid(station):
			station.queue_free()
	oxygen_stations.clear()
	for row in saved_positions:
		if row is Array and row.size() >= 3:
			oxygen_stations.append(_create_oxygen_station(Vector3(float(row[0]),float(row[1]),float(row[2]))))


func _craft_solar_panel() -> void:
	if inventory_system.consume({18:2,19:1,15:3}):
		inventory_system.add(25,1)
		_show_message("太阳能板制造完成")
	else:
		_show_message("材料不足：星际合金2、电路板1、铜矿石3")

func _deploy_solar_panel() -> void:
	if inventory_system.count(25) <= 0:
		_show_message("先制造太阳能板")
		return
	var pos := Vector3(roundi(player.position.x),_terrain_height(roundi(player.position.x),roundi(player.position.z))+1,roundi(player.position.z))
	var panel := _create_solar_panel(pos)
	solar_panels.append(panel)
	inventory_system.consume({25:1})
	_show_message("太阳能板已部署：白天持续为基地储能")
	_save_world()

func _create_solar_panel(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "SolarPanel"
	root.position = pos
	var support := MeshInstance3D.new()
	var post := CylinderMesh.new()
	post.top_radius = 0.08
	post.bottom_radius = 0.12
	post.height = 1.1
	support.mesh = post
	support.position.y = 0.55
	support.material_override = _make_rocket_material(Color(0.48,0.52,0.58),0.45,Color.BLACK)
	root.add_child(support)
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(2.2,0.10,1.5)
	plate.mesh = plate_mesh
	plate.position.y = 1.15
	plate.rotation_degrees.x = -12.0
	plate.material_override = _make_rocket_material(Color(0.035,0.12,0.30),0.18,Color(0.02,0.12,0.35))
	root.add_child(plate)
	for x in range(1,4):
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.025,0.012,1.42)
		line.mesh = line_mesh
		line.position = Vector3(-0.85+float(x)*0.42,1.21,0)
		line.material_override = _make_rocket_material(Color(0.18,0.72,1.0),0.12,Color(0.05,0.35,0.9))
		root.add_child(line)
	add_child(root)
	return root

func _tick_solar_power(delta: float) -> void:
	if solar_panels.is_empty():
		return
	var daylight := maxf(0.0,sin(day_clock*TAU))
	if daylight > 0.15:
		base_energy = minf(_energy_capacity(),base_energy+float(solar_panels.size())*2.0*daylight*delta)

func _energy_capacity() -> float:
	return 100.0 + float(battery_banks.size()) * 200.0

func _craft_battery_bank() -> void:
	if inventory_system.consume({18:2,19:1,9:4}):
		inventory_system.add(26,1)
		_show_message("工业储能电池制造完成：储能上限 +200")
	else:
		_show_message("材料不足：星际合金2、电路板1、铁矿石4")

func _deploy_battery_bank() -> void:
	if inventory_system.count(26) <= 0:
		_show_message("先制造工业储能电池")
		return
	var bx := clampi(roundi(player.position.x)+1,1,WORLD_SIZE-2)
	var bz := clampi(roundi(player.position.z),1,WORLD_SIZE-2)
	var pos := Vector3(bx,_terrain_height(bx,bz)+1,bz)
	var bank := _create_battery_bank(pos)
	battery_banks.append(bank)
	inventory_system.consume({26:1})
	_show_message("储能电池已部署：容量增加200")
	_save_world()

func _create_battery_bank(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "IndustrialBattery"
	root.position = pos
	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(1.2,1.8,1.0)
	shell.mesh = shell_mesh
	shell.position.y = 0.9
	shell.material_override = _make_rocket_material(Color(0.22,0.28,0.34),0.28,Color(0.04,0.08,0.12))
	root.add_child(shell)
	for y in range(3):
		var cell := MeshInstance3D.new()
		var cell_mesh := BoxMesh.new()
		cell_mesh.size = Vector3(0.72,0.28,0.08)
		cell.mesh = cell_mesh
		cell.position = Vector3(0,0.42+float(y)*0.46,-0.54)
		cell.material_override = _make_rocket_material(Color(0.12,0.72,0.95),0.12,Color(0.02,0.35,0.85))
		root.add_child(cell)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,1.65,-0.58)
	lamp.light_color = Color(0.12,0.65,1.0)
	lamp.light_energy = 0.55
	lamp.omni_range = 3.0
	root.add_child(lamp)
	add_child(root)
	return root

func _restore_battery_banks(saved_positions: Array) -> void:
	for bank in battery_banks:
		if is_instance_valid(bank):
			bank.queue_free()
	battery_banks.clear()
	for row in saved_positions:
		if row is Array and row.size() >= 3:
			battery_banks.append(_create_battery_bank(Vector3(float(row[0]),float(row[1]),float(row[2]))))

func _restore_solar_panels(saved_positions: Array) -> void:
	for panel in solar_panels:
		if is_instance_valid(panel):
			panel.queue_free()
	solar_panels.clear()
	for row in saved_positions:
		if row is Array and row.size() >= 3:
			solar_panels.append(_create_solar_panel(Vector3(float(row[0]),float(row[1]),float(row[2]))))

func _craft_fuel_cell() -> void:
	if fuel_cell_built:
		_show_message("燃料电池已经制造")
	elif inventory_system.consume({8:5,15:3}):
		inventory_system.add(21,1)
		fuel_cell_built = true
		_show_message("燃料电池制造完成")
	else:
		_show_message("材料不足：煤炭5、铜矿石3")


func _toggle_pause() -> void:
	is_paused = not is_paused
	for child in hud.get_children():
		if child is Control:
			for item in child.get_children():
				if item is Button and item.text in ["继续","保存并返回"]:
					item.visible = is_paused
	_show_message("游戏已暂停" if is_paused else "继续探索")

func _resume() -> void:
	is_paused = false
	for child in hud.get_children():
		if child is Control:
			for item in child.get_children():
				if item is Button and item.text in ["继续","保存并返回"]:
					item.visible = false
	_show_message("继续探索")

func _save_world() -> void:
	_save_planet_world()
	var block_data: Array = []
	for p in blocks:
		block_data.append([p.x,p.y,p.z,blocks[p]])
	var panel_data: Array = []
	for panel in solar_panels:
		if is_instance_valid(panel):
			panel_data.append([panel.position.x,panel.position.y,panel.position.z])
	var battery_data: Array = []
	for bank in battery_banks:
		if is_instance_valid(bank):
			battery_data.append([bank.position.x,bank.position.y,bank.position.z])
	var station_data: Array = []
	for station in oxygen_stations:
		if is_instance_valid(station):
			station_data.append([station.position.x,station.position.y,station.position.z])
	var data := {"solar_panels":panel_data,"battery_banks":battery_data,"base_energy":base_energy,"oxygen_stations":station_data,"blocks":block_data,"inventory":inventory_system.to_data(),"player":[player.position.x,player.position.y,player.position.z,player.rotation.y,camera.rotation.x],"day_clock":day_clock,"planet":current_planet,"oxygen":survival_system.oxygen,"health":survival_system.health,"hunger":survival_system.hunger,"suit":suit_equipped,"tank":oxygen_tank}
	var file := FileAccess.open("user://block_world_save.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		_show_message("世界已保存")

func _load_world() -> bool:
	if not FileAccess.file_exists("user://block_world_save.json"):
		return false
	var file := FileAccess.open("user://block_world_save.json",FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("blocks"):
		return false
	blocks.clear()
	for row in parsed["blocks"]:
		blocks[Vector3i(int(row[0]),int(row[1]),int(row[2]))] = int(row[3])
	if parsed.has("inventory"):
		inventory_system.load_data(parsed["inventory"])
		rocket_engine_built = inventory_system.count(20) > 0
		fuel_cell_built = inventory_system.count(21) > 0
	if parsed.has("player") and parsed["player"].size() >= 5:
		var p: Array = parsed["player"]
		player.position = Vector3(float(p[0]),float(p[1]),float(p[2]))
		player.rotation.y = float(p[3])
		camera.rotation.x = float(p[4])
	day_clock = float(parsed.get("day_clock",0.22))
	current_planet = clampi(int(parsed.get("planet",0)),0,planet_defs.size()-1)
	oxygen_level = float(parsed.get("oxygen",100.0))
	survival_system.load_data({"oxygen":oxygen_level,"health":float(parsed.get("health",20.0)),"hunger":float(parsed.get("hunger",20.0))})
	suit_equipped = bool(parsed.get("suit",false))
	oxygen_tank = bool(parsed.get("tank",false))
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_world()

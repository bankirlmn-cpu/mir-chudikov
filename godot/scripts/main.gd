extends Node3D

# Мир чудиков — vertical slice: Forgotten Crypt
# Combat, three enemy archetypes, waves, loot, XP, dash and mobile controls.

const PLAYER_SPEED := 6.4
const ROOM_HALF := 15.0
const MAX_HP := 100
const ATTACK_RANGE := 2.8
const WAVE_COUNT := 3

var player: CharacterBody3D
var enemies: Array[CharacterBody3D] = []
var loot_items: Array[Area3D] = []
var hp := MAX_HP
var xp := 0
var level := 1
var wave := 1
var kills := 0
var attack_timer := 0.0
var dash_timer := 0.0
var skill_timer := 0.0
var hurt_timer := 0.0
var attack_combo := 0
var combo_timer := 0.0
var move_touch := Vector2.ZERO
var joystick_center := Vector2(112, 575)
var joystick_active := false
var hud: Label
var quest_label: Label
var message_label: Label
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var attack_button: Button
var dash_button: Button
var skill_button: Button
var controls_layer: CanvasLayer
var game_finished := false
var rng := RandomNumberGenerator.new()
var arena_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	rng.randomize()
	_build_environment()
	_build_arena()
	_build_player()
	_build_camera()
	_build_hud()
	_spawn_wave()

func _process(delta: float) -> void:
	if game_finished:
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	dash_timer = maxf(0.0, dash_timer - delta)
	skill_timer = maxf(0.0, skill_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	combo_timer = maxf(0.0, combo_timer - delta)
	if combo_timer == 0.0:
		attack_combo = 0
	_move_player(delta)
	_update_enemies(delta)
	_collect_loot()
	_update_hud()

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101827")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#91a9c8")
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, -32, 0)
	key.light_color = Color("#c9dcff")
	key.light_energy = 0.72
	key.shadow_enabled = true
	add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 7, 0)
	fill.light_color = Color("#5b8acb")
	fill.light_energy = 1.4
	fill.omni_range = 28
	add_child(fill)

func _build_arena() -> void:
	_add_world_assets()
	_box("Crypt foundation", Vector3(0,-0.5,0), Vector3(32,1,32), Color("#252e3c"))
	# Stone floor with alternating inset slabs.
	for x in range(-15, 16, 3):
		for z in range(-15, 16, 3):
			var tone := Color("#465262") if ((x + z) / 3) % 2 == 0 else Color("#3d4959")
			_box("Carved floor slab", Vector3(x,0.035,z), Vector3(2.92,0.08,2.92), tone)
	# Raised perimeter and gothic buttresses.
	for i in range(-15, 16, 3):
		_box("North crypt wall", Vector3(i,1.55,-15.5), Vector3(2.9,3.1,1.0), Color("#303b4b"))
		_box("South crypt wall", Vector3(i,1.55,15.5), Vector3(2.9,3.1,1.0), Color("#303b4b"))
		_box("West crypt wall", Vector3(-15.5,1.55,i), Vector3(1.0,3.1,2.9), Color("#303b4b"))
		_box("East crypt wall", Vector3(15.5,1.55,i), Vector3(1.0,3.1,2.9), Color("#303b4b"))
	for p in [Vector3(-12,0,-12),Vector3(12,0,-12),Vector3(-12,0,12),Vector3(12,0,12),Vector3(-12,0,0),Vector3(12,0,0),Vector3(0,0,-12),Vector3(0,0,12)]:
		_build_pillar(p)
	for p in [Vector3(-8,0,-8),Vector3(8,0,-8),Vector3(-8,0,8),Vector3(8,0,8)]:
		_box("Ancient sarcophagus",p+Vector3(0,0.55,0),Vector3(2.5,1.1,1.25),Color("#596879"))
		_box("Sarcophagus lid",p+Vector3(0,1.18,0),Vector3(2.7,0.22,1.4),Color("#8493a3"))
	for p in [Vector3(-13,0,-5),Vector3(13,0,-5),Vector3(-13,0,5),Vector3(13,0,5),Vector3(-5,0,-13),Vector3(5,0,-13),Vector3(-5,0,13),Vector3(5,0,13)]:
		_build_brazier(p)
	# Central ritual seal.
	_cylinder("Ritual dais",Vector3(0,0.13,0),3.0,0.22,Color("#343f59"))
	_cylinder("Runic inner ring",Vector3(0,0.27,0),2.1,0.06,Color("#3aa5b8"))
	for i in range(12):
		var a := TAU * float(i) / 12.0
		var rune := _sphere("Floating rune",Vector3(cos(a)*2.55,0.55,sin(a)*2.55),0.16,Color("#6ee7e0"))
		var glow := OmniLight3D.new()
		glow.position = rune.position
		glow.light_color = Color("#36c6c5")
		glow.light_energy = 0.35
		glow.omni_range = 2.5
		add_child(glow)


func _add_world_assets() -> void:
	# Licensed CC0 modular dungeon pieces make the crypt feel like a real place.
	_add_asset("packs/modular-dungeon-kit/room-large.glb", Vector3(0,-0.48,0), Vector3(16,1,16), 0.0)
	_add_asset("packs/modular-dungeon-kit/gate-metal-bars.glb", Vector3(0,0,-14.1), Vector3(2.4,2.4,2.4), 0.0)
	_add_asset("packs/modular-dungeon-kit/stairs-wide.glb", Vector3(0,0.04,12.0), Vector3(2.8,2.8,2.8), 0.0)
	_add_asset("packs/graveyard-kit/gravestone-bevel.glb", Vector3(-10,0,3), Vector3(1.3,1.3,1.3), -0.2)
	_add_asset("packs/graveyard-kit/gravestone-cross.glb", Vector3(10,0,-3), Vector3(1.3,1.3,1.3), 0.25)
	_add_asset("packs/graveyard-kit/pine-fall-crooked.glb", Vector3(-11,0,-8), Vector3(2.2,2.2,2.2), 0.4)
	_add_asset("packs/graveyard-kit/pine-fall-crooked.glb", Vector3(11,0,8), Vector3(2.2,2.2,2.2), -0.6)
	_add_asset("packs/modular-dungeon-kit/room-small-variation.glb", Vector3(-10,0,-10), Vector3(2.0,2.0,2.0), 0.0)
	_add_asset("packs/modular-dungeon-kit/room-small-variation.glb", Vector3(10,0,10), Vector3(2.0,2.0,2.0), PI)

func _add_asset(relative_path: String, pos: Vector3, asset_scale: Vector3, yaw: float) -> void:
	var path := "res://assets/model_library/" + relative_path
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return
	instance.position = pos
	instance.scale = asset_scale
	instance.rotation.y = yaw
	add_child(instance)

func _build_pillar(p: Vector3) -> void:
	_box("Gothic pillar",p+Vector3(0,1.65,0),Vector3(1.45,3.3,1.45),Color("#536174"))
	_box("Pillar capital",p+Vector3(0,3.35,0),Vector3(1.9,0.3,1.9),Color("#8493a3"))
	_box("Pillar foot",p+Vector3(0,0.2,0),Vector3(1.8,0.4,1.8),Color("#394555"))

func _build_brazier(p: Vector3) -> void:
	_cylinder("Brazier pedestal",p+Vector3(0,0.55,0),0.42,1.1,Color("#414d5e"))
	_sphere("Arcane flame",p+Vector3(0,1.35,0),0.3,Color("#53d7dc"))
	var light := OmniLight3D.new()
	light.position = p+Vector3(0,1.5,0)
	light.light_color = Color("#43d5df")
	light.light_energy = 1.8
	light.omni_range = 6.5
	add_child(light)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Miko"
	var model_path := "res://assets/model_library/packs/animated-characters-protagonists/adventurer.glb"
	if ResourceLoader.exists(model_path):
		var pack := load(model_path) as PackedScene
		if pack:
			var model := pack.instantiate() as Node3D
			if model:
				model.scale = Vector3(0.82,0.82,0.82)
				player.add_child(model)
	if player.get_child_count() == 0:
		_make_hero_fallback(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.65
	collision.shape = capsule
	collision.position.y = 0.83
	player.add_child(collision)
	player.position = Vector3(0,0,10)
	add_child(player)

func _make_hero_fallback(parent: Node3D) -> void:
	_mesh(parent,CapsuleMesh.new(),Vector3(0,0.83,0),Color("#27b6ad"),Vector3(0.82,1,0.82))
	_mesh(parent,SphereMesh.new(),Vector3(0,1.72,-0.04),Color("#f0c49a"),Vector3(0.48,0.48,0.48))
	_box_child(parent,"Cloak",Vector3(0,0.92,0.25),Vector3(0.75,0.95,0.18),Color("#225b76"))
	_box_child(parent,"Sword",Vector3(0.52,0.92,-0.08),Vector3(0.13,0.95,0.18),Color("#dceaf5"))

func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 29
	camera.position = Vector3(0,24,21)
	camera.rotation_degrees = Vector3(-49,0,0)
	camera.current = true
	add_child(camera)

func _spawn_wave() -> void:
	var count := 3 + wave * 2
	for i in range(count):
		var kind := "grunt"
		if wave >= 2 and i % 3 == 1:
			kind = "ranged"
		if wave >= 3 and i == count - 1:
			kind = "brute"
		var angle := TAU * float(i) / float(count)
		var pos := Vector3(cos(angle)*10,0,sin(angle)*10-2)
		_spawn_enemy(kind,pos)
	_show_message("ВОЛНА %d — Враги пробудились!" % wave,2.4)

func _spawn_enemy(kind: String, pos: Vector3) -> void:
	var e := CharacterBody3D.new()
	e.name = kind
	var color := Color("#9b4e91")
	var radius := 0.62
	var health := 38
	var speed := 2.65
	if kind == "ranged":
		color = Color("#c47b3d")
		radius = 0.52
		health = 28
		speed = 2.1
	elif kind == "brute":
		color = Color("#8f3948")
		radius = 0.9
		health = 125
		speed = 1.55
	var model_path := "res://assets/model_library/packs/animated-characters-survivors/zombie-a.glb"
	if kind == "ranged":
		model_path = "res://assets/model_library/packs/animated-characters-survivors/zombie-c.glb"
	elif kind == "brute":
		model_path = "res://assets/model_library/packs/animated-characters-survivors/survivor-male-b.glb"
	var model_loaded := false
	if ResourceLoader.exists(model_path):
		var model_pack := load(model_path) as PackedScene
		if model_pack:
			var enemy_model := model_pack.instantiate() as Node3D
			if enemy_model:
				enemy_model.name = "AnimatedEnemyModel"
				enemy_model.scale = Vector3.ONE * (1.05 if kind == "brute" else 0.82)
				enemy_model.rotation_degrees.y = 180.0
				e.add_child(enemy_model)
				model_loaded = true
	if not model_loaded:
		var body := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius*2.0
		body.mesh = mesh
		body.position.y = radius
		body.material_override = _material(color,0.05)
		e.add_child(body)
		var eyes := _material(Color("#ffe8a6"),0.1)
		for side in [-1,1]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.095 if kind != "brute" else 0.14
			eye.mesh = eye_mesh
			eye.position = Vector3(float(side)*radius*0.36,radius*1.1,-radius*0.82)
			eye.material_override = eyes
			e.add_child(eye)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = radius*0.9
	collision.shape = shape
	collision.position.y = radius
	e.add_child(collision)
	e.set_meta("kind",kind)
	e.set_meta("hp",health)
	e.set_meta("max_hp",health)
	e.set_meta("speed",speed)
	e.set_meta("attack_cd",rng.randf_range(0.2,0.9))
	e.set_meta("radius",radius)
	e.position = pos
	add_child(e)
	enemies.append(e)

func _update_enemies(delta: float) -> void:
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			enemies.erase(e)
			continue
		var kind: String = e.get_meta("kind")
		var to_player: Vector3 = player.global_position - e.global_position
		to_player.y = 0
		var distance: float = to_player.length()
		var cd := maxf(0.0,float(e.get_meta("attack_cd"))-delta)
		e.set_meta("attack_cd",cd)
		if kind == "ranged":
			if distance > 7.0:
				_enemy_move(e,to_player,delta)
			elif distance < 4.2:
				_enemy_move(e,-to_player,delta)
			elif cd <= 0.0:
				_fire_orb(e)
				e.set_meta("attack_cd",1.9)
		elif distance > (1.45 if kind != "brute" else 2.0):
			_enemy_move(e,to_player,delta)
		elif cd <= 0.0 and hurt_timer <= 0.0:
			var damage := 9 if kind == "grunt" else (17 if kind == "brute" else 7)
			hp = maxi(0,hp-damage)
			hurt_timer = 0.75
			_show_message("Получен урон −%d" % damage,0.7)
			if hp <= 0:
				_finish(false)
		e.set_meta("attack_cd",float(e.get_meta("attack_cd")) if kind != "ranged" else float(e.get_meta("attack_cd")))

func _enemy_move(e: CharacterBody3D, direction: Vector3, _delta: float) -> void:
	if direction.length() < 0.01:
		return
	direction = direction.normalized()
	e.velocity.x = direction.x * float(e.get_meta("speed"))
	e.velocity.z = direction.z * float(e.get_meta("speed"))
	e.move_and_slide()
	e.position.x = clampf(e.position.x,-ROOM_HALF,ROOM_HALF)
	e.position.z = clampf(e.position.z,-ROOM_HALF,ROOM_HALF)

func _fire_orb(e: CharacterBody3D) -> void:
	var orb := Area3D.new()
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	visual.mesh = mesh
	visual.material_override = _material(Color("#ff9d55"),0.25)
	orb.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.35
	collision.shape = shape
	orb.add_child(collision)
	orb.position = e.global_position + Vector3(0,0.9,0)
	add_child(orb)
	var direction := (player.global_position + Vector3(0,0.7,0) - orb.global_position).normalized()
	var tween := create_tween()
	tween.tween_property(orb,"global_position",orb.global_position+direction*13.0,1.5)
	tween.tween_callback(func():
		if is_instance_valid(orb):
			if orb.global_position.distance_to(player.global_position+Vector3(0,0.7,0)) < 1.1 and hurt_timer <= 0.0:
				hp = maxi(0,hp-12)
				hurt_timer = 0.8
			orb.queue_free()
	)

func _attack() -> void:
	if game_finished or attack_timer > 0.0:
		return
	attack_timer = 0.38
	attack_combo = (attack_combo % 3)+1
	combo_timer = 0.85
	var damage := 24 + level*3
	if attack_combo == 3:
		damage = 42 + level*4
	_show_message("КОМБО %d  •  УДАР!" % attack_combo,0.45)
	var hit_count := 0
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var offset := e.global_position-player.global_position
		offset.y = 0
		if offset.length() <= ATTACK_RANGE and _is_in_front(offset):
			_damage_enemy(e,damage)
			hit_count += 1
	if hit_count == 0:
		_spawn_slash_effect()

func _is_in_front(offset: Vector3) -> bool:
	var forward := -player.global_transform.basis.z
	forward.y = 0
	return forward.normalized().dot(offset.normalized()) > -0.05

func _damage_enemy(e: CharacterBody3D, amount: int) -> void:
	var left := int(e.get_meta("hp"))-amount
	e.set_meta("hp",left)
	_spawn_hit_spark(e.global_position+Vector3(0,0.8,0))
	if left <= 0:
		_kill_enemy(e)

func _kill_enemy(e: CharacterBody3D) -> void:
	var pos := e.global_position
	enemies.erase(e)
	e.queue_free()
	kills += 1
	_spawn_loot(pos)
	xp += 20 if e.get_meta("kind") != "brute" else 55
	if xp >= level*100:
		xp -= level*100
		level += 1
		hp = mini(MAX_HP,hp+20)
		_show_message("НОВЫЙ УРОВЕНЬ %d! +20 HP" % level,1.8)
	if enemies.is_empty():
		if wave < WAVE_COUNT:
			wave += 1
			_spawn_wave()
		else:
			_finish(true)

func _spawn_loot(pos: Vector3) -> void:
	var drop := Area3D.new()
	drop.position = pos+Vector3(0,0.5,0)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.38,0.48,0.38)
	visual.mesh = mesh
	visual.material_override = _material(Color("#65e5cf"),0.35)
	drop.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	collision.shape = shape
	drop.add_child(collision)
	drop.set_meta("value",10)
	add_child(drop)
	loot_items.append(drop)

func _collect_loot() -> void:
	for item in loot_items.duplicate():
		if not is_instance_valid(item):
			loot_items.erase(item)
			continue
		item.rotation.y += 0.035
		if item.global_position.distance_to(player.global_position) < 1.25:
			xp += int(item.get_meta("value"))
			loot_items.erase(item)
			item.queue_free()

func _dash() -> void:
	if dash_timer > 0.0 or game_finished:
		return
	dash_timer = 3.2
	var dir := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if move_touch.length() > 0.1:
		dir = move_touch
	if dir.length() < 0.1:
		dir = Vector2(0,-1)
	player.position += Vector3(dir.x,0,dir.y).normalized()*4.2
	player.position.x = clampf(player.position.x,-ROOM_HALF,ROOM_HALF)
	player.position.z = clampf(player.position.z,-ROOM_HALF,ROOM_HALF)
	_spawn_hit_spark(player.global_position+Vector3(0,0.6,0))
	_show_message("РЫВОК!",0.5)

func _special() -> void:
	if skill_timer > 0.0 or game_finished:
		return
	skill_timer = 8.0
	var targets := enemies.duplicate()
	for e in targets:
		if is_instance_valid(e) and e.global_position.distance_to(player.global_position) < 6.0:
			_damage_enemy(e,65+level*5)
	_spawn_burst(player.global_position)
	_show_message("ВОЛНА ЭНЕРГИИ!",1.0)

func _move_player(_delta: float) -> void:
	var input := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if move_touch.length() > 0.1:
		input = move_touch
	var dir := Vector3(input.x,0,input.y)
	player.velocity.x = dir.x*PLAYER_SPEED
	player.velocity.z = dir.z*PLAYER_SPEED
	player.move_and_slide()
	player.position.x = clampf(player.position.x,-ROOM_HALF,ROOM_HALF)
	player.position.z = clampf(player.position.z,-ROOM_HALF,ROOM_HALF)
	if dir.length() > 0.1:
		player.rotation.y = atan2(-dir.x,-dir.z)

func _build_hud() -> void:
	controls_layer = CanvasLayer.new()
	add_child(controls_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18,16)
	panel.size = Vector2(455,142)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035,0.055,0.085,0.86)
	style.border_color = Color("#527b93")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel",style)
	controls_layer.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",4)
	panel.add_child(stack)
	hud = Label.new()
	hud.add_theme_font_size_override("font_size",22)
	hud.add_theme_color_override("font_color",Color("#f2f7ff"))
	stack.add_child(hud)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(420,13)
	hp_bar.max_value = MAX_HP
	hp_bar.show_percentage = false
	stack.add_child(hp_bar)
	quest_label = Label.new()
	quest_label.add_theme_font_size_override("font_size",15)
	quest_label.add_theme_color_override("font_color",Color("#a8e8e4"))
	stack.add_child(quest_label)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(420,8)
	xp_bar.show_percentage = false
	stack.add_child(xp_bar)
	message_label = Label.new()
	message_label.position = Vector2(430,30)
	message_label.size = Vector2(420,55)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size",27)
	message_label.add_theme_color_override("font_color",Color("#ffe6a1"))
	controls_layer.add_child(message_label)
	_add_touch_button("УДАР",Vector2(1090,535),Vector2(150,120),_attack)
	attack_button = controls_layer.get_child(controls_layer.get_child_count()-1)
	_add_touch_button("РЫВОК",Vector2(950,590),Vector2(112,72),_dash)
	dash_button = controls_layer.get_child(controls_layer.get_child_count()-1)
	_add_touch_button("ВОЛНА",Vector2(1100,430),Vector2(130,72),_special)
	skill_button = controls_layer.get_child(controls_layer.get_child_count()-1)
	var joystick := Label.new()
	joystick.text = "◉"
	joystick.position = joystick_center-Vector2(35,42)
	joystick.add_theme_font_size_override("font_size",76)
	joystick.add_theme_color_override("font_color",Color(0.72,0.9,1,0.42))
	controls_layer.add_child(joystick)
	_update_hud()

func _add_touch_button(caption: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.position = pos
	b.size = dimensions
	b.add_theme_font_size_override("font_size",21)
	b.add_theme_color_override("font_color",Color("#ffffff"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08,0.25,0.36,0.88)
	style.border_color = Color("#72d9d4")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	b.add_theme_stylebox_override("normal",style)
	b.add_theme_stylebox_override("pressed",style)
	b.pressed.connect(callback)
	controls_layer.add_child(b)

func _update_hud() -> void:
	if not is_instance_valid(hud):
		return
	hud.text = "МИКО   ♥ %d/%d     УРОВЕНЬ %d     УБИЙСТВА %d" % [hp,MAX_HP,level,kills]
	hp_bar.value = hp
	quest_label.text = "ЗАБЫТЫЙ СКЛЕП   •   ВОЛНА %d/%d   •   ВРАГОВ: %d" % [wave,WAVE_COUNT,enemies.size()]
	xp_bar.max_value = level*100
	xp_bar.value = xp

func _show_message(value: String, duration: float) -> void:
	if is_instance_valid(message_label):
		message_label.text = value
		var tween := create_tween()
		tween.tween_interval(duration)
		tween.tween_callback(func():
			if is_instance_valid(message_label) and message_label.text == value:
				message_label.text = ""
		)

func _finish(won: bool) -> void:
	if game_finished:
		return
	game_finished = true
	var overlay := ColorRect.new()
	overlay.color = Color(0.015,0.025,0.045,0.84)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls_layer.add_child(overlay)
	var title := Label.new()
	title.text = "ГЛАВА ПРОЙДЕНА" if won else "МИКО ПАЛ В БОЮ"
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.position.y = 210
	title.size = Vector2(1280,70)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",44)
	title.add_theme_color_override("font_color",Color("#ffe39a"))
	overlay.add_child(title)
	var detail := Label.new()
	detail.text = "Ты очистил Забытый склеп. Впереди — новые земли." if won else "Соберись и попробуй снова."
	detail.position = Vector2(250,300)
	detail.size = Vector2(780,50)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size",22)
	overlay.add_child(detail)
	var restart := Button.new()
	restart.text = "ИГРАТЬ СНОВА"
	restart.position = Vector2(500,400)
	restart.size = Vector2(280,76)
	restart.add_theme_font_size_override("font_size",25)
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	overlay.add_child(restart)

func _spawn_slash_effect() -> void:
	var slash := _sphere("Sword spark",player.global_position+Vector3(0,0.9,-1.2),0.22,Color("#eafaff"))
	var tween := create_tween()
	tween.tween_property(slash,"scale",Vector3(3.2,0.3,3.2),0.18)
	tween.tween_callback(slash.queue_free)

func _spawn_hit_spark(pos: Vector3) -> void:
	var spark := _sphere("Hit spark",pos,0.18,Color("#ffe8a0"))
	var tween := create_tween()
	tween.tween_property(spark,"scale",Vector3(2.4,2.4,2.4),0.16)
	tween.tween_callback(spark.queue_free)

func _spawn_burst(pos: Vector3) -> void:
	var ring := _cylinder("Energy burst",pos+Vector3(0,0.1,0),0.8,0.12,Color("#51e1d8"))
	var tween := create_tween()
	tween.tween_property(ring,"scale",Vector3(8,1,8),0.35)
	tween.tween_callback(ring.queue_free)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and Rect2(18,465,205,225).has_point(event.position):
			joystick_active = true
			_update_touch(event.position)
		elif not event.pressed:
			joystick_active = false
			move_touch = Vector2.ZERO
	elif event is InputEventScreenDrag and joystick_active:
		_update_touch(event.position)

func _update_touch(pos: Vector2) -> void:
	move_touch = (pos-joystick_center).limit_length(76)/76.0

func _box(label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var body := StaticBody3D.new()
	body.name = label
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = pos
	add_child(body)
	return visual

func _box_child(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = _material(color)
	parent.add_child(visual)

func _cylinder(label: String, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = _material(color,0.18)
	add_child(visual)
	return visual

func _sphere(label: String, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*2.0
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = _material(color,0.18)
	add_child(visual)
	return visual

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, mesh_scale: Vector3) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = pos
	visual.scale = mesh_scale
	visual.material_override = _material(color)
	parent.add_child(visual)

func _material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.58
	return mat

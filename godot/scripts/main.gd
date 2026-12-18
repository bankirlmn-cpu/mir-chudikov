extends Node3D

const ROOM_SIZE := 26.0
const PLAYER_SPEED := 6.2
const ENEMY_SPEED := 2.45
const GEM_COUNT := 8

var player: CharacterBody3D
var enemy: CharacterBody3D
var gems: Array[Node3D] = []
var hp := 5
var enemy_hp := 3
var enemies_defeated := 0
var collected := 0
var attack_cooldown := 0.0
var hurt_cooldown := 0.0
var game_over := false
var victory := false
var move_touch := Vector2.ZERO
var joystick_center := Vector2(115, 590)
var hud: Label
var quest: Label
var hint: Label
var attack_button: Button
var joystick_area := Rect2(20, 485, 210, 210)
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_player()
	_build_enemy()
	_build_gems()
	_build_camera()
	_build_hud()

func _process(delta: float) -> void:
	if game_over or victory:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	_move_player(delta)
	_move_enemy(delta)
	_check_gems()
	_update_hud()

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#172333")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a9c5e8")
	env.ambient_light_energy = 0.7
	world_env.environment = env
	add_child(world_env)
	_add_box("Dungeon floor", Vector3(0, -0.35, 0), Vector3(ROOM_SIZE, 0.7, ROOM_SIZE), Color("#59616b"))
	for x in range(-12, 13, 2):
		for z in range(-12, 13, 2):
			if (x + z) % 4 == 0:
				_add_box("Floor tile", Vector3(x, 0.015, z), Vector3(1.92, 0.035, 1.92), Color("#68727c"))
	for i in range(-13, 14, 2):
		_add_box("North wall", Vector3(i, 1.35, -13), Vector3(1.9, 2.7, 0.9), Color("#394552"))
		_add_box("South wall", Vector3(i, 1.35, 13), Vector3(1.9, 2.7, 0.9), Color("#394552"))
		_add_box("West wall", Vector3(-13, 1.35, i), Vector3(0.9, 2.7, 1.9), Color("#394552"))
		_add_box("East wall", Vector3(13, 1.35, i), Vector3(0.9, 2.7, 1.9), Color("#394552"))
	for p in [Vector3(-8,0,-7), Vector3(8,0,-7), Vector3(-8,0,7), Vector3(8,0,7), Vector3(0,0,-5), Vector3(0,0,5)]:
		_add_box("Stone pillar", p + Vector3(0,1.3,0), Vector3(1.5,2.6,1.5), Color("#465568"))
		_add_box("Pillar cap", p + Vector3(0,2.7,0), Vector3(1.9,0.25,1.9), Color("#84919c"))
	for p in [Vector3(-10,0,-10), Vector3(10,0,-10), Vector3(-10,0,10), Vector3(10,0,10)]:
		_add_box("Torch base", p + Vector3(0,0.5,0), Vector3(0.45,1,0.45), Color("#5b4638"))
		_add_sphere("Magic flame", p + Vector3(0,1.25,0), 0.28, Color("#ffb34d"))

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Miko"
	var imported_model := _add_glb_model(player, "res://assets/model_library/packs/animated-characters-protagonists/adventurer.glb", Vector3(0.85,0.85,0.85))
	if not imported_model:
		var body := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
	mesh.radius = 0.48
	mesh.height = 1.65
	body.mesh = mesh
		body.position.y = 0.83
		body.material_override = _mat(Color("#39b7a5"))
		player.add_child(body)
		var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.36
	head_mesh.height = 0.72
	head.mesh = head_mesh
		head.position = Vector3(0,1.68,-0.05)
		head.material_override = _mat(Color("#8ce5ce"))
		player.add_child(head)
	var sword := MeshInstance3D.new()
	var blade := BoxMesh.new()
	blade.size = Vector3(0.12,0.9,0.18)
	sword.mesh = blade
	sword.position = Vector3(0.52,0.9,-0.05)
	sword.rotation.z = -0.35
	sword.material_override = _mat(Color("#dbe8f0"))
	if not imported_model:
		player.add_child(sword)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.43
	shape.height = 1.6
	collision.shape = shape
	collision.position.y = 0.8
	player.add_child(collision)
	player.position = Vector3(-9,0,8)
	add_child(player)

func _build_enemy() -> void:
	enemy = CharacterBody3D.new()
	enemy.name = "Dungeon Slime"
	enemy_hp = 3
	var imported_model := _add_glb_model(enemy, "res://assets/model_library/packs/animated-characters-survivors/zombie-a.glb", Vector3(0.9,0.9,0.9))
	if not imported_model:
		var body := MeshInstance3D.new()
		var mesh := SphereMesh.new()
	mesh.radius = 0.72
	mesh.height = 1.25
	body.mesh = mesh
		body.position.y = 0.63
		body.material_override = _mat(Color("#b34b83"))
		enemy.add_child(body)
	if not imported_model:
		var eye_mat := _mat(Color("#fff1c9"))
		for x in [-0.23,0.23]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.09
		eye.mesh = eye_mesh
			eye.position = Vector3(x,0.8,-0.57)
			eye.material_override = eye_mat
			enemy.add_child(eye)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.65
	collision.shape = shape
	collision.position.y = 0.65
	enemy.add_child(collision)
	enemy.position = Vector3(8,0,-8)
	add_child(enemy)

func _add_glb_model(parent: Node3D, path: String, model_scale: Vector3) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return false
	instance.scale = model_scale
	instance.position.y = 0.0
	parent.add_child(instance)
	return true

func _build_gems() -> void:
	var spots := [Vector3(-9,0,-7),Vector3(-5,0,2),Vector3(-2,0,-9),Vector3(4,0,-8),Vector3(9,0,-2),Vector3(7,0,8),Vector3(1,0,9),Vector3(-7,0,8)]
	for p in spots:
		var gem := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.55,0.75,0.55)
		gem.mesh = mesh
		gem.position = p + Vector3(0,0.65,0)
		gem.rotation = Vector3(0.25,0.7,0.25)
		gem.material_override = _mat(Color("#68d9ff"), 0.25)
		add_child(gem)
		gems.append(gem)

func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.name = "IsometricCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.0
	camera.position = Vector3(0,19,17)
	camera.rotation_degrees = Vector3(-48,0,0)
	camera.current = true
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(28,20)
	hud.add_theme_font_size_override("font_size",25)
	hud.add_theme_color_override("font_color",Color("#ffffff"))
	layer.add_child(hud)
	quest = Label.new()
	quest.position = Vector2(28,62)
	quest.add_theme_font_size_override("font_size",19)
	quest.add_theme_color_override("font_color",Color("#b9e8ff"))
	layer.add_child(quest)
	hint = Label.new()
	hint.position = Vector2(28,108)
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_color_override("font_color",Color("#d2dbe4"))
	hint.text = "WASD / стрелки — движение   •   Пробел — удар"
	layer.add_child(hint)
	attack_button = Button.new()
	attack_button.text = "УДАР"
	attack_button.position = Vector2(1080,560)
	attack_button.size = Vector2(150,105)
	attack_button.add_theme_font_size_override("font_size",24)
	attack_button.pressed.connect(_attack)
	layer.add_child(attack_button)
	var joy := Label.new()
	joy.text = "◉"
	joy.position = joystick_center - Vector2(35,35)
	joy.add_theme_font_size_override("font_size",65)
	joy.add_theme_color_override("font_color",Color(0.8,0.9,1,0.35))
	layer.add_child(joy)
	_update_hud()

func _move_player(_delta: float) -> void:
	var input := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if move_touch.length() > 0.1:
		input = move_touch
	var dir := Vector3(input.x,0,input.y)
	player.velocity.x = dir.x * PLAYER_SPEED
	player.velocity.z = dir.y * PLAYER_SPEED
	player.move_and_slide()
	player.position.x = clampf(player.position.x,-11.8,11.8)
	player.position.z = clampf(player.position.z,-11.8,11.8)
	if dir.length() > 0.1:
		player.rotation.y = atan2(-dir.x,-dir.z)

func _move_enemy(_delta: float) -> void:
	var direction := player.global_position - enemy.global_position
	direction.y = 0
	if direction.length() > 1.45:
		direction = direction.normalized()
		enemy.velocity.x = direction.x * ENEMY_SPEED
		enemy.velocity.z = direction.z * ENEMY_SPEED
		enemy.move_and_slide()
	else:
		enemy.velocity = Vector3.ZERO
		if hurt_cooldown <= 0.0:
			hp -= 1
			hurt_cooldown = 1.0
			if hp <= 0:
				_finish(false)

func _attack() -> void:
	if game_over or victory or attack_cooldown > 0.0:
		return
	attack_cooldown = 0.55
	var distance := player.global_position.distance_to(enemy.global_position)
	if distance < 2.7:
		enemy_hp -= 1
		if enemy_hp <= 0:
			enemies_defeated += 1
			enemy.queue_free()
			enemy = _spawn_enemy()
		_update_hud()

func _spawn_enemy() -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.name = "Dungeon Slime"
	enemy_hp = 3
	var body := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.72
	mesh.height = 1.25
	body.mesh = mesh
	body.position.y = 0.63
	body.material_override = _mat(Color("#b34b83"))
	e.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.65
	collision.shape = shape
	collision.position.y = 0.65
	e.add_child(collision)
	var spawn_points := [Vector3(10,0,10), Vector3(-10,0,-10), Vector3(10,0,-10), Vector3(-10,0,10)]
	e.position = spawn_points[enemies_defeated % spawn_points.size()]
	add_child(e)
	return e

func _check_gems() -> void:
	for gem in gems:
		if is_instance_valid(gem) and player.global_position.distance_to(gem.global_position) < 1.25:
			gem.queue_free()
			collected += 1
	if collected >= GEM_COUNT:
		_finish(true)

func _finish(won: bool) -> void:
	game_over = true
	victory = won
	hint.text = "ПОБЕДА! Портал открыт. Первая глава пройдена." if won else "Мико выбыл. Нажми кнопку перезапуска."
	var restart := Button.new()
	restart.text = "ИГРАТЬ СНОВА"
	restart.position = Vector2(540,500)
	restart.size = Vector2(200,75)
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	get_child(get_child_count()-1).add_child(restart)

func _update_hud() -> void:
	if is_instance_valid(hud):
		hud.text = "МИКО   ♥ %d     КРИСТАЛЛЫ %d/%d     ПОБЕЖДЕНО СЛИЗНЕЙ %d" % [hp,collected,GEM_COUNT,enemies_defeated]
		quest.text = "Задание: собери кристаллы и отбейся от слизней в Забытом склепе"

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and joystick_area.has_point(event.position):
			move_touch = (event.position - joystick_center).limit_length(70) / 70.0
		elif not event.pressed:
			move_touch = Vector2.ZERO
	elif event is InputEventScreenDrag and joystick_area.has_point(event.position):
		move_touch = (event.position - joystick_center).limit_length(70) / 70.0

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _mat(color)
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = pos
	add_child(body)

func _add_sphere(label: String, pos: Vector3, radius: float, color: Color) -> void:
	var item := MeshInstance3D.new()
	item.name = label
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	item.mesh = mesh
	item.position = pos
	item.material_override = _mat(color,0.3)
	add_child(item)

func _mat(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.62
	return material

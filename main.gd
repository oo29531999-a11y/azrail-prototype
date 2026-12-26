extends Node3D

## Builds the playable Half-Life 2 inspired industrial tunnel arena and runs the prototype

const PLAYER_SCRIPT = preload("res://azrail_player.gd")
const ENEMY_SCRIPT = preload("res://enemy.gd")
const LEVEL_SCRIPT = preload("res://level_sector_01.gd")
const RADIAL_HUD_SCRIPT = preload("res://radial_hud.gd")
const AZRAIL_MODEL = preload("res://azrail_after.glb")

@export var mouse_sensitivity: float = 0.003

var player: CharacterBody3D
var camera_pivot: Node3D
var camera_3d: Camera3D
var hud_label: Label
var radial_hud: Control
var combo_label: Label
var boss_label: Label
var boss_bar_bg: ColorRect
var boss_bar_fill: ColorRect
var pickup_banner: Control
var pickup_title: Label
var pickup_sub: Label
var pickup_banner_timer: float = 0.0
var pickup_banner_progress: float = 0.0
var implant_pickup: Node3D = null
var boss_ref: Node3D = null
var controls_label: Label
var crosshair: ColorRect
var start_menu: Control
var game_started: bool = false

# Visual combat FX
var slash_arc: MeshInstance3D
var slash_mat: StandardMaterial3D
var slash_timer: float = 0.0
var slash_duration: float = 0.18
var muzzle_flash: MeshInstance3D
var muzzle_timer: float = 0.0
var shake_amount: float = 0.0
var tracers: Array[Dictionary] = []

var wave: int = 1
var enemies_alive: int = 0
var kills: int = 0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_environment()
	_build_arena()
	_build_player()
	_build_hud()
	_build_start_menu()
	_spawn_sector_enemies()
	# Keep game paused cleanly behind the Start Menu until player clicks НАЧАТЬ!
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if not game_started:
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
			_on_start_pressed()
		return
	if event.is_action_pressed("restart_game"):
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pivot.rotation.x = clampf(
			camera_pivot.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-38.0),
			deg_to_rad(22.0)
		)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)


func _process(delta: float) -> void:
	# Lock camera pivot cleanly + safety floor check
	if player:
		if player.global_position.y < -5.0:
			player.global_position = Vector3(0.0, 0.2, 18.0)
			player.velocity = Vector3.ZERO
		var shake_offset := Vector3.ZERO
		if shake_amount > 0.001:
			shake_offset = Vector3(
				randf_range(-shake_amount, shake_amount),
				randf_range(-shake_amount, shake_amount),
				0.0
			)
			shake_amount = move_toward(shake_amount, 0.0, 2.5 * delta)
		camera_pivot.global_position = player.get_global_transform_interpolated().origin + Vector3(0.0, 1.58, 0.0) + shake_offset

	# Animate sleek curved glowing slash arc (keep Y thin at 0.06!)
	if slash_timer > 0.0 and slash_arc:
		slash_timer -= delta
		var p: float = 1.0 - (slash_timer / maxf(slash_duration, 0.01))
		slash_arc.scale = Vector3(lerpf(0.72, 1.28, p), 0.06, lerpf(0.72, 1.20, p))
		slash_mat.albedo_color.a = clampf(1.0 - p, 0.0, 1.0)
		slash_mat.emission_energy_multiplier = lerpf(6.5, 0.5, p)
		if slash_timer <= 0.0:
			slash_arc.visible = false

	# Muzzle flash fade
	if muzzle_timer > 0.0 and muzzle_flash:
		muzzle_timer -= delta
		if muzzle_timer <= 0.0:
			muzzle_flash.visible = false

	# Show Boss HP bar only when Azrail actually reaches the Boss Courtyard (after 10 rooms!)
	if boss_ref and is_instance_valid(boss_ref) and player:
		var near_boss: bool = player.global_position.distance_to(boss_ref.global_position) < 38.0
		if boss_label: boss_label.visible = near_boss
		if boss_bar_bg: boss_bar_bg.visible = near_boss
		if boss_bar_fill: boss_bar_fill.visible = near_boss

	# Update dynamic AK crosshair recoil spread
	if radial_hud and player:
		radial_hud.set_recoil(player.recoil_amount)

	# Smooth slide-in / hold / slide-out animated Achievement card!
	if pickup_banner and pickup_banner_timer > 0.0:
		pickup_banner_timer -= delta
		pickup_banner.visible = true
		var show_target: float = 1.0 if pickup_banner_timer > 0.55 else 0.0
		pickup_banner_progress = move_toward(pickup_banner_progress, show_target, 4.5 * delta)
		var ease_p: float = 1.0 - pow(1.0 - pickup_banner_progress, 3.0)
		pickup_banner.position.y = lerpf(-130.0, 74.0, ease_p)
		if pickup_banner_timer <= 0.0:
			pickup_banner.visible = false

	# Animate pulsing biomechanical Heart pickup (double-thump lub-dub beat!)
	if implant_pickup and is_instance_valid(implant_pickup):
		implant_pickup.rotate_y(1.8 * delta)
		var t_s: float = float(Time.get_ticks_msec()) * 0.0045
		var beat: float = 1.0 + maxf(0.0, sin(t_s * 2.0)) * 0.14 + maxf(0.0, sin(t_s * 2.0 - 0.85)) * 0.09
		implant_pickup.scale = Vector3(beat, beat, beat)
		implant_pickup.position.y = 1.15 + sin(t_s * 0.8) * 0.12
		if player and player.global_position.distance_to(implant_pickup.global_position) < 2.4:
			player.install_bio_absorber_mk1()
			implant_pickup.queue_free()
			implant_pickup = null
			_show_achievement(
				"ДОСТИЖЕНИЕ: БИО-ЯДРО РЕГЕНЕРАЦИИ MK-I",
				"Имплант установлен  ·  Пассивный реген HP  ·  +25 макс. HP  ·  Быстрый рывок"
			)

	# Bullet tracers fade
	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["time"] -= delta
		if tracers[i]["time"] <= 0.0:
			var node: Node = tracers[i]["node"]
			if is_instance_valid(node):
				node.queue_free()
			tracers.remove_at(i)


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.06, 0.09, 0.14)
	smat.sky_horizon_color = Color(0.18, 0.24, 0.28)
	smat.ground_bottom_color = Color(0.05, 0.06, 0.07)
	smat.ground_horizon_color = Color(0.14, 0.18, 0.20)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.8
	env.ssil_enabled = true
	env.ssil_radius = 3.5
	env.ssil_intensity = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.27, 0.32)
	env.fog_density = 0.0065

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_color = Color(0.84, 0.90, 1.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)


func _make_static_box(pos: Vector3, size: Vector3, color: Color, metallic: float = 0.15) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.72
	mi.material_override = mat
	sb.add_child(mi)
	add_child(sb)


func _build_arena() -> void:
	var lvl: Node3D = LEVEL_SCRIPT.new()
	add_child(lvl)
	lvl.build()


func _build_player() -> void:
	player = PLAYER_SCRIPT.new()
	# Spawn cleanly in Room 1 (facing straight down -Z toward the winding East wing!)
	player.position = Vector3(0.0, 0.1, 18.0)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	player.add_child(col)

	var mesh_root := Node3D.new()
	mesh_root.name = "MeshRoot"
	mesh_root.rotation.y = PI # Start facing straight down Sector-01 tunnel (-Z) toward enemies & boss!
	player.add_child(mesh_root)

	# FIX: Blender -Y exports to Godot +Z, so rotation.y = 0 faces FORWARD!
	var model: Node3D = AZRAIL_MODEL.instantiate()
	model.rotation.y = 0.0
	mesh_root.add_child(model)

	# Sabre slash hitbox (in front along +Z) — mask 4 matches enemy collision_layer, covers torso + head!
	var hb := Area3D.new()
	hb.position = Vector3(0.0, 1.25, 1.45)
	hb.collision_layer = 0
	hb.collision_mask = 4
	var hcol := CollisionShape3D.new()
	var hbs := BoxShape3D.new()
	hbs.size = Vector3(2.8, 2.0, 2.6)
	hcol.shape = hbs
	hb.add_child(hcol)
	mesh_root.add_child(hb)

	# Sleek, razor-thin glowing slash arc crescent (never obscures Azrail!)
	slash_arc = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.18
	tor.outer_radius = 1.36
	tor.rings = 28
	tor.ring_segments = 8
	slash_arc.mesh = tor
	slash_arc.position = Vector3(0.0, 1.12, 0.85)
	slash_arc.scale = Vector3(1.0, 0.06, 1.0)
	slash_arc.visible = false
	slash_mat = StandardMaterial3D.new()
	slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slash_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.78)
	slash_mat.emission_enabled = true
	slash_mat.emission = Color(0.25, 1.0, 0.58)
	slash_mat.emission_energy_multiplier = 4.5
	slash_arc.material_override = slash_mat
	mesh_root.add_child(slash_arc)

	# Also move the AK muzzle marker to exact front of aimed rifle
	var muzzle := Marker3D.new()
	muzzle.position = Vector3(0.30, 1.28, 1.15)
	mesh_root.add_child(muzzle)

	muzzle_flash = MeshInstance3D.new()
	var ms := SphereMesh.new()
	ms.radius = 0.16
	ms.height = 0.32
	muzzle_flash.mesh = ms
	muzzle_flash.position = muzzle.position
	muzzle_flash.visible = false
	var mf_mat := StandardMaterial3D.new()
	mf_mat.albedo_color = Color(1.0, 0.85, 0.35)
	mf_mat.emission_enabled = true
	mf_mat.emission = Color(1.0, 0.72, 0.2)
	mf_mat.emission_energy_multiplier = 8.0
	muzzle_flash.material_override = mf_mat
	mesh_root.add_child(muzzle_flash)

	# Lock camera pivot cleanly with ZERO physics-interpolation smear/lag
	camera_pivot = Node3D.new()
	camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera_pivot.position = player.position + Vector3(0.0, 1.55, 0.0)
	add_child(camera_pivot)

	var spring := SpringArm3D.new()
	spring.spring_length = 4.8
	spring.margin = 0.35
	spring.collision_mask = 1 # Only collide with static arena walls, never enemies/player!
	spring.add_excluded_object(player.get_rid())
	camera_pivot.add_child(spring)

	camera_3d = Camera3D.new()
	camera_3d.fov = 68.0
	camera_3d.near = 0.20
	camera_3d.far = 420.0
	spring.add_child(camera_3d)

	# Wire exports & signals
	player.camera_pivot = camera_pivot
	player.camera_3d = camera_3d
	player.mesh_root = mesh_root
	player.visual_model = model
	player.sabre_hitbox = hb
	player.ak_muzzle = muzzle
	player.stats_changed.connect(_on_stats_changed)
	player.combo_changed.connect(_on_combo_changed)
	player.enemy_hit.connect(_on_enemy_hit)
	player.slash_started.connect(_on_slash_started)
	player.head_impaled.connect(_on_head_impaled)
	player.ak_fired.connect(_on_ak_fired)
	player.camera_shake.connect(_on_camera_shake)

	add_child(player)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	radial_hud = RADIAL_HUD_SCRIPT.new()
	canvas.add_child(radial_hud)

	# Only shown as death banner when HP reaches 0
	hud_label = Label.new()
	hud_label.position = Vector2(360, 300)
	hud_label.add_theme_font_size_override("font_size", 32)
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.30))
	hud_label.visible = false
	canvas.add_child(hud_label)

	controls_label = Label.new()
	controls_label.visible = false # Hidden per user request for a clean screen
	canvas.add_child(controls_label)

	combo_label = Label.new()
	combo_label.position = Vector2(980, 90)
	combo_label.add_theme_font_size_override("font_size", 42)
	combo_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.65))
	combo_label.text = ""
	canvas.add_child(combo_label)

	# Boss health bar (top center, shown during boss fight)
	boss_label = Label.new()
	boss_label.position = Vector2(500, 18)
	boss_label.add_theme_font_size_override("font_size", 18)
	boss_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.30))
	boss_label.visible = false
	canvas.add_child(boss_label)

	boss_bar_bg = ColorRect.new()
	boss_bar_bg.position = Vector2(490, 44)
	boss_bar_bg.size = Vector2(480, 14)
	boss_bar_bg.color = Color(0.12, 0.06, 0.06, 0.85)
	boss_bar_bg.visible = false
	canvas.add_child(boss_bar_bg)

	boss_bar_fill = ColorRect.new()
	boss_bar_fill.position = Vector2(492, 46)
	boss_bar_fill.size = Vector2(476, 10)
	boss_bar_fill.color = Color(0.95, 0.22, 0.16)
	boss_bar_fill.visible = false
	canvas.add_child(boss_bar_fill)

	# Stylish animated Achievement / Bio-Implant Unlock Card (slides smoothly from top!)
	pickup_banner = PanelContainer.new()
	pickup_banner.position = Vector2(360, -130)
	pickup_banner.size = Vector2(560, 86)
	pickup_banner.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.10, 0.94)
	sb.border_color = Color(0.28, 0.98, 0.62)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20; sb.content_margin_right = 20
	sb.content_margin_top = 12; sb.content_margin_bottom = 12
	pickup_banner.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	var badge := ColorRect.new()
	badge.custom_minimum_size = Vector2(46, 46)
	badge.color = Color(0.92, 0.18, 0.24)
	hbox.add_child(badge)

	var vbox := VBoxContainer.new()
	pickup_title = Label.new()
	pickup_title.add_theme_font_size_override("font_size", 20)
	pickup_title.add_theme_color_override("font_color", Color(0.38, 1.0, 0.68))
	pickup_sub = Label.new()
	pickup_sub.add_theme_font_size_override("font_size", 14)
	pickup_sub.add_theme_color_override("font_color", Color(0.84, 0.92, 0.88))
	vbox.add_child(pickup_title)
	vbox.add_child(pickup_sub)
	hbox.add_child(vbox)
	pickup_banner.add_child(hbox)
	canvas.add_child(pickup_banner)

	crosshair = ColorRect.new()
	crosshair.size = Vector2(6, 6)
	crosshair.position = Vector2(637, 357)
	crosshair.color = Color(0.95, 1.0, 0.90, 0.85)
	crosshair.visible = (int(player.current_weapon) == 2)
	canvas.add_child(crosshair)

	_on_stats_changed(player.hp, player.max_hp, player.bio_energy, player.max_bio_energy, player.ak_ammo_current, int(player.current_weapon))


func _build_start_menu() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	start_menu = ColorRect.new()
	start_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_menu.color = Color(0.03, 0.05, 0.07, 0.78)
	layer.add_child(start_menu)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 0)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.06, 0.09, 0.12, 0.96)
	csb.border_color = Color(0.26, 0.95, 0.60)
	csb.set_border_width_all(2)
	csb.set_corner_radius_all(12)
	csb.content_margin_left = 36; csb.content_margin_right = 36
	csb.content_margin_top = 28; csb.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", csb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "AZRAIL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", Color(0.92, 0.98, 0.95))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "SECTOR-01  ·  KRIOS BIOTICS"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.32, 0.95, 0.62))
	vb.add_child(sub)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(0.22, 0.34, 0.32, 0.85)
	vb.add_child(sep)

	var hdr := Label.new()
	hdr.text = "УПРАВЛЕНИЕ"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(0.84, 0.92, 0.90))
	vb.add_child(hdr)

	var keys_box := GridContainer.new()
	keys_box.columns = 2
	keys_box.add_theme_constant_override("h_separation", 28)
	keys_box.add_theme_constant_override("v_separation", 7)
	vb.add_child(keys_box)

	var bindings: Array = [
		["WASD", "Ходьба"],
		["Shift", "Бег"],
		["Space", "Прыжок (в воздухе ЛКМ — удар вниз)"],
		["Ctrl", "Приседание"],
		["C / Alt", "Рывок-уклонение"],
		["1", "Сабля (убирается в ножны вне боя)"],
		["ЛКМ (сабля)", "Комбо ×5 (5-й удар — казнь в голову)"],
		["ПКМ (сабля)", "Тяжёлый удар"],
		["2", "Калаш (прицел с отдачей)"],
		["ЛКМ (калаш)", "Стрельба очередью"],
		["F", "Био-лечение (за биоэнергию)"],
		["R", "Начать заново"],
		["Esc", "Показать / скрыть курсор"],
	]
	for pair in bindings:
		var kl := Label.new()
		kl.text = pair[0]
		kl.add_theme_font_size_override("font_size", 15)
		kl.add_theme_color_override("font_color", Color(0.35, 0.98, 0.66))
		kl.custom_minimum_size = Vector2(140, 0)
		keys_box.add_child(kl)

		var dl := Label.new()
		dl.text = pair[1]
		dl.add_theme_font_size_override("font_size", 15)
		dl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.92))
		keys_box.add_child(dl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vb.add_child(spacer)

	var btn := Button.new()
	btn.text = "НАЧАТЬ"
	btn.custom_minimum_size = Vector2(280, 54)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 24)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.16, 0.68, 0.42)
	bsb.set_corner_radius_all(8)
	var bsb_h := StyleBoxFlat.new()
	bsb_h.bg_color = Color(0.24, 0.85, 0.54)
	bsb_h.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", bsb)
	btn.add_theme_stylebox_override("hover", bsb_h)
	btn.add_theme_stylebox_override("pressed", bsb_h)
	btn.add_theme_color_override("font_color", Color(0.03, 0.06, 0.05))
	btn.pressed.connect(_on_start_pressed)
	vb.add_child(btn)
	btn.grab_focus()


func _on_start_pressed() -> void:
	if game_started:
		return
	game_started = true
	if start_menu:
		start_menu.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _spawn_sector_enemies() -> void:
	# Placed precisely across the winding 3D multi-level facility (R2..R10 + Upper Deck + Boss Courtyard!)
	# Class: 0=BRAWLER, 1=LEAPER (knife jumper), 2=GUNNER (AK/shotgun), 3=ELITE (rare plasma cannon)
	var spawns: Array = [
		[Vector3( 1.5, 0.2,  -4.0), 0],   # R2: Tech Junction
		[Vector3(16.0, 0.2,  -4.0), 1],   # R3: Bio-Lab East (before shutter)
		[Vector3(28.0, 0.2,  -4.0), 2],   # R3: Gunner behind shutter
		[Vector3(44.0, 0.2,   0.0), 1],   # R4: Reactor Atrium base
		[Vector3(44.0, 3.2, -26.0), 2],   # R5: Upper Catwalk Deck
		[Vector3(41.0, 3.2, -46.0), 3],   # R6: Upper Hub RARE ELITE plasma!
		[Vector3(48.0, 3.2, -50.0), 1],   # R6: Leaper
		[Vector3(16.5, 0.2, -48.0), 2],   # R7: Base of Cryo stairs
		[Vector3( 3.0, 0.2, -48.0), 0],   # R8: Bio-Furnace Core
		[Vector3(-3.0, 0.2, -70.0), 1],   # R9: Research Bay
		[Vector3( 3.5, 0.2, -72.0), 2],
		[Vector3(-4.0, 0.2, -92.0), 1],   # R10: Pre-Boss Vestibule
		[Vector3( 4.0, 0.2, -92.0), 2],
		[Vector3( 0.0, 0.2, -96.0), 3],   # R10: RARE ELITE guard!
	]
	for item in spawns:
		var e: CharacterBody3D = ENEMY_SCRIPT.new()
		e.bot_class = item[1]
		e.position = item[0]
		e.target = player
		e.died.connect(_on_enemy_died)
		e.robot_shot.connect(_on_robot_shot)
		add_child(e)
		enemies_alive += 1

	# First Boss waits in the Open Twilight Courtyard!
	var boss: CharacterBody3D = ENEMY_SCRIPT.new()
	boss.is_boss = true
	boss.boss_name = "БОСС: ОХРАННИК-ПЕРЕРЫВЩИК KB-04"
	boss.position = Vector3(0.0, 0.2, -134.0)
	boss.target = player
	boss.died.connect(_on_enemy_died)
	boss.boss_hp_changed.connect(_on_boss_hp_changed)
	boss.robot_shot.connect(_on_robot_shot)
	add_child(boss)
	boss_ref = boss
	enemies_alive += 1
	_on_boss_hp_changed(boss.max_hp, boss.max_hp, boss.boss_name)


func _spawn_wave(count: int) -> void:
	for i in count:
		var e: CharacterBody3D = ENEMY_SCRIPT.new()
		var x: float = -5.5 + (i % 4) * 3.6
		var z: float = -22.0 - (i / 4) * 4.5
		e.position = Vector3(x, 0.2, z)
		e.target = player
		e.died.connect(_on_enemy_died)
		add_child(e)
		enemies_alive += 1


func _on_enemy_died(e: Node3D) -> void:
	enemies_alive -= 1
	kills += 1
	if "is_boss" in e and e.is_boss:
		boss_ref = null
		if boss_label: boss_label.visible = false
		if boss_bar_bg: boss_bar_bg.visible = false
		if boss_bar_fill: boss_bar_fill.visible = false
		_spawn_bio_implant_drop(e.global_position + Vector3(0.0, 1.0, 0.0))
	elif enemies_alive <= 0:
		wave += 1
		_spawn_wave(min(3 + wave, 7))
	_on_stats_changed(player.hp, player.max_hp, player.bio_energy, player.max_bio_energy, player.ak_ammo_current, int(player.current_weapon))


func _on_boss_hp_changed(hp: float, max_hp: float, bname: String) -> void:
	if boss_label:
		boss_label.text = bname
		boss_label.visible = hp > 0.0
	if boss_bar_bg:
		boss_bar_bg.visible = hp > 0.0
	if boss_bar_fill:
		boss_bar_fill.visible = hp > 0.0
		boss_bar_fill.size.x = 476.0 * clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)


func _show_achievement(title: String, subtitle: String) -> void:
	if pickup_title: pickup_title.text = title
	if pickup_sub: pickup_sub.text = subtitle
	pickup_banner_timer = 5.2
	pickup_banner_progress = 0.0
	if pickup_banner:
		pickup_banner.visible = true


func _spawn_bio_implant_drop(pos: Vector3) -> void:
	# Detailed pulsing biomechanical HEART (twin crimson lobes + lower apex + steel aorta collar + bio veins!)
	implant_pickup = Node3D.new()
	implant_pickup.position = pos

	var m_flesh := StandardMaterial3D.new()
	m_flesh.albedo_color = Color(0.88, 0.14, 0.18)
	m_flesh.roughness = 0.32
	m_flesh.emission_enabled = true
	m_flesh.emission = Color(0.85, 0.12, 0.16)
	m_flesh.emission_energy_multiplier = 2.4

	var m_steel := StandardMaterial3D.new()
	m_steel.albedo_color = Color(0.28, 0.32, 0.36)
	m_steel.metallic = 0.90; m_steel.roughness = 0.25

	var m_vein := StandardMaterial3D.new()
	m_vein.albedo_color = Color(0.25, 1.0, 0.62)
	m_vein.emission_enabled = true; m_vein.emission = Color(0.22, 0.98, 0.56); m_vein.emission_energy_multiplier = 5.0

	# Left & Right upper heart chambers
	for sx in [-0.15, 0.15]:
		var lobe := MeshInstance3D.new(); var sm := SphereMesh.new()
		sm.radius = 0.21; sm.height = 0.42
		lobe.mesh = sm; lobe.position = Vector3(sx, 0.12, 0.0); lobe.material_override = m_flesh
		implant_pickup.add_child(lobe)
	# Lower tapered heart apex (inverted cone/sphere)
	var apex := MeshInstance3D.new(); var am := CylinderMesh.new()
	am.top_radius = 0.29; am.bottom_radius = 0.04; am.height = 0.42
	apex.mesh = am; apex.position = Vector3(0.0, -0.14, 0.0); apex.material_override = m_flesh
	implant_pickup.add_child(apex)
	# Metal bio-implant aortic valves & clamps on top
	var aorta := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = 0.075; cm.bottom_radius = 0.085; cm.height = 0.24
	aorta.mesh = cm; aorta.position = Vector3(0.02, 0.36, 0.0); aorta.material_override = m_steel
	implant_pickup.add_child(aorta)
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new()
	tm.inner_radius = 0.27; tm.outer_radius = 0.32
	ring.mesh = tm; ring.position = Vector3(0.0, 0.02, 0.0); ring.material_override = m_vein
	implant_pickup.add_child(ring)

	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.22, 0.28)
	l.light_energy = 3.8
	l.omni_range = 8.5
	implant_pickup.add_child(l)
	add_child(implant_pickup)

	_show_achievement(
		"БОСС ПОВЕРЖЕН: ОХРАННИК KB-04",
		"Подойди к пульсирующему био-сердцу, чтобы забрать имплант!"
	)


func _on_slash_started(step: int, is_heavy: bool) -> void:
	if not slash_arc:
		return
	slash_arc.visible = true
	slash_duration = 0.26 if is_heavy else 0.16
	slash_timer = slash_duration
	if is_heavy:
		slash_mat.albedo_color = Color(1.0, 0.42, 0.25, 0.95)
		slash_mat.emission = Color(1.0, 0.32, 0.15)
		slash_arc.rotation = Vector3(0.18, 0.0, 0.35)
	elif step == 1:
		slash_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.9)
		slash_mat.emission = Color(0.25, 1.0, 0.58)
		slash_arc.rotation = Vector3(0.08, 0.0, -0.22)
	elif step == 2:
		slash_mat.albedo_color = Color(0.32, 1.0, 0.72, 0.9)
		slash_mat.emission = Color(0.28, 1.0, 0.65)
		slash_arc.rotation = Vector3(-0.08, 0.0, 0.28)
	else:
		slash_mat.albedo_color = Color(0.55, 1.0, 0.45, 0.95)
		slash_mat.emission = Color(0.45, 1.0, 0.35)
		slash_arc.rotation = Vector3(0.32, 0.0, 0.0)


func _on_head_impaled(world_pos: Vector3) -> void:
	# Explosive spark burst right at the BioRobot's skull!
	for i in 14:
		var spark := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 0.28)
		spark.mesh = bm
		var mat := StandardMaterial3D.new()
		var is_bio: bool = (i % 2 == 0)
		mat.albedo_color = Color(0.35, 1.0, 0.65) if is_bio else Color(1.0, 0.35, 0.12)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 7.0
		spark.material_override = mat
		add_child(spark)
		spark.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), randf_range(-0.18, 0.24), randf_range(-0.22, 0.22))
		spark.rotation = Vector3(randf_range(-1.5, 1.5), randf_range(-3.1, 3.1), 0.0)
		tracers.append({"node": spark, "time": 0.26})


func _on_robot_shot(origin: Vector3, end_pos: Vector3, col: Color) -> void:
	var dist: float = origin.distance_to(end_pos)
	if dist < 0.2:
		return
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.036
	cyl.bottom_radius = 0.036
	cyl.height = dist
	beam.mesh = cyl
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = col
	tmat.emission_enabled = true
	tmat.emission = col
	tmat.emission_energy_multiplier = 6.5
	beam.material_override = tmat
	add_child(beam)
	beam.global_position = (origin + end_pos) * 0.5
	beam.look_at(end_pos, Vector3.UP)
	beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	tracers.append({"node": beam, "time": 0.11})


func _on_ak_fired(origin: Vector3, end_pos: Vector3, hit: bool) -> void:
	muzzle_flash.global_position = origin
	muzzle_flash.visible = true
	muzzle_timer = 0.055

	# Physical impact spark burst where the AK round strikes wall or robot!
	if hit:
		for i in 4:
			var sp := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(0.035, 0.035, 0.14)
			sp.mesh = bm
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(1.0, 0.82, 0.32)
			sm.emission_enabled = true; sm.emission = Color(1.0, 0.68, 0.18); sm.emission_energy_multiplier = 7.0
			sp.material_override = sm
			add_child(sp)
			sp.global_position = end_pos + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
			sp.rotation = Vector3(randf_range(-1.5, 1.5), randf_range(-3.1, 3.1), 0.0)
			tracers.append({"node": sp, "time": 0.12})

	# Fast yellow glowing tracer beam
	var dist: float = origin.distance_to(end_pos)
	if dist < 0.2:
		return
	var tracer := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.025
	cyl.height = dist
	tracer.mesh = cyl
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.9, 0.45)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.78, 0.25)
	tmat.emission_energy_multiplier = 6.0
	tracer.material_override = tmat
	add_child(tracer)
	var mid: Vector3 = (origin + end_pos) * 0.5
	tracer.global_position = mid
	tracer.look_at(end_pos, Vector3.UP)
	tracer.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	tracers.append({"node": tracer, "time": 0.06})


func _on_camera_shake(intensity: float) -> void:
	shake_amount = maxf(shake_amount, intensity)


func _on_enemy_hit(_target: Node, _dmg: float, _source: String) -> void:
	pass


func _on_combo_changed(count: int, rank: String) -> void:
	if not combo_label:
		return
	if count <= 1:
		combo_label.text = ""
	else:
		combo_label.text = "%s  x%d" % [rank, count]
		var col := Color(0.45, 1.0, 0.68)
		if rank == "S": col = Color(1.0, 0.35, 0.28)
		elif rank == "A": col = Color(1.0, 0.72, 0.25)
		elif rank == "B": col = Color(0.95, 0.95, 0.40)
		combo_label.add_theme_color_override("font_color", col)


func _on_stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, ammo: int, weapon_id: int) -> void:
	if crosshair:
		crosshair.visible = false # Replaced by dynamic 4-tick tactical crosshair in RadialHUD!
	if radial_hud:
		radial_hud.update_values(hp, max_hp, energy, max_energy, ammo, weapon_id, wave, kills)
	if hud_label:
		if hp <= 0.0:
			hud_label.text = "АЗРАИЛ ПОГИБ   |   НАЖМИ [R] ЧТОБЫ НАЧАТЬ ЗАНОВО"
			hud_label.visible = true
		else:
			hud_label.visible = false

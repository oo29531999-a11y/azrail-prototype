extends CharacterBody3D
class_name AzrailPlayer

## Natural articulated combat & movement controller for Azrail (Godot 4.8, 3rd person slasher)
## Real hip + knee + shoulder + elbow bends for fluid human walk/run/jump/landing!
## Weapon 1: Sabre (4-hit ground combo + aerial plunge slam + heavy finisher + Style Rank!)
## Weapon 2: AK / Kalash (camera-locked aim, smooth backward walk & strafe, zero jitter!)

@export_group("Movement")
@export var walk_speed: float = 4.2
@export var run_speed: float = 7.8
@export var ak_move_speed: float = 4.0
@export var rotation_speed: float = 14.0
@export var gravity: float = 25.0
@export var jump_velocity: float = 9.8
@export var coyote_time: float = 0.14
@export var dash_speed: float = 23.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.42

@export_group("Sabre Combos")
@export var combo_window: float = 1.05
@export var style_timeout: float = 3.5
@export var attack_lunge_speed: float = 6.2
@export var light_damages: Array[float] = [18.0, 22.0, 28.0, 36.0]
@export var heavy_damage: float = 58.0
@export var air_slam_damage: float = 52.0

@export_group("AK")
@export var ak_damage: float = 16.0
@export var ak_fire_rate: float = 0.105
@export var ak_range: float = 48.0
@export var ak_ammo_max: int = 30
@export var ak_ammo_current: int = 30

@export_group("Bio-Energy")
@export var max_hp: float = 100.0
@export var max_bio_energy: float = 100.0
@export var energy_per_kill: float = 25.0
@export var heal_cost: float = 25.0
@export var heal_amount: float = 30.0

@export_group("References")
@export var camera_pivot: Node3D
@export var camera_3d: Camera3D
@export var mesh_root: Node3D
@export var visual_model: Node3D
@export var sabre_hitbox: Area3D
@export var ak_muzzle: Marker3D

enum Weapon { SABRE = 1, AK = 2 }
enum State { LOCOMOTION, ATTACK_LIGHT, ATTACK_HEAVY, SABRE_FINISHER, AIR_SLAM, DASH, DEAD }

var current_weapon: Weapon = Weapon.SABRE
var state: State = State.LOCOMOTION
var hp: float = 100.0
var bio_energy: float = 50.0
var has_regen_core: bool = false

# Combo & style counter
var combo_step: int = 0
var combo_queued: bool = false
var combo_count: int = 0
var style_timer: float = 0.0
var state_timer: float = 0.0
var state_duration: float = 0.28
var combo_reset_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_direction: Vector3 = Vector3.FORWARD
var fire_cd_timer: float = 0.0
var hit_targets: Array[Node] = []

# Jump & landing feel
var coyote_timer: float = 0.0
var was_on_floor: bool = true
var land_squash: float = 0.0

# Articulated joint pivots from azrail_after.glb (hips + knees + shoulders + elbows!)
var p_leg_l: Node3D
var p_knee_l: Node3D
var p_leg_r: Node3D
var p_knee_r: Node3D
var p_arm_l: Node3D
var p_elbow_l: Node3D
var p_arm_r: Node3D
var p_elbow_r: Node3D
var sabre_node: Node3D
var sabre_rest_pos: Vector3 = Vector3.ZERO
var sabre_rest_rot: Vector3 = Vector3.ZERO
var sabre_sheathed: bool = true
var combat_calm_timer: float = 10.0
var draw_anim_timer: float = 0.0
var draw_anim_duration: float = 0.72
var draw_mode: int = 0 # 0=none, 1=unsheathing, -1=sheathing
var scabbard_node: Node3D
var sabre_in_scabbard: MeshInstance3D
var draw_blade_mesh: Node3D
var ak_node: Node3D

var rest_leg_l: Vector3 = Vector3.ZERO
var rest_knee_l: Vector3 = Vector3.ZERO
var rest_leg_r: Vector3 = Vector3.ZERO
var rest_knee_r: Vector3 = Vector3.ZERO
var rest_arm_l: Vector3 = Vector3.ZERO
var rest_elbow_l: Vector3 = Vector3.ZERO
var rest_arm_r: Vector3 = Vector3.ZERO
var rest_elbow_r: Vector3 = Vector3.ZERO
var base_model_pos: Vector3 = Vector3.ZERO
var base_model_rot: Vector3 = Vector3.ZERO

# Smooth natural animation state
var gait_phase: float = 0.0
var move_blend: float = 0.0
var sprint_blend: float = 0.0
var idle_time: float = 0.0
var recoil_amount: float = 0.0
var hitstop_timer: float = 0.0
var is_sprinting: bool = false
var is_crouching: bool = false
var crouch_blend: float = 0.0
var body_col_node: CollisionShape3D
var body_cap: CapsuleShape3D

var finisher_target: Node3D = null
var finisher_impale_done: bool = false

signal stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, ammo: int, weapon_id: int)
signal combo_changed(count: int, rank: String)
signal enemy_hit(target: Node, damage: float, source: String)
signal slash_started(combo_step: int, is_heavy: bool)
signal head_impaled(world_pos: Vector3)
signal ak_fired(origin: Vector3, end_pos: Vector3, hit_something: bool)
signal camera_shake(intensity: float)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	hp = max_hp
	if visual_model:
		base_model_pos = visual_model.position
		base_model_rot = visual_model.rotation
		p_leg_l = _find_node(visual_model, "Pivot_Leg_L")
		p_knee_l = _find_node(visual_model, "Pivot_Knee_L")
		p_leg_r = _find_node(visual_model, "Pivot_Leg_R")
		p_knee_r = _find_node(visual_model, "Pivot_Knee_R")
		p_arm_l = _find_node(visual_model, "Pivot_Arm_L")
		p_elbow_l = _find_node(visual_model, "Pivot_Elbow_L")
		p_arm_r = _find_node(visual_model, "Pivot_Arm_R")
		p_elbow_r = _find_node(visual_model, "Pivot_Elbow_R")
		sabre_node = _find_node(visual_model, "After_Sabre_Root")
		ak_node = _find_node(visual_model, "After_AK_Root")
		if sabre_node:
			sabre_rest_pos = sabre_node.position
			sabre_rest_rot = sabre_node.rotation
		if p_leg_l: rest_leg_l = p_leg_l.rotation
		if p_knee_l: rest_knee_l = p_knee_l.rotation
		if p_leg_r: rest_leg_r = p_leg_r.rotation
		if p_knee_r: rest_knee_r = p_knee_r.rotation
		if p_arm_l: rest_arm_l = p_arm_l.rotation
		if p_elbow_l: rest_elbow_l = p_elbow_l.rotation
		if p_arm_r: rest_arm_r = p_arm_r.rotation
		if p_elbow_r: rest_elbow_r = p_elbow_r.rotation
	_build_scabbard()
	# Cache body collision capsule for smooth crouching under low pipes/beams
	for ch in get_children():
		if ch is CollisionShape3D and ch.shape is CapsuleShape3D:
			body_col_node = ch
			body_cap = ch.shape
			break
	_apply_weapon_visibility()
	if sabre_hitbox:
		sabre_hitbox.monitoring = false
		sabre_hitbox.body_entered.connect(_on_sabre_body_entered)
		sabre_hitbox.area_entered.connect(_on_sabre_area_entered)
	_emit_stats()
	combo_changed.emit(0, "")


func _find_node(root: Node, target_name: String) -> Node3D:
	if root.name == target_name and root is Node3D:
		return root
	for child in root.get_children():
		var found: Node3D = _find_node(child, target_name)
		if found:
			return found
	return null


func _build_scabbard() -> void:
	if not visual_model:
		return
	# Sleek dark leather/steel sabre scabbard (ножны) slung at Azrail's left hip
	scabbard_node = Node3D.new()
	scabbard_node.position = Vector3(-0.22, 0.90, -0.04)
	scabbard_node.rotation_degrees = Vector3(48.0, 0.0, 12.0)
	visual_model.add_child(scabbard_node)

	var body := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.032, 0.96, 0.056)
	body.mesh = bx
	body.position = Vector3(0.0, -0.34, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.08, 0.09, 0.11)
	smat.metallic = 0.55
	smat.roughness = 0.42
	body.material_override = smat
	scabbard_node.add_child(body)

	# Dedicated visible hilt + blade seated at exact scabbard axis (seamless slide, ZERO teleport!)
	sabre_in_scabbard = MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.040, 0.20, 0.048)
	sabre_in_scabbard.mesh = hbm
	sabre_in_scabbard.position = Vector3(0.0, 0.20, 0.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.76, 0.58, 0.26)
	hmat.metallic = 0.90
	hmat.roughness = 0.28
	sabre_in_scabbard.material_override = hmat
	scabbard_node.add_child(sabre_in_scabbard)

	# Sleek curved sliding proxy sabre matching the real held weapon (brass guard + pointed curved blade!)
	draw_blade_mesh = Node3D.new()
	draw_blade_mesh.visible = false
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.82, 0.87, 0.93); bm.metallic = 0.96; bm.roughness = 0.14
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0.32, 1.0, 0.62)
	em.emission_enabled = true; em.emission = Color(0.28, 1.0, 0.58); em.emission_energy_multiplier = 2.2
	# Crossguard + handle
	var db_g := MeshInstance3D.new(); var dgm := BoxMesh.new(); dgm.size = Vector3(0.11, 0.018, 0.08)
	db_g.mesh = dgm; db_g.position = Vector3(0, 0.06, 0); db_g.material_override = hmat
	draw_blade_mesh.add_child(db_g)
	var db_h := MeshInstance3D.new(); var dhm := CylinderMesh.new()
	dhm.top_radius = 0.016; dhm.bottom_radius = 0.018; dhm.height = 0.19
	db_h.mesh = dhm; db_h.position = Vector3(0, -0.04, 0); db_h.material_override = smat
	draw_blade_mesh.add_child(db_h)
	# Curved tapered blade segments
	for si in 3:
		var seg := MeshInstance3D.new(); var sbm := BoxMesh.new()
		sbm.size = Vector3(0.012, 0.28, 0.040 - float(si) * 0.005)
		seg.mesh = sbm
		seg.position = Vector3(0, 0.20 + float(si) * 0.26, float(si * si) * 0.018)
		seg.rotation_degrees = Vector3(float(si) * 7.5, 0, 0)
		seg.material_override = bm
		draw_blade_mesh.add_child(seg)
		var ed := MeshInstance3D.new(); var ebm := BoxMesh.new()
		ebm.size = Vector3(0.005, 0.27, 0.008)
		ed.mesh = ebm
		ed.position = seg.position + Vector3(0, 0, -0.020)
		ed.rotation_degrees = seg.rotation_degrees
		ed.material_override = em
		draw_blade_mesh.add_child(ed)
	# Pointed sabre tip
	var stip := MeshInstance3D.new(); var stm := PrismMesh.new(); stm.size = Vector3(0.028, 0.18, 0.012)
	stip.mesh = stm; stip.position = Vector3(0, 0.94, 0.11); stip.rotation_degrees = Vector3(18, 90, 0); stip.material_override = bm
	draw_blade_mesh.add_child(stip)
	add_child(draw_blade_mesh)
	draw_blade_mesh.top_level = true


func _apply_weapon_visibility() -> void:
	var show_hand_sabre: bool = (current_weapon == Weapon.SABRE and not sabre_sheathed)
	if sabre_node: sabre_node.visible = show_hand_sabre
	if sabre_in_scabbard: sabre_in_scabbard.visible = not show_hand_sabre
	if ak_node: ak_node.visible = (current_weapon == Weapon.AK)
	_emit_stats()


func _has_nearby_enemy(rng: float = 9.5) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and is_instance_valid(e) and not ("is_dead" in e and e.is_dead):
			if global_position.distance_to(e.global_position) < rng:
				return true
	return false


func _unsheathe_sabre() -> void:
	if not sabre_sheathed and draw_mode != -1:
		return
	sabre_sheathed = false
	draw_mode = 1
	draw_anim_timer = draw_anim_duration
	if sabre_node: sabre_node.visible = false
	if sabre_in_scabbard: sabre_in_scabbard.visible = false
	if draw_blade_mesh: draw_blade_mesh.visible = true
	camera_shake.emit(0.04)


func _sheathe_sabre() -> void:
	if sabre_sheathed and draw_mode != 1:
		return
	draw_mode = -1
	draw_anim_timer = draw_anim_duration
	if sabre_node: sabre_node.visible = false
	if sabre_in_scabbard: sabre_in_scabbard.visible = false
	if draw_blade_mesh: draw_blade_mesh.visible = true


func _switch_weapon(w: Weapon) -> void:
	if current_weapon == w or state == State.DEAD:
		return
	current_weapon = w
	_set_sabre_active(false)
	combo_queued = false
	combo_step = 0
	if state in [State.ATTACK_LIGHT, State.ATTACK_HEAVY, State.SABRE_FINISHER, State.AIR_SLAM]:
		state = State.LOCOMOTION
	if sabre_node:
		sabre_node.position = sabre_rest_pos
		sabre_node.rotation = sabre_rest_rot
	_build_scabbard()
	# Cache body collision capsule for smooth crouching under low pipes/beams
	for ch in get_children():
		if ch is CollisionShape3D and ch.shape is CapsuleShape3D:
			body_col_node = ch
			body_cap = ch.shape
			break
	_apply_weapon_visibility()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if has_regen_core and hp < max_hp:
		hp = minf(hp + 3.5 * delta, max_hp)
		_emit_stats()

	idle_time += delta
	_update_timers(delta)

	var on_floor_now: bool = is_on_floor()
	if on_floor_now:
		coyote_timer = coyote_time
		if not was_on_floor:
			land_squash = 1.0 # Crisp landing dip!
			if state == State.AIR_SLAM:
				_finish_air_slam()
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
		velocity.y -= gravity * delta
	was_on_floor = on_floor_now

	if Input.is_action_just_pressed("weapon_1"):
		_switch_weapon(Weapon.SABRE)
	elif Input.is_action_just_pressed("weapon_2"):
		_switch_weapon(Weapon.AK)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir: Vector3 = _get_camera_relative_dir(input_dir)
	var want_crouch: bool = Input.is_action_pressed("crouch") and on_floor_now
	is_crouching = want_crouch or (is_crouching and _has_low_ceiling())
	_update_crouch_collider(delta)
	is_sprinting = (
		not is_crouching
		and current_weapon == Weapon.SABRE
		and Input.is_action_pressed("sprint")
		and move_dir.length_squared() > 0.001
	)

	if Input.is_action_just_pressed("bio_heal"):
		_try_bio_heal()

	# JUMP (Space) with coyote time!
	if Input.is_action_just_pressed("jump") and coyote_timer > 0.0 and state != State.DEAD:
		_set_sabre_active(false)
		combo_queued = false
		velocity.y = jump_velocity
		coyote_timer = 0.0
		if state in [State.ATTACK_LIGHT, State.ATTACK_HEAVY]:
			state = State.LOCOMOTION

	# Dash-cancel (C or Alt)
	if Input.is_action_just_pressed("dash") and dash_cd_timer <= 0.0 and state != State.DASH:
		_start_dash(move_dir)

	# Auto-sheathe / smooth sliding draw based on combat proximity & recent attacks!
	if draw_anim_timer > 0.0:
		draw_anim_timer -= delta
		if draw_anim_timer <= 0.0:
			if draw_blade_mesh: draw_blade_mesh.visible = false
			if draw_mode == -1:
				sabre_sheathed = true
			draw_mode = 0
			_apply_weapon_visibility()
	var enemy_close: bool = _has_nearby_enemy(9.5)
	if current_weapon == Weapon.SABRE:
		if enemy_close or state in [State.ATTACK_LIGHT, State.ATTACK_HEAVY, State.SABRE_FINISHER, State.AIR_SLAM]:
			combat_calm_timer = 0.0
			if sabre_sheathed and draw_mode != 1:
				_unsheathe_sabre()
		else:
			combat_calm_timer += delta
			if combat_calm_timer >= 3.2 and not sabre_sheathed and draw_mode != -1 and state == State.LOCOMOTION:
				_sheathe_sabre()

	match state:
		State.LOCOMOTION:
			_process_locomotion(move_dir, delta)
			if current_weapon == Weapon.SABRE:
				if Input.is_action_just_pressed("attack_light"):
					if not on_floor_now:
						_start_air_slam(move_dir)
					else:
						_start_light_attack(move_dir)
				elif Input.is_action_just_pressed("attack_heavy"):
					if not on_floor_now:
						_start_air_slam(move_dir)
					else:
						_start_heavy_attack(move_dir)
			else:
				if Input.is_action_pressed("attack_light") and fire_cd_timer <= 0.0:
					_fire_ak()

		State.ATTACK_LIGHT:
			# Queue next combo hit OR auto-trigger cinematic Head-Impale Finisher after Hit 4!
			if Input.is_action_just_pressed("attack_light"):
				combo_queued = true
			_process_attack_motion(delta)
			var progress: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			_set_sabre_active(progress >= 0.22 and progress <= 0.82)
			if state_timer <= 0.0:
				_set_sabre_active(false)
				if combo_queued:
					combo_queued = false
					if combo_step >= light_damages.size():
						_start_sabre_finisher(move_dir)
					else:
						_start_light_attack(move_dir)
				else:
					state = State.LOCOMOTION
					combo_reset_timer = combo_window

		State.ATTACK_HEAVY:
			_process_attack_motion(delta)
			var progress: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			_set_sabre_active(progress >= 0.34 and progress <= 0.84)
			if state_timer <= 0.0:
				_set_sabre_active(false)
				state = State.LOCOMOTION
				combo_step = 0

		State.SABRE_FINISHER:
			_process_attack_motion(delta)
			var p: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			# Auto-close distance toward locked robot so the blade visibly drives straight INTO its head!
			if finisher_target and is_instance_valid(finisher_target):
				var to_e: Vector3 = finisher_target.global_position - global_position
				to_e.y = 0.0
				var dist_e: float = to_e.length()
				if dist_e > 0.05:
					_face_dir_instant(to_e.normalized())
				if p >= 0.30 and p <= 0.54 and dist_e > 1.35:
					velocity.x = to_e.normalized().x * 16.0
					velocity.z = to_e.normalized().z * 16.0
				elif p >= 0.54 and not finisher_impale_done:
					finisher_impale_done = true
					_execute_head_impale(finisher_target)
			elif p >= 0.54 and not finisher_impale_done:
				finisher_impale_done = true
				_set_sabre_active(true)
			if state_timer <= 0.0:
				_set_sabre_active(false)
				finisher_target = null
				finisher_impale_done = false
				if draw_blade_mesh: draw_blade_mesh.visible = false
				if sabre_node:
					sabre_node.visible = (current_weapon == Weapon.SABRE and not sabre_sheathed)
					sabre_node.position = sabre_rest_pos
					sabre_node.rotation = sabre_rest_rot
				state = State.LOCOMOTION
				combo_step = 0

		State.AIR_SLAM:
			# Plunge fast straight down-forward with sabre extended!
			velocity.y = minf(velocity.y - 42.0 * delta, -16.0)
			_set_sabre_active(true)

		State.DASH:
			velocity.x = dash_direction.x * dash_speed
			velocity.z = dash_direction.z * dash_speed
			if state_timer <= 0.0:
				state = State.LOCOMOTION

	# Update muzzle flash position to follow aimed AK barrel tip when equipped
	if ak_muzzle and current_weapon == Weapon.AK and ak_node:
		ak_muzzle.global_position = ak_node.global_position + (ak_node.global_basis.y.normalized() * 0.56)

	_update_natural_animation(delta)
	move_and_slide()


func _update_natural_animation(delta: float) -> void:
	if not visual_model:
		return

	recoil_amount = move_toward(recoil_amount, 0.0, 7.5 * delta)
	land_squash = move_toward(land_squash, 0.0, 6.5 * delta)

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var horiz_speed: float = horiz_vel.length()
	var on_floor_now: bool = is_on_floor()

	var target_move_blend: float = clampf(horiz_speed / walk_speed, 0.0, 1.0)
	var target_sprint_blend: float = 1.0 if is_sprinting else 0.0
	move_blend = move_toward(move_blend, target_move_blend, 7.0 * delta)
	sprint_blend = move_toward(sprint_blend, target_sprint_blend, 6.0 * delta)

	# Forward vs backward stride sign relative to facing (zero awkward flip!)
	var stride_sign: float = 1.0
	if horiz_speed > 0.25:
		var fwd_dot: float = horiz_vel.normalized().dot(_get_mesh_forward())
		stride_sign = 1.0 if fwd_dot >= -0.25 else -1.0

	var body_pos: Vector3 = base_model_pos
	var body_rot: Vector3 = base_model_rot
	var leg_l := Vector3.ZERO
	var knee_l := Vector3.ZERO
	var leg_r := Vector3.ZERO
	var knee_r := Vector3.ZERO
	var arm_l := Vector3.ZERO
	var elbow_l := Vector3.ZERO
	var arm_r := Vector3.ZERO
	var elbow_r := Vector3.ZERO

	# Exact foot-grounded crouch math: boots stay cleanly on the tiled floor (ZERO floor clipping!)
	# thigh=0.40, shin=0.45 -> hip=-0.76, knee=+1.26 => vertical=0.29+0.40=0.69 => drop only 0.14m!
	body_pos.y -= land_squash * 0.08 + crouch_blend * 0.14
	var land_knee: float = land_squash * 0.36 + crouch_blend * 1.26
	var crouch_hip: float = -crouch_blend * 0.76

	# Auto-sheathe / smooth sliding draw based on combat proximity & recent attacks!
	if draw_anim_timer > 0.0:
		draw_anim_timer -= delta
		if draw_anim_timer <= 0.0:
			if draw_blade_mesh: draw_blade_mesh.visible = false
			if draw_mode == -1:
				sabre_sheathed = true
			draw_mode = 0
			_apply_weapon_visibility()
	var enemy_close: bool = _has_nearby_enemy(9.5)
	if current_weapon == Weapon.SABRE:
		if enemy_close or state in [State.ATTACK_LIGHT, State.ATTACK_HEAVY, State.SABRE_FINISHER, State.AIR_SLAM]:
			combat_calm_timer = 0.0
			if sabre_sheathed and draw_mode != 1:
				_unsheathe_sabre()
		else:
			combat_calm_timer += delta
			if combat_calm_timer >= 3.2 and not sabre_sheathed and draw_mode != -1 and state == State.LOCOMOTION:
				_sheathe_sabre()

	match state:
		State.LOCOMOTION:
			if not on_floor_now:
				# Crisp athletic JUMP pose (knees tucked naturally, arms balanced out)
				var rising: bool = velocity.y > 0.0
				leg_l.x = -0.38 if rising else -0.18
				knee_l.x = 0.72 if rising else 0.45
				leg_r.x = 0.22 if rising else -0.28
				knee_r.x = 0.55 if rising else 0.35
				arm_l.x = -0.45 if rising else -0.65
				arm_l.z = 0.28
				elbow_l.x = -0.55
				arm_r.x = -0.25 if rising else -0.55
				arm_r.z = -0.28
				elbow_r.x = -0.45
				body_rot.x = 0.16 if rising else -0.06
			else:
				# Tight, natural human stride (no gaps, no stretching, no over-rotation!)
				var freq: float = lerpf(6.8, 10.2, sprint_blend)
				gait_phase += delta * freq * move_blend * stride_sign
				var s: float = sin(gait_phase)
				var c: float = cos(gait_phase)

				var hip_amp: float = lerpf(0.24, 0.38, sprint_blend) * move_blend
				var knee_lift: float = lerpf(0.26, 0.50, sprint_blend) * move_blend
				var arm_amp: float = lerpf(0.18, 0.30, sprint_blend) * move_blend
				var bob_amp: float = lerpf(0.014, 0.032, sprint_blend) * move_blend

				# Hips swing smoothly opposite each other (-X is forward +Z), plus grounded crouch bend!
				leg_l.x = -s * hip_amp + crouch_hip
				leg_r.x = s * hip_amp + crouch_hip
				knee_l.x = maxf(0.0, c) * knee_lift + land_knee
				knee_r.x = maxf(0.0, -c) * knee_lift + land_knee

				arm_l.x = s * arm_amp
				arm_r.x = -s * arm_amp * (0.60 if current_weapon == Weapon.SABRE else 0.35)
				elbow_l.x = -0.14 - lerpf(0.14, 0.45, sprint_blend) * move_blend
				elbow_r.x = -0.18 - lerpf(0.18, 0.42, sprint_blend) * move_blend

				var breath: float = sin(idle_time * 2.1) * (1.0 - move_blend * 0.65)
				body_pos.y += absf(s) * bob_amp + breath * 0.010
				body_rot.x += lerpf(0.03, 0.12, sprint_blend) * move_blend + crouch_blend * 0.14
				body_rot.y += s * lerpf(0.02, 0.045, sprint_blend) * move_blend

				arm_l.z = 0.04
				arm_r.z = -0.06

			if current_weapon == Weapon.AK:
				# Pitch left arm smoothly with camera vertical look!
				var cam_pitch: float = camera_pivot.rotation.x if camera_pivot else 0.0
				arm_l = Vector3(-1.38 - cam_pitch * 0.85 + recoil_amount * 0.14, 0.0, 0.04)
				elbow_l = Vector3(-0.18 + recoil_amount * 0.10, 0.0, 0.0)
				arm_r = Vector3(-0.22, 0.0, -0.10)
				elbow_r = Vector3(-0.48, 0.0, 0.0)
				body_rot.x -= recoil_amount * 0.04
			elif on_floor_now:
				if draw_anim_timer > 0.0 and draw_mode != 0:
					var p_d: float = 1.0 - (draw_anim_timer / maxf(draw_anim_duration, 0.01))
					var w_d: float = _ease_out_cubic(p_d) if draw_mode == 1 else (1.0 - _ease_out_cubic(p_d)) # 0=in scabbard, 1=in hand
					var reach: float = sin(p_d * PI)
					arm_r = Vector3(lerpf(-1.05, -0.22, w_d), lerpf(1.05, 0.0, w_d), lerpf(0.42, -0.08, w_d))
					elbow_r = Vector3(-0.82 * reach - 0.16 * w_d, 0.0, 0.0)
					arm_l = Vector3(-0.30 * reach, 0.16 * reach, 0.08)
					body_rot.y += 0.24 * reach
				elif not sabre_sheathed:
					arm_r.x -= 0.18
					elbow_r.x -= 0.25

		State.ATTACK_LIGHT:
			var t: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			if combo_step == 1:
				# Hit 1: Diagonal right-to-left slash with crisp elbow snap
				var sw: float = _ease_out_cubic(t)
				arm_r = Vector3(lerpf(-1.85, -0.35, sw), lerpf(-0.45, 0.95, sw), lerpf(-0.68, 0.72, sw))
				elbow_r = Vector3(lerpf(-0.75, -0.15, sw), 0.0, 0.0)
				arm_l = Vector3(lerpf(0.30, -0.38, sw), 0.0, 0.25)
				elbow_l = Vector3(-0.48, 0.0, 0.0)
				body_rot.y = lerpf(-0.48, 0.72, sw)
				body_rot.x = 0.20 * sin(sw * PI)
				leg_l.x = -0.26; knee_l.x = 0.36
				leg_r.x = 0.24; knee_r.x = 0.18
			elif combo_step == 2:
				# Hit 2: Fast reverse upward-right backhand slash
				var sw: float = _ease_out_cubic(t)
				arm_r = Vector3(lerpf(-0.55, -1.70, sw), lerpf(1.05, -0.88, sw), lerpf(0.82, -0.82, sw))
				elbow_r = Vector3(lerpf(-0.22, -0.58, sw), 0.0, 0.0)
				arm_l = Vector3(lerpf(-0.32, 0.38, sw), 0.0, 0.26)
				elbow_l = Vector3(-0.45, 0.0, 0.0)
				body_rot.y = lerpf(0.62, -0.78, sw)
				body_rot.x = 0.18 * sin(sw * PI)
				leg_l.x = 0.22; knee_l.x = 0.22
				leg_r.x = -0.26; knee_r.x = 0.38
			elif combo_step == 3:
				# Hit 3: Wide double-step sweeping spin
				var sw: float = _ease_out_cubic(t)
				body_rot.y = lerpf(0.0, TAU, sw)
				body_rot.x = 0.24 * sin(t * PI)
				arm_r = Vector3(-1.15, 0.0, -0.85)
				elbow_r = Vector3(-0.20, 0.0, 0.0)
				arm_l = Vector3(-0.75, 0.0, 0.55)
				elbow_l = Vector3(-0.55, 0.0, 0.0)
				knee_l.x = 0.42; knee_r.x = 0.42
			else:
				# Hit 4 FINISHER: Grounded high-speed HEAD-HEIGHT horizontal decapitation slash (NO involuntary jump!)
				var sw: float = _ease_out_cubic(t)
				body_pos.y = 0.0
				body_rot.x = 0.16 * sin(t * PI)
				body_rot.y = lerpf(-0.95, 1.35, sw)
				arm_r = Vector3(-1.58, lerpf(-0.75, 1.15, sw), 0.0) # Straight eye/head level!
				elbow_r = Vector3(-0.08, 0.0, 0.0)
				arm_l = Vector3(lerpf(-0.45, 0.55, sw), 0.0, 0.25)
				elbow_l = Vector3(-0.35, 0.0, 0.0)
				leg_l.x = -0.26; knee_l.x = 0.28
				leg_r.x = 0.26; knee_r.x = 0.22

		State.ATTACK_HEAVY:
			var t: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			if t < 0.36:
				var w: float = _ease_out_cubic(t / 0.36)
				body_pos.y -= 0.16 * w
				body_rot.x = -0.20 * w
				body_rot.y = -0.82 * w
				arm_r = Vector3(-2.35 * w, -0.58 * w, -0.78 * w)
				elbow_r = Vector3(-0.72 * w, 0.0, 0.0)
				arm_l = Vector3(-0.85 * w, 0.0, 0.28 * w)
				elbow_l = Vector3(-0.55 * w, 0.0, 0.0)
				leg_l.x = -0.36 * w; knee_l.x = 0.62 * w
				leg_r.x = 0.26 * w; knee_r.x = 0.38 * w
			else:
				var sw: float = _ease_out_cubic((t - 0.36) / 0.64)
				body_pos.y = lerpf(-0.16, 0.02, sw)
				body_rot.x = lerpf(-0.20, 0.36, sw)
				body_rot.y = lerpf(-0.82, 1.15, sw)
				arm_r = Vector3(lerpf(-2.35, -0.15, sw), lerpf(-0.58, 1.05, sw), lerpf(-0.78, 0.85, sw))
				elbow_r = Vector3(-0.15, 0.0, 0.0)
				arm_l = Vector3(lerpf(-0.85, 0.50, sw), 0.0, 0.32)
				leg_l.x = lerpf(-0.36, 0.32, sw); knee_l.x = 0.28
				leg_r.x = lerpf(0.26, -0.32, sw); knee_r.x = 0.42

		State.AIR_SLAM:
			body_rot.x = 0.58
			arm_r = Vector3(-2.55, 0.0, 0.0)
			elbow_r = Vector3(-0.18, 0.0, 0.0)
			arm_l = Vector3(-1.20, 0.0, 0.35)
			leg_l.x = -0.35; knee_l.x = 0.72
			leg_r.x = 0.28; knee_r.x = 0.55

		State.SABRE_FINISHER:
			# CLEAN, ZERO-CLIPPING 3-phase execution (arm stays cleanly IN FRONT & clears shoulder/head!):
			# 0.00-0.28: Flick arm gently upward-forward, launching sabre high in front of right hand
			# 0.28-0.56: Sabre spins cleanly high in front while Azrail coils forward to lunge
			# 0.56-1.00: Catches blade smoothly & thrusts STRAIGHT forward at head level!
			var t: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
			if t < 0.28:
				var u: float = _ease_out_cubic(t / 0.28)
				arm_r = Vector3(lerpf(-0.35, -1.15, u), 0.0, -0.22)
				elbow_r = Vector3(lerpf(-0.25, -0.45, u), 0.0, 0.0)
				arm_l = Vector3(-0.32 * u, 0.0, 0.24)
				body_rot.x = -0.08 * u
			elif t < 0.56:
				var sp: float = (t - 0.28) / 0.28
				arm_r = Vector3(lerpf(-1.15, -1.35, sp), -0.18 * sp, -0.26)
				elbow_r = Vector3(lerpf(-0.45, -0.78, sp), 0.0, 0.0)
				arm_l = Vector3(-0.45, 0.0, 0.28)
				body_rot.x = lerpf(-0.08, 0.14, sp)
				body_rot.y = -0.28 * sp
				leg_l.x = -0.26 * sp; knee_l.x = 0.38 * sp
				leg_r.x = 0.24 * sp; knee_r.x = 0.22 * sp
			else:
				var st: float = _ease_out_cubic((t - 0.56) / 0.44)
				var punch: float = sin(minf(st * 1.5, 1.0) * PI * 0.5)
				body_rot.x = 0.22 * punch
				body_rot.y = lerpf(-0.28, 0.22, st)
				arm_r = Vector3(-1.55, 0.02, -0.08) # Straight eye/head-height thrust (zero torso clip!)
				elbow_r = Vector3(-0.06, 0.0, 0.0)
				arm_l = Vector3(0.45 * punch, 0.0, 0.26)
				leg_l.x = -0.34 * punch; knee_l.x = 0.22
				leg_r.x = 0.38 * punch; knee_r.x = 0.16

		State.DASH:
			body_rot.x = 0.42
			body_pos.y -= 0.06
			leg_l.x = -0.42; knee_l.x = 0.68
			leg_r.x = 0.36; knee_r.x = 0.42
			arm_l.x = 0.55; elbow_l.x = -0.65
			arm_r.x = 0.55; elbow_r.x = -0.65

	var sp_body: float = 18.0 * delta
	var sp_limb: float = 22.0 * delta
	visual_model.position = visual_model.position.lerp(body_pos, sp_body)
	visual_model.rotation.x = lerp_angle(visual_model.rotation.x, body_rot.x, sp_body)
	visual_model.rotation.y = lerp_angle(visual_model.rotation.y, body_rot.y, 24.0 * delta)
	visual_model.rotation.z = lerp_angle(visual_model.rotation.z, body_rot.z, sp_body)

	if p_leg_l: p_leg_l.rotation = _lerp_v(p_leg_l.rotation, rest_leg_l + leg_l, sp_limb)
	if p_knee_l: p_knee_l.rotation = _lerp_v(p_knee_l.rotation, rest_knee_l + knee_l, sp_limb)
	if p_leg_r: p_leg_r.rotation = _lerp_v(p_leg_r.rotation, rest_leg_r + leg_r, sp_limb)
	if p_knee_r: p_knee_r.rotation = _lerp_v(p_knee_r.rotation, rest_knee_r + knee_r, sp_limb)
	if p_arm_l: p_arm_l.rotation = _lerp_v(p_arm_l.rotation, rest_arm_l + arm_l, 24.0 * delta)
	if p_elbow_l: p_elbow_l.rotation = _lerp_v(p_elbow_l.rotation, rest_elbow_l + elbow_l, 24.0 * delta)
	if p_arm_r: p_arm_r.rotation = _lerp_v(p_arm_r.rotation, rest_arm_r + arm_r, 26.0 * delta)
	if p_elbow_r: p_elbow_r.rotation = _lerp_v(p_elbow_r.rotation, rest_elbow_r + elbow_r, 26.0 * delta)

	# Reset sabre local transform when not in finisher or draw/sheathe animation
	if sabre_node and state != State.SABRE_FINISHER and draw_mode == 0:
		sabre_node.position = sabre_node.position.lerp(sabre_rest_pos, 18.0 * delta)
		sabre_node.rotation = _lerp_v(sabre_node.rotation, sabre_rest_rot, 18.0 * delta)

	# Clean world-space airborne sabre spin during SABRE_FINISHER (ZERO arm/shoulder clipping!)
	if state == State.SABRE_FINISHER and draw_blade_mesh and sabre_node:
		var pf: float = clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)
		var fwd_w: Vector3 = _get_mesh_forward()
		var right_w: Vector3 = fwd_w.cross(Vector3.UP).normalized()
		if pf < 0.56:
			# Hide held sabre & spin top-level proxy cleanly ABOVE & IN FRONT of right hand!
			sabre_node.visible = false
			draw_blade_mesh.visible = true
			var arc_h: float = sin((pf / 0.56) * PI) * 1.05
			var spin_pos: Vector3 = global_position + Vector3(0.0, 1.55 + arc_h, 0.0) + fwd_w * 0.62 - right_w * 0.32
			var spin_basis := Basis(Vector3.UP, mesh_root.rotation.y) * Basis(Vector3.RIGHT, pf * TAU * 4.0)
			draw_blade_mesh.global_transform = Transform3D(spin_basis.orthonormalized(), spin_pos)
		else:
			# Caught cleanly! Point straight horizontally forward at enemy HEAD HEIGHT (y=1.68)!
			draw_blade_mesh.visible = false
			sabre_node.visible = true
			sabre_node.position = sabre_rest_pos + Vector3(0.0, 0.04, 0.14)
			sabre_node.rotation = Vector3(-PI * 0.48, 0.0, 0.0)

	# Physically slide draw_blade_mesh smoothly between exact SCABBARD global_transform & HAND global_transform!
	if draw_blade_mesh and draw_mode != 0 and scabbard_node and sabre_node:
		var p_s: float = clampf(1.0 - (draw_anim_timer / maxf(draw_anim_duration, 0.01)), 0.0, 1.0)
		var w_s: float = _ease_out_cubic(p_s) if draw_mode == 1 else (1.0 - _ease_out_cubic(p_s))
		var scab_gt: Transform3D = scabbard_node.global_transform
		# Blade starts deep inside the scabbard (shifted -Y along scabbard axis) & slides out through mouth!
		var scab_axis: Vector3 = scab_gt.basis.y.normalized()
		var t_in := Transform3D(scab_gt.basis, scab_gt.origin - scab_axis * 0.62)
		var t_mouth := Transform3D(scab_gt.basis, scab_gt.origin + scab_axis * 0.24)
		var t_hand: Transform3D = sabre_node.global_transform
		if w_s < 0.55:
			# Phase 1: Pure straight slide IN/OUT of the scabbard!
			draw_blade_mesh.global_transform = t_in.interpolate_with(t_mouth, w_s / 0.55)
		else:
			# Phase 2: Smooth arc straight from scabbard mouth to exact right-hand grip!
			draw_blade_mesh.global_transform = t_mouth.interpolate_with(t_hand, (w_s - 0.55) / 0.45)

	# Align AK barrel EXACTLY toward camera aim point (local +Y = barrel, local -Z = top sight!)
	if current_weapon == Weapon.AK and ak_node and camera_3d:
		var aim_target: Vector3 = _get_aim_world_point()
		var barrel_dir: Vector3 = (aim_target - ak_node.global_position).normalized()
		if barrel_dir.length_squared() > 0.001:
			# Right-handed orthonormal basis matching AK mesh:
			# local +Y = barrel forward, local -Z = UP (sights/dust cover), local +Z = DOWN (mag/grip)
			var x_axis: Vector3 = Vector3.UP.cross(barrel_dir).normalized()
			if x_axis.length_squared() < 0.001:
				x_axis = Vector3.RIGHT
			var z_axis: Vector3 = x_axis.cross(barrel_dir).normalized() # points DOWN (+Z = mag/grip)
			var aim_basis := Basis(x_axis, barrel_dir, z_axis).orthonormalized()
			# Apply snappy vertical recoil flip around rifle right axis (X)
			var recoil_basis := Basis(Vector3.RIGHT, recoil_amount * 0.14)
			ak_node.global_basis = (aim_basis * recoil_basis).orthonormalized()
			if ak_muzzle:
				ak_muzzle.global_position = ak_node.global_position + barrel_dir * 0.56


func _get_aim_world_point() -> Vector3:
	if not camera_3d:
		return global_position + _get_mesh_forward() * 20.0 + Vector3.UP * 1.3
	var cam_o: Vector3 = camera_3d.global_position
	var cam_d: Vector3 = -camera_3d.global_basis.z.normalized()
	var end_p: Vector3 = cam_o + cam_d * ak_range
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam_o, end_p)
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	return end_p


func _lerp_v(a: Vector3, b: Vector3, w: float) -> Vector3:
	return Vector3(lerp_angle(a.x, b.x, w), lerp_angle(a.y, b.y, w), lerp_angle(a.z, b.z, w))


func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


func _update_timers(delta: float) -> void:
	if state_timer > 0.0: state_timer -= delta
	if dash_cd_timer > 0.0: dash_cd_timer -= delta
	if fire_cd_timer > 0.0: fire_cd_timer -= delta
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0 and state == State.LOCOMOTION:
			combo_step = 0
	if style_timer > 0.0:
		style_timer -= delta
		if style_timer <= 0.0:
			combo_count = 0
			combo_changed.emit(0, "")


func _has_low_ceiling() -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 1.92, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return not space_state.intersect_ray(q).is_empty()


func _update_crouch_collider(delta: float) -> void:
	crouch_blend = move_toward(crouch_blend, 1.0 if is_crouching else 0.0, 9.0 * delta)
	if body_cap and body_col_node:
		body_cap.height = lerpf(1.8, 1.12, crouch_blend)
		body_col_node.position.y = body_cap.height * 0.5


func _get_camera_relative_dir(input_dir: Vector2) -> Vector3:
	if input_dir.length_squared() < 0.001:
		return Vector3.ZERO
	var basis_ref: Basis = camera_pivot.global_basis if camera_pivot else global_basis
	var forward: Vector3 = -basis_ref.z
	var right: Vector3 = basis_ref.x
	forward.y = 0.0
	right.y = 0.0
	return (forward.normalized() * -input_dir.y + right.normalized() * input_dir.x).normalized()


func _process_locomotion(move_dir: Vector3, delta: float) -> void:
	var spd: float = 2.6 if is_crouching else (ak_move_speed if current_weapon == Weapon.AK else (run_speed if is_sprinting else walk_speed))
	if move_dir.length_squared() > 0.001:
		velocity.x = move_dir.x * spd
		velocity.z = move_dir.z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, spd * 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, spd * 10.0 * delta)

	if current_weapon == Weapon.AK:
		_rotate_mesh_toward(_get_camera_forward_flat(), delta)
	elif move_dir.length_squared() > 0.001:
		_rotate_mesh_toward(move_dir, delta)


func _rotate_mesh_toward(dir: Vector3, delta: float) -> void:
	if not mesh_root or dir.length_squared() < 0.001:
		return
	mesh_root.rotation.y = lerp_angle(mesh_root.rotation.y, atan2(dir.x, dir.z), rotation_speed * delta)


func _face_dir_instant(dir: Vector3) -> void:
	if mesh_root and dir.length_squared() > 0.001:
		mesh_root.rotation.y = atan2(dir.x, dir.z)


func _start_light_attack(move_dir: Vector3) -> void:
	combat_calm_timer = 0.0
	if sabre_sheathed:
		_unsheathe_sabre()
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else _get_camera_forward_flat()
	_face_dir_instant(dir)
	combo_step = mini(combo_step + 1, light_damages.size())
	combo_queued = false
	combo_reset_timer = 0.0
	hit_targets.clear()

	state = State.ATTACK_LIGHT
	state_duration = 0.40 if combo_step <= 2 else (0.48 if combo_step == 3 else 0.54)
	state_timer = state_duration
	var lunge: float = attack_lunge_speed * (1.25 if combo_step == 4 else (1.1 if combo_step == 3 else 1.0))
	velocity.x = dir.x * lunge
	velocity.z = dir.z * lunge
	slash_started.emit(combo_step, combo_step == 4)
	camera_shake.emit(0.08 if combo_step < 3 else 0.16)


func _start_heavy_attack(move_dir: Vector3) -> void:
	combat_calm_timer = 0.0
	if sabre_sheathed:
		_unsheathe_sabre()
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else _get_camera_forward_flat()
	_face_dir_instant(dir)
	combo_queued = false
	combo_reset_timer = 0.0
	hit_targets.clear()

	state = State.ATTACK_HEAVY
	state_duration = 0.66
	state_timer = state_duration
	velocity.x = dir.x * (attack_lunge_speed * 1.65)
	velocity.z = dir.z * (attack_lunge_speed * 1.65)
	slash_started.emit(0, true)
	camera_shake.emit(0.24)


func _find_finisher_target(max_dist: float = 7.0) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_dist
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and is_instance_valid(e) and not ("is_dead" in e and e.is_dead):
			var d: float = global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best


func _execute_head_impale(enemy: Node3D) -> void:
	if not enemy or not is_instance_valid(enemy):
		return
	var head_pos: Vector3 = enemy.global_position + Vector3(0.0, 1.72, 0.0)
	head_impaled.emit(head_pos)
	_apply_damage(enemy, 120.0, "sabre_finisher")
	hitstop_timer = 0.14
	camera_shake.emit(0.48)


func _start_sabre_finisher(move_dir: Vector3) -> void:
	finisher_target = _find_finisher_target(7.0)
	finisher_impale_done = false
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else _get_camera_forward_flat()
	if finisher_target:
		var to_e: Vector3 = finisher_target.global_position - global_position
		to_e.y = 0.0
		if to_e.length_squared() > 0.001:
			dir = to_e.normalized()
	_face_dir_instant(dir)
	combo_queued = false
	combo_reset_timer = 0.0
	hit_targets.clear()
	state = State.SABRE_FINISHER
	state_duration = 1.18
	state_timer = state_duration
	slash_started.emit(5, true)
	camera_shake.emit(0.18)


func _start_air_slam(move_dir: Vector3) -> void:
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else _get_camera_forward_flat()
	_face_dir_instant(dir)
	hit_targets.clear()
	state = State.AIR_SLAM
	velocity.x = dir.x * 7.0
	velocity.z = dir.z * 7.0
	velocity.y = -18.0
	slash_started.emit(4, true)


func _finish_air_slam() -> void:
	_set_sabre_active(false)
	state = State.LOCOMOTION
	combo_step = 0
	slash_started.emit(4, true)
	camera_shake.emit(0.38)
	hitstop_timer = 0.06


func _process_attack_motion(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)


func _start_dash(move_dir: Vector3) -> void:
	_set_sabre_active(false)
	combo_queued = false
	dash_direction = move_dir if move_dir.length_squared() > 0.001 else _get_mesh_forward()
	if current_weapon == Weapon.SABRE:
		_face_dir_instant(dash_direction)
	state = State.DASH
	state_duration = dash_duration
	state_timer = dash_duration
	dash_cd_timer = dash_cooldown
	camera_shake.emit(0.06)


func _fire_ak() -> void:
	if ak_ammo_current <= 0:
		return
	ak_ammo_current -= 1
	fire_cd_timer = ak_fire_rate
	recoil_amount = 1.0
	_emit_stats()

	var cam_origin: Vector3 = camera_3d.global_position if camera_3d else global_position + Vector3.UP * 1.5
	var aim_dir: Vector3 = -camera_3d.global_basis.z if camera_3d else _get_mesh_forward()
	var end_pos: Vector3 = cam_origin + aim_dir.normalized() * ak_range
	var hit_something: bool = false

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(cam_origin, end_pos)
	query.collision_mask = 1 | 4 # Hit arena walls (1) and enemies (4)
	query.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)

	if not hit.is_empty():
		hit_something = true
		end_pos = hit["position"]
		_apply_damage(hit["collider"], ak_damage, "ak")

	var muzzle_origin: Vector3 = ak_muzzle.global_position if ak_muzzle else global_position + Vector3.UP * 1.3
	ak_fired.emit(muzzle_origin, end_pos, hit_something)
	camera_shake.emit(0.04)


func _set_sabre_active(active: bool) -> void:
	if sabre_hitbox:
		sabre_hitbox.monitoring = active
		if active:
			for b in sabre_hitbox.get_overlapping_bodies():
				_handle_sabre_hit(b)


func _on_sabre_body_entered(body: Node) -> void:
	_handle_sabre_hit(body)


func _on_sabre_area_entered(area: Area3D) -> void:
	_handle_sabre_hit(area.get_parent() if area.get_parent() else area)


func _handle_sabre_hit(target: Node) -> void:
	if target == self or target in hit_targets:
		return
	hit_targets.append(target)

	var dmg: float = heavy_damage
	var src: String = "sabre_heavy"
	if state == State.SABRE_FINISHER:
		dmg = 95.0
		src = "sabre_finisher"
	elif state == State.AIR_SLAM:
		dmg = air_slam_damage
		src = "sabre_air_slam"
	elif state == State.ATTACK_LIGHT:
		var idx: int = clampi(combo_step - 1, 0, light_damages.size() - 1)
		dmg = light_damages[idx]
		src = "sabre_light_%d" % combo_step

	_apply_damage(target, dmg, src)
	hitstop_timer = 0.10 if src == "sabre_finisher" else (0.045 if src != "sabre_heavy" else 0.075)
	camera_shake.emit(0.42 if src == "sabre_finisher" else (0.18 if src != "sabre_heavy" else 0.34))


func _register_combo_hit() -> void:
	combo_count += 1
	style_timer = style_timeout
	var rank: String = "D"
	if combo_count >= 16: rank = "S"
	elif combo_count >= 10: rank = "A"
	elif combo_count >= 6: rank = "B"
	elif combo_count >= 3: rank = "C"
	combo_changed.emit(combo_count, rank)


func _apply_damage(target: Node, damage: float, source: String) -> void:
	if target and target.has_method("take_damage"):
		target.take_damage(damage, source, self)
		_register_combo_hit()
		enemy_hit.emit(target, damage, source)


func install_bio_absorber_mk1() -> void:
	has_regen_core = true
	max_hp += 25.0
	hp = max_hp
	energy_per_kill = 45.0
	max_bio_energy = 150.0
	bio_energy = max_bio_energy
	dash_cooldown = 0.24
	_emit_stats()


func absorb_bio_energy(amount: float = -1.0, ammo_gain: int = 3) -> void:
	var gain: float = energy_per_kill if amount < 0.0 else amount
	bio_energy = minf(bio_energy + gain, max_bio_energy)
	ak_ammo_current = mini(ak_ammo_current + ammo_gain, ak_ammo_max)
	_emit_stats()


func _try_bio_heal() -> void:
	if bio_energy >= heal_cost and hp < max_hp:
		bio_energy -= heal_cost
		hp = minf(hp + heal_amount, max_hp)
		_emit_stats()


func take_damage(amount: float) -> void:
	# Brief i-frames during Dash AND during cinematic Head-Impale Finisher
	if state in [State.DEAD, State.DASH, State.SABRE_FINISHER]:
		return
	hp = maxf(hp - amount, 0.0)
	camera_shake.emit(0.22)
	_emit_stats()
	if hp <= 0.0:
		state = State.DEAD
		_set_sabre_active(false)


func _get_camera_forward_flat() -> Vector3:
	if camera_pivot:
		var f: Vector3 = -camera_pivot.global_basis.z
		f.y = 0.0
		if f.length_squared() > 0.001:
			return f.normalized()
	return _get_mesh_forward()


func _get_mesh_forward() -> Vector3:
	if mesh_root:
		return mesh_root.global_basis.z.normalized()
	return -global_basis.z.normalized()


func _emit_stats() -> void:
	stats_changed.emit(hp, max_hp, bio_energy, max_bio_energy, ak_ammo_current, int(current_weapon))

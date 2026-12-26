extends CharacterBody3D

## Diverse Krios Biotics humanoid bio-robot enemy classes:
## - BRAWLER (0): heavy melee stalker
## - LEAPER  (1): agile knife-wielder that crouches & LEAPS through the air at Azrail!
## - GUNNER  (2): carries AK/shotgun, shoots visible glowing bursts from range
## - ELITE   (3): rare bio-plasma cannon trooper (higher HP, big reward!)

const BOT_MODEL = preload("res://bio_robot.glb")

enum BotClass { BRAWLER = 0, LEAPER = 1, GUNNER = 2, ELITE = 3 }
enum BotState { STALK, WINDUP, SWIPE, LEAP_WINDUP, LEAP_AIR, SHOOT_AIM, STAGGER, DEAD }

@export var bot_class: BotClass = BotClass.BRAWLER
@export var is_boss: bool = false
@export var boss_name: String = "БОСС: ОХРАННИК-ПЕРЕРЫВЩИК KB-04"
@export var max_hp: float = 110.0
@export var stalk_speed: float = 2.0
@export var lunge_speed: float = 3.2
@export var attack_damage: float = 12.0
@export var attack_range: float = 2.25
@export var attack_cooldown: float = 2.1

var hp: float = 110.0
var target: Node3D = null
var attack_timer: float = 0.0
var shoot_timer: float = 1.6
var leap_timer: float = 2.2
var state_timer: float = 0.0
var stagger_timer: float = 0.0
var flash_timer: float = 0.0
var is_dead: bool = false
var leap_dir: Vector3 = Vector3.FORWARD

var bot_state: BotState = BotState.STALK

var model_root: Node3D
var p_spine: Node3D
var p_head: Node3D
var p_leg_l: Node3D
var p_knee_l: Node3D
var p_leg_r: Node3D
var p_knee_r: Node3D
var p_arm_l: Node3D
var p_elbow_l: Node3D
var p_arm_r: Node3D
var p_elbow_r: Node3D

var gait_phase: float = 0.0
var anim_seed: float = 0.0
var alive_time: float = 0.0
var twitch_timer: float = 0.0
var twitch_head: Vector3 = Vector3.ZERO
var strafe_sign: float = 1.0
var strafe_timer: float = 2.0
var dead_time: float = 0.0
var spark_timer: float = 0.0
var fall_side: float = 1.0
var col_shape_node: CollisionShape3D
var mesh_nodes: Array[MeshInstance3D] = []
var hit_mat: StandardMaterial3D
var original_mats: Dictionary = {}

signal died(enemy: Node3D)
signal boss_hp_changed(hp: float, max_hp: float, bname: String)
signal robot_shot(origin: Vector3, end_pos: Vector3, color: Color)


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	anim_seed = randf() * 100.0
	gait_phase = randf() * TAU
	twitch_timer = randf_range(0.8, 2.5)
	strafe_sign = 1.0 if randf() > 0.5 else -1.0
	strafe_timer = randf_range(1.6, 3.4)
	shoot_timer = randf_range(1.2, 2.4)
	leap_timer = randf_range(1.8, 3.2)

	if is_boss:
		bot_class = BotClass.BRAWLER
		max_hp = 480.0
		stalk_speed = 2.65
		lunge_speed = 4.2
		attack_damage = 22.0
		attack_range = 3.1
		attack_cooldown = 1.25
		scale = Vector3(1.56, 1.56, 1.56)
	else:
		match bot_class:
			BotClass.LEAPER:
				max_hp = 95.0
				stalk_speed = 2.6
				lunge_speed = 4.2
				attack_damage = 16.0
				scale = Vector3(0.94, 1.04, 0.94)
			BotClass.GUNNER:
				max_hp = 100.0
				stalk_speed = 1.7
				lunge_speed = 2.4
				attack_damage = 10.0
				attack_cooldown = 2.3
			BotClass.ELITE:
				max_hp = 170.0
				stalk_speed = 1.8
				lunge_speed = 2.6
				attack_damage = 18.0
				scale = Vector3(1.16, 1.16, 1.16)
	hp = max_hp

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 2.0
	col.shape = cap
	col.position.y = 1.0
	col_shape_node = col
	add_child(col)

	model_root = BOT_MODEL.instantiate()
	add_child(model_root)

	p_spine = _find_node(model_root, "Bot_Spine")
	p_head = _find_node(model_root, "Bot_Head")
	p_leg_l = _find_node(model_root, "Bot_Leg_L")
	p_knee_l = _find_node(model_root, "Bot_Knee_L")
	p_leg_r = _find_node(model_root, "Bot_Leg_R")
	p_knee_r = _find_node(model_root, "Bot_Knee_R")
	p_arm_l = _find_node(model_root, "Bot_Arm_L")
	p_elbow_l = _find_node(model_root, "Bot_Elbow_L")
	p_arm_r = _find_node(model_root, "Bot_Arm_R")
	p_elbow_r = _find_node(model_root, "Bot_Elbow_R")

	_attach_class_gear()

	hit_mat = StandardMaterial3D.new()
	hit_mat.albedo_color = Color(1.0, 0.92, 0.85)
	hit_mat.emission_enabled = true
	hit_mat.emission = Color(1.0, 0.35, 0.18)
	hit_mat.emission_energy_multiplier = 2.4
	_collect_meshes(model_root)


func _attach_class_gear() -> void:
	# Attach cleanly right inside the robot's right claw hand, extending CLEARLY forward (+Z)!
	var attach_r: Node3D = p_elbow_r if p_elbow_r else model_root
	var hand_pos := Vector3(0.03, -0.34, 0.08)

	if bot_class == BotClass.LEAPER:
		# Sharp multi-part tactical combat knife (pommel, ribbed grip, crossguard, beveled blade, tapered point!)
		var kroot := Node3D.new()
		kroot.position = hand_pos + Vector3(0.02, 0.0, 0.06)
		attach_r.add_child(kroot)

		var m_grip := StandardMaterial3D.new()
		m_grip.albedo_color = Color(0.09, 0.10, 0.11); m_grip.metallic = 0.3; m_grip.roughness = 0.72
		var m_guard := StandardMaterial3D.new()
		m_guard.albedo_color = Color(0.24, 0.26, 0.28); m_guard.metallic = 0.90; m_guard.roughness = 0.28
		var m_steel := StandardMaterial3D.new()
		m_steel.albedo_color = Color(0.84, 0.88, 0.94); m_steel.metallic = 0.96; m_steel.roughness = 0.14
		var m_edge := StandardMaterial3D.new()
		m_edge.albedo_color = Color(1.0, 0.26, 0.16)
		m_edge.emission_enabled = true; m_edge.emission = Color(1.0, 0.22, 0.14); m_edge.emission_energy_multiplier = 3.2

		# Pommel
		var pom := MeshInstance3D.new(); var pm := CylinderMesh.new()
		pm.top_radius = 0.028; pm.bottom_radius = 0.022; pm.height = 0.04
		pom.mesh = pm; pom.position = Vector3(0, 0, -0.10); pom.rotation_degrees = Vector3(90, 0, 0); pom.material_override = m_guard
		kroot.add_child(pom)
		# Ribbed handle
		var hilt := MeshInstance3D.new(); var hm := CylinderMesh.new()
		hm.top_radius = 0.024; hm.bottom_radius = 0.026; hm.height = 0.18
		hilt.mesh = hm; hilt.position = Vector3(0, 0, 0.0); hilt.rotation_degrees = Vector3(90, 0, 0); hilt.material_override = m_grip
		kroot.add_child(hilt)
		# Crossguard
		var grd := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3(0.045, 0.15, 0.024)
		grd.mesh = gm; grd.position = Vector3(0, 0, 0.095); grd.material_override = m_guard
		kroot.add_child(grd)
		# Main beveled steel blade
		var blade := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.014, 0.072, 0.40)
		blade.mesh = bm; blade.position = Vector3(0, 0, 0.30); blade.material_override = m_steel
		kroot.add_child(blade)
		# Tapered razor tip (pointed cone-flattened wedge!)
		var tip := MeshInstance3D.new(); var tm := PrismMesh.new(); tm.size = Vector3(0.072, 0.22, 0.014)
		tip.mesh = tm; tip.position = Vector3(0, 0, 0.60); tip.rotation_degrees = Vector3(90, 0, 90); tip.material_override = m_steel
		kroot.add_child(tip)
		# Thin heated cutting edge strip
		var edge := MeshInstance3D.new(); var em := BoxMesh.new(); em.size = Vector3(0.008, 0.012, 0.46)
		edge.mesh = em; edge.position = Vector3(0, -0.036, 0.32); edge.material_override = m_edge
		kroot.add_child(edge)

	elif bot_class == BotClass.GUNNER:
		# Clear rifle/shotgun silhouette held straight forward outside the body!
		var gun_root := Node3D.new()
		gun_root.position = hand_pos + Vector3(0.03, 0.02, 0.18)
		attach_r.add_child(gun_root)

		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.14, 0.15, 0.17); gm.metallic = 0.88; gm.roughness = 0.34
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.38, 0.20, 0.10); wm.roughness = 0.55

		var rec := MeshInstance3D.new()
		var rm := BoxMesh.new(); rm.size = Vector3(0.065, 0.10, 0.34)
		rec.mesh = rm; rec.material_override = gm
		gun_root.add_child(rec)

		var stock := MeshInstance3D.new()
		var stm := BoxMesh.new(); stm.size = Vector3(0.055, 0.10, 0.26)
		stock.mesh = stm; stock.position = Vector3(0.0, -0.01, -0.28); stock.material_override = wm
		gun_root.add_child(stock)

		var brl := MeshInstance3D.new()
		var brm := BoxMesh.new(); brm.size = Vector3(0.034, 0.038, 0.48)
		brl.mesh = brm; brl.position = Vector3(0.0, 0.02, 0.40); brl.material_override = gm
		gun_root.add_child(brl)

		var mag := MeshInstance3D.new()
		var mgm := BoxMesh.new(); mgm.size = Vector3(0.04, 0.17, 0.075)
		mag.mesh = mgm; mag.position = Vector3(0.0, -0.12, 0.10); mag.rotation_degrees = Vector3(-18, 0, 0); mag.material_override = gm
		gun_root.add_child(mag)

	elif bot_class == BotClass.ELITE:
		# Rare oversized blue bio-plasma cannon clearly protruding forward!
		var c_root := Node3D.new()
		c_root.position = hand_pos + Vector3(0.05, 0.02, 0.24)
		attach_r.add_child(c_root)

		var cm_dark := StandardMaterial3D.new()
		cm_dark.albedo_color = Color(0.14, 0.18, 0.22); cm_dark.metallic = 0.88; cm_dark.roughness = 0.28
		var cm_glow := StandardMaterial3D.new()
		cm_glow.albedo_color = Color(0.22, 0.78, 1.0)
		cm_glow.emission_enabled = true; cm_glow.emission = Color(0.18, 0.72, 1.0); cm_glow.emission_energy_multiplier = 4.5

		var body := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.14, 0.16, 0.62)
		body.mesh = bm; body.material_override = cm_dark
		c_root.add_child(body)

		var coil := MeshInstance3D.new()
		var clm := CylinderMesh.new(); clm.top_radius = 0.065; clm.bottom_radius = 0.065; clm.height = 0.44
		coil.mesh = clm; coil.position = Vector3(0.0, 0.01, 0.34); coil.rotation_degrees = Vector3(90, 0, 0); coil.material_override = cm_glow
		c_root.add_child(coil)


func _find_node(root: Node, target_name: String) -> Node3D:
	if root.name == target_name and root is Node3D:
		return root
	for ch in root.get_children():
		var f: Node3D = _find_node(ch, target_name)
		if f: return f
	return null


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		mesh_nodes.append(node)
		original_mats[node] = node.material_override
	for ch in node.get_children():
		_collect_meshes(ch)


func _physics_process(delta: float) -> void:
	if is_dead:
		_process_dead_corpse(delta)
		return

	alive_time += delta
	if attack_timer > 0.0: attack_timer -= delta
	if shoot_timer > 0.0: shoot_timer -= delta
	if leap_timer > 0.0: leap_timer -= delta
	if state_timer > 0.0: state_timer -= delta

	twitch_timer -= delta
	if twitch_timer <= 0.0:
		twitch_timer = randf_range(0.9, 2.8)
		twitch_head = Vector3(randf_range(-0.10, 0.14), randf_range(-0.22, 0.22), randf_range(-0.24, 0.24))
	twitch_head = twitch_head.lerp(Vector3.ZERO, 4.0 * delta)

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			for m in mesh_nodes:
				if is_instance_valid(m):
					m.material_override = original_mats.get(m, null)

	if not is_on_floor():
		velocity.y -= 24.0 * delta

	var dist: float = 999.0
	var dir_to_target: Vector3 = Vector3.FORWARD
	if target and is_instance_valid(target):
		var to_t: Vector3 = target.global_position - global_position
		to_t.y = 0.0
		dist = to_t.length()
		if dist > 0.01:
			dir_to_target = to_t / dist

	# Only aggro when Azrail is within 24m (keeps rooms separate!)
	var aggro: bool = (dist < 24.0) or (is_boss and dist < 34.0)

	# ANTI-HEAD-STACKING: Never allow any robot (or leaper!) to land on & get stuck on Azrail's head!
	if target and is_instance_valid(target):
		var dy_above: float = global_position.y - target.global_position.y
		if dy_above > 0.72 and dist < 1.55:
			var away: Vector3 = -dir_to_target if dist > 0.05 else Vector3(cos(anim_seed), 0.0, sin(anim_seed))
			velocity.x = away.x * 8.5
			velocity.z = away.z * 8.5
			velocity.y = maxf(velocity.y, 1.6)
			if bot_state == BotState.LEAP_AIR:
				bot_state = BotState.STALK
				attack_timer = 1.4
			move_and_slide()
			_update_uncanny_animation(delta)
			return

	# Smart obstacle avoidance, flanking & ally separation!
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = randf_range(1.6, 3.4)
		strafe_sign = -strafe_sign
	var sep_force := _compute_enemy_separation()
	var steer_dir := _steer_around_obstacles(dir_to_target)

	match bot_state:
		BotState.STALK:
			if not aggro:
				velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
			elif (is_boss or bot_class == BotClass.LEAPER) and dist > 4.2 and dist < 12.5 and leap_timer <= 0.0 and is_on_floor() and _has_los():
				bot_state = BotState.LEAP_WINDUP
				state_timer = 0.34 if is_boss else 0.36
				leap_dir = dir_to_target
				rotation.y = atan2(dir_to_target.x, dir_to_target.z)
			elif (is_boss or bot_class == BotClass.GUNNER or bot_class == BotClass.ELITE) and dist > 5.5 and dist < 18.0 and shoot_timer <= 0.0 and _has_los():
				bot_state = BotState.SHOOT_AIM
				state_timer = 0.45 if is_boss else (0.55 if bot_class == BotClass.GUNNER else 0.72)
				rotation.y = atan2(dir_to_target.x, dir_to_target.z)
			elif (bot_class == BotClass.GUNNER or bot_class == BotClass.ELITE) and dist < 7.5:
				# Smarter ranged AI: backs up & strafes laterally when Azrail rushes in!
				var flank := Vector3(-dir_to_target.z, 0.0, dir_to_target.x) * strafe_sign
				var move_v := (-dir_to_target * 0.75 + flank * 0.65 + sep_force).normalized() * (stalk_speed * 0.95)
				velocity.x = move_toward(velocity.x, move_v.x, 12.0 * delta)
				velocity.z = move_toward(velocity.z, move_v.z, 12.0 * delta)
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 7.5 * delta)
			elif dist > attack_range:
				var spd: float = lunge_speed if dist < 5.5 else stalk_speed
				var flank := Vector3(-steer_dir.z, 0.0, steer_dir.x) * strafe_sign * (0.34 if dist > 3.6 else 0.12)
				var move_v := (steer_dir + flank + sep_force).normalized() * spd
				velocity.x = move_toward(velocity.x, move_v.x, 14.0 * delta)
				velocity.z = move_toward(velocity.z, move_v.z, 14.0 * delta)
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 7.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 8.5 * delta)
				if attack_timer <= 0.0:
					bot_state = BotState.WINDUP
					state_timer = 0.58

		BotState.LEAP_WINDUP:
			velocity.x = 0.0; velocity.z = 0.0
			if state_timer <= 0.0:
				bot_state = BotState.LEAP_AIR
				velocity = leap_dir * 12.5 + Vector3(0.0, 8.8, 0.0)
				leap_timer = 3.6

		BotState.LEAP_AIR:
			if is_on_floor() and velocity.y <= 0.0:
				if target and is_instance_valid(target) and dist <= 2.6:
					if target.has_method("take_damage"):
						target.take_damage(attack_damage)
				attack_timer = 1.6
				bot_state = BotState.STALK

		BotState.SHOOT_AIM:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 8.0 * delta)
			if state_timer <= 0.0:
				_fire_robot_weapon()
				shoot_timer = 2.4 if bot_class == BotClass.GUNNER else 2.8
				bot_state = BotState.STALK

		BotState.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
			rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 5.0 * delta)
			if state_timer <= 0.0:
				bot_state = BotState.SWIPE
				state_timer = 0.36
				velocity.x = dir_to_target.x * 5.2
				velocity.z = dir_to_target.z * 5.2
				if target and is_instance_valid(target) and dist <= attack_range + 0.65:
					if target.has_method("take_damage"):
						target.take_damage(attack_damage)

		BotState.SWIPE:
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
			if state_timer <= 0.0:
				attack_timer = attack_cooldown
				bot_state = BotState.STALK

		BotState.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 11.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 11.0 * delta)
			stagger_timer -= delta
			if stagger_timer <= 0.0:
				bot_state = BotState.STALK

	_update_uncanny_animation(delta)
	move_and_slide()


func _compute_enemy_separation() -> Vector3:
	var push := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		var d_vec: Vector3 = global_position - other.global_position
		d_vec.y = 0.0
		var d: float = d_vec.length()
		if d > 0.01 and d < 1.65:
			push += d_vec.normalized() * ((1.65 - d) / 1.65) * 1.4
	return push


func _steer_around_obstacles(desired: Vector3) -> Vector3:
	if desired.length_squared() < 0.01:
		return desired
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + desired * 2.2)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	if space_state.intersect_ray(q).is_empty():
		return desired
	# Check left & right 50-degree whisker rays to skirt smoothly around crates/pillars!
	var left_dir: Vector3 = desired.rotated(Vector3.UP, 0.88).normalized()
	var right_dir: Vector3 = desired.rotated(Vector3.UP, -0.88).normalized()
	var ql := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * 2.5); ql.collision_mask = 1; ql.exclude = [get_rid()]
	var qr := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * 2.5); qr.collision_mask = 1; qr.exclude = [get_rid()]
	var hit_l: bool = not space_state.intersect_ray(ql).is_empty()
	var hit_r: bool = not space_state.intersect_ray(qr).is_empty()
	if not hit_l and hit_r: return left_dir
	if hit_l and not hit_r: return right_dir
	return left_dir if strafe_sign > 0.0 else right_dir


func _has_los() -> bool:
	if not target or not is_instance_valid(target):
		return false
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.35, 0), target.global_position + Vector3(0, 1.15, 0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space_state.intersect_ray(q).is_empty()


func _fire_robot_weapon() -> void:
	if not target or not is_instance_valid(target):
		return
	var origin: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	var tgt_pos: Vector3 = target.global_position + Vector3(0.0, 1.15, 0.0)
	var col: Color = Color(0.22, 0.85, 1.0) if bot_class == BotClass.ELITE else Color(1.0, 0.62, 0.18)
	# Slight inaccuracy so player can dodge or strafe!
	var end_pos: Vector3 = tgt_pos + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))
	robot_shot.emit(origin, end_pos, col)
	if target.global_position.distance_to(end_pos) < 1.35 and target.has_method("take_damage"):
		target.take_damage(attack_damage)


func _update_uncanny_animation(delta: float) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var move_w: float = clampf(speed / maxf(stalk_speed, 0.5), 0.0, 1.3)

	var spine_rot := Vector3(0.16, 0.0, 0.0)
	var head_rot := Vector3(-0.08, 0.0, 0.0) + twitch_head
	var leg_l := Vector3.ZERO; var knee_l := Vector3.ZERO
	var leg_r := Vector3.ZERO; var knee_r := Vector3.ZERO
	var arm_l := Vector3.ZERO; var elbow_l := Vector3.ZERO
	var arm_r := Vector3.ZERO; var elbow_r := Vector3.ZERO

	var breath: float = sin(alive_time * 2.6 + anim_seed)
	spine_rot.x += breath * 0.04

	match bot_state:
		BotState.STALK:
			var freq: float = lerpf(4.0, 7.4, clampf(move_w, 0.0, 1.0))
			gait_phase += delta * freq * maxf(move_w, 0.08)
			var s: float = sin(gait_phase); var c: float = cos(gait_phase)
			leg_l.x = -s * 0.38 * move_w
			leg_r.x = s * 0.34 * move_w
			knee_l.x = maxf(0.0, c) * 0.58 * move_w + 0.14
			knee_r.x = maxf(0.0, -c) * 0.52 * move_w + 0.14
			arm_l.x = s * 0.24 * move_w - 0.28
			arm_r.x = -s * 0.24 * move_w - (0.95 if bot_class in [BotClass.GUNNER, BotClass.ELITE] else 0.24)
			arm_l.z = 0.12; arm_r.z = -0.14
			elbow_l.x = -0.45
			elbow_r.x = -0.22 if bot_class in [BotClass.GUNNER, BotClass.ELITE] else -0.52
			spine_rot.y = s * 0.08 * move_w
			head_rot.z += -0.10 + s * 0.05
			if model_root:
				model_root.position.y = absf(s) * 0.038 * move_w

		BotState.LEAP_WINDUP:
			spine_rot.x = 0.45; knee_l.x = 0.85; knee_r.x = 0.85
			arm_r = Vector3(-0.4, 0.0, -0.5); arm_l = Vector3(-0.4, 0.0, 0.5)
		BotState.LEAP_AIR:
			spine_rot.x = 0.52; leg_l.x = -0.55; leg_r.x = 0.45
			arm_r = Vector3(-2.35, 0.0, -0.2); elbow_r.x = -0.35
		BotState.SHOOT_AIM:
			arm_r = Vector3(-1.42, 0.0, -0.08); elbow_r.x = -0.10
			arm_l = Vector3(-0.75, 0.35, 0.25); elbow_l.x = -0.45
		BotState.WINDUP:
			spine_rot = Vector3(-0.18, -0.45, 0.08)
			arm_r = Vector3(-1.95, 0.0, -0.42); elbow_r.x = -0.65
			knee_l.x = 0.28; knee_r.x = 0.28
		BotState.SWIPE:
			spine_rot = Vector3(0.38, 0.65, -0.10)
			arm_r = Vector3(-0.28, 0.95, 0.52); elbow_r.x = -0.20
			leg_l.x = -0.35; leg_r.x = 0.35
		BotState.STAGGER:
			spine_rot = Vector3(-0.34, 0.22, 0.16)
			head_rot = Vector3(-0.42, -0.25, 0.28)
			arm_l = Vector3(-0.65, 0.0, 0.45); arm_r = Vector3(-0.55, 0.0, -0.48)

	var sp: float = 14.0 * delta
	if p_spine: p_spine.rotation = _lerp_v(p_spine.rotation, spine_rot, sp)
	if p_head: p_head.rotation = _lerp_v(p_head.rotation, head_rot, 16.0 * delta)
	if p_leg_l: p_leg_l.rotation = _lerp_v(p_leg_l.rotation, leg_l, sp)
	if p_knee_l: p_knee_l.rotation = _lerp_v(p_knee_l.rotation, knee_l, sp)
	if p_leg_r: p_leg_r.rotation = _lerp_v(p_leg_r.rotation, leg_r, sp)
	if p_knee_r: p_knee_r.rotation = _lerp_v(p_knee_r.rotation, knee_r, sp)
	if p_arm_l: p_arm_l.rotation = _lerp_v(p_arm_l.rotation, arm_l, sp)
	if p_elbow_l: p_elbow_l.rotation = _lerp_v(p_elbow_l.rotation, elbow_l, sp)
	if p_arm_r: p_arm_r.rotation = _lerp_v(p_arm_r.rotation, arm_r, 18.0 * delta)
	if p_elbow_r: p_elbow_r.rotation = _lerp_v(p_elbow_r.rotation, elbow_r, 18.0 * delta)


func _lerp_v(a: Vector3, b: Vector3, w: float) -> Vector3:
	return Vector3(lerp_angle(a.x, b.x, w), lerp_angle(a.y, b.y, w), lerp_angle(a.z, b.z, w))


func take_damage(amount: float, _source: String, attacker: Node) -> void:
	if is_dead:
		return
	hp -= amount
	flash_timer = 0.09
	for m in mesh_nodes:
		if is_instance_valid(m):
			m.material_override = hit_mat

	if _source.begins_with("sabre"):
		if is_boss:
			# Boss resists full stun-lock so he stays a real menacing fight!
			if randf() < 0.45:
				bot_state = BotState.STAGGER
				stagger_timer = 0.22
			attack_timer = maxf(attack_timer, 0.35)
		else:
			bot_state = BotState.STAGGER
			stagger_timer = 0.72
			attack_timer = maxf(attack_timer, 1.55)
	elif _source == "ak":
		if not is_boss:
			bot_state = BotState.STAGGER
			stagger_timer = 0.24
			attack_timer = maxf(attack_timer, 0.70)

	if is_boss:
		boss_hp_changed.emit(maxf(hp, 0.0), max_hp, boss_name)

	if attacker is Node3D:
		var push: Vector3 = global_position - attacker.global_position
		push.y = 0.0
		if push.length_squared() > 0.001:
			var k: float = 0.45 if is_boss else 1.0
			velocity += push.normalized() * ((8.2 if _source == "sabre_heavy" else 5.2) * k)

	if hp <= 0.0:
		is_dead = true
		bot_state = BotState.DEAD
		remove_from_group("enemies")
		dead_time = 0.0
		spark_timer = 0.0
		fall_side = 1.0 if randf() > 0.5 else -1.0
		# Disable collision so Azrail walks cleanly over fallen robot bodies!
		collision_layer = 0
		collision_mask = 0
		if col_shape_node:
			col_shape_node.set_deferred("disabled", true)
		if attacker and attacker.has_method("absorb_bio_energy"):
			var e_gain: float = 40.0 if bot_class == BotClass.ELITE else (35.0 if _source == "sabre_finisher" else 25.0)
			var a_gain: int = 10 if bot_class == BotClass.ELITE else (8 if _source == "sabre_finisher" else 5)
			attacker.absorb_bio_energy(e_gain, a_gain)
		died.emit(self)


func _process_dead_corpse(delta: float) -> void:
	dead_time += delta
	# Collapse smoothly onto the lab floor (stays permanently as physical wreckage!)
	if model_root:
		model_root.rotation.x = lerp_angle(model_root.rotation.x, -PI * 0.48, 5.2 * delta)
		model_root.rotation.z = lerp_angle(model_root.rotation.z, fall_side * 0.16, 4.0 * delta)
		model_root.position.y = move_toward(model_root.position.y, 0.22, 2.2 * delta)

	# Erratic glitching/twitching spasms as bio-reactor shorts out
	if dead_time < 4.5:
		if randf() < 0.22:
			if p_head: p_head.rotation = Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), randf_range(-0.5, 0.5))
			if p_arm_r: p_arm_r.rotation = Vector3(randf_range(-1.2, 0.3), 0.0, randf_range(-0.6, 0.4))
			if p_knee_l: p_knee_l.rotation.x = randf_range(0.0, 0.7)
		# Burst of electric orange/cyan short-circuit sparks!
		spark_timer -= delta
		if spark_timer <= 0.0:
			spark_timer = randf_range(0.14, 0.38)
			_spawn_death_spark()
		if flash_timer > 0.0:
			flash_timer -= delta
			if flash_timer <= 0.0:
				for m in mesh_nodes:
					if is_instance_valid(m):
						m.material_override = original_mats.get(m, null)
	elif flash_timer > -1.0:
		flash_timer = -2.0
		for m in mesh_nodes:
			if is_instance_valid(m):
				m.material_override = original_mats.get(m, null)


func _spawn_death_spark() -> void:
	for i in 3:
		var sp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.045, 0.045, 0.18)
		sp.mesh = bm
		var mat := StandardMaterial3D.new()
		var is_cyan: bool = (randf() > 0.5)
		mat.albedo_color = Color(0.32, 0.85, 1.0) if is_cyan else Color(1.0, 0.55, 0.15)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 7.0
		sp.material_override = mat
		get_parent().add_child(sp)
		sp.global_position = global_position + Vector3(randf_range(-0.25, 0.25), randf_range(0.20, 0.52), randf_range(-0.35, 0.35))
		sp.rotation = Vector3(randf_range(-1.4, 1.4), randf_range(-3.1, 3.1), 0.0)
		var tw := create_tween()
		tw.tween_property(sp, "global_position", sp.global_position + Vector3(randf_range(-0.7, 0.7), randf_range(0.3, 0.9), randf_range(-0.7, 0.7)), 0.22)
		tw.tween_callback(sp.queue_free)

extends Node3D
class_name Sector01Level

## Winding, branching, vertical Half-Life 2 inspired Krios Biotics Bio-Lab!
## Path winds FORWARD (-Z), RIGHT (+X), UP (+Y stairs), BACK (-Z), LEFT (-X), DOWN (-Y ramp) -> Boss Courtyard!
## Every doorway is framed with glowing green guidance strips so navigation is effortless.

var _mat_floor: Material
var _mat_wall: Material
var _mat_ceil: Material
var _mat_trim: Material
var _mat_steel: Material
var _mat_dark: Material
var _mat_rust: Material
var _mat_haz: Material
var _mat_crate: Material
var _mat_bio: Material
var _mat_cyan: Material
var _mat_warm: Material
var _mat_cool: Material
var _mat_red: Material
var _mat_scr: Material


func build() -> void:
	var tex_floor: ImageTexture = _make_tile_tex(Color(0.32, 0.35, 0.38), Color(0.22, 0.25, 0.28), 64, 4)
	var tex_wall: ImageTexture = _make_tile_tex(Color(0.56, 0.59, 0.62), Color(0.38, 0.42, 0.46), 64, 2)

	_mat_floor = _tex_mat(tex_floor, 0.14, 0.62, Vector3(6, 6, 1))
	_mat_wall = _tex_mat(tex_wall, 0.08, 0.72, Vector3(6, 2.5, 1))
	_mat_ceil = _mat(Color(0.42, 0.45, 0.48), 0.12, 0.78)
	_mat_trim = _mat(Color(0.22, 0.25, 0.28), 0.35, 0.55)
	_mat_steel = _mat(Color(0.50, 0.54, 0.58), 0.85, 0.28)
	_mat_dark = _mat(Color(0.24, 0.27, 0.30), 0.78, 0.38)
	_mat_rust = _mat(Color(0.48, 0.28, 0.18), 0.55, 0.58)
	_mat_haz = _mat(Color(0.92, 0.70, 0.14), 0.12, 0.48)
	_mat_crate = _mat(Color(0.38, 0.36, 0.30), 0.22, 0.68)
	_mat_bio = _mat(Color(0.22, 0.94, 0.58), 0.0, 0.18, true, Color(0.20, 0.92, 0.54), 2.5)
	_mat_cyan = _mat(Color(0.22, 0.76, 1.0), 0.0, 0.18, true, Color(0.18, 0.72, 1.0), 2.6)
	_mat_warm = _mat(Color(1.0, 0.88, 0.66), 0.0, 0.18, true, Color(1.0, 0.82, 0.56), 3.4)
	_mat_cool = _mat(Color(0.84, 0.93, 1.0), 0.0, 0.18, true, Color(0.80, 0.91, 1.0), 2.9)
	_mat_red = _mat(Color(1.0, 0.24, 0.18), 0.0, 0.18, true, Color(1.0, 0.22, 0.16), 3.8)
	_mat_scr = _mat(Color(0.14, 0.82, 0.62), 0.0, 0.15, true, Color(0.12, 0.78, 0.58), 2.2)

	# Room coordinate plan (center X, floor Y, center Z) — winds NORTH, EAST, UP, NORTH, WEST, DOWN, NORTH!
	# R1 (0, 0,  18) -> N -> R2 (0, 0,  -4) -> E -> R3 (22, 0, -4) -> E -> R4 (44, 0, -4)
	# R4 stairs UP -> R5 (44, 3.0, -26) -> N -> R6 (44, 3.0, -48) -> W -> R7 (22, 3.0, -48)
	# R7 stairs DOWN -> R8 (0, 0.0, -48) -> N -> R9 (0, 0.0, -70) -> N -> R10 (0, 0.0, -92) -> Courtyard (0, 0, -124)

	# R1: Stasis Awakening Lab (spawn at z=18 facing -Z)
	_room(Vector3(0, 0, 18), 16, 22, 6.6, ["N"])
	_add_detailed_vat(Vector3(0, 0, 26.2), 1.05, 3.2, _mat_bio)
	_add_lab_workbench(Vector3(-6.0, 0, 14.5), 1.0)
	_add_lab_workbench(Vector3( 6.0, 0, 14.5), -1.0)
	_add_server_rack(Vector3(6.2, 0, 22.0))

	# R2: Tech Junction (skip shared South wall owned by R1 -> ZERO duplicate faces!)
	_room(Vector3(0, 0, -4), 18, 22, 6.8, ["S", "E"], ["S"])
	_add_server_rack(Vector3(-7.2, 0, -4.0))
	_add_lab_workbench(Vector3(-6.8, 0, -9.5), 1.0)
	_box(Vector3(0.0, 0.65, -7.2), Vector3(3.2, 1.3, 1.2), _mat_crate)
	_guide_strip(Vector3(8.4, 3.8, -4.0), Vector3(0.2, 0.35, 3.4), _mat_bio)

	# R3: Bio-Lab East (skip shared West wall owned by R2!)
	_room(Vector3(22, 0, -4), 26, 18, 7.6, ["W", "E"], ["W"])
	for dx in [-6.5, 6.5]:
		for dz in [-6.2, 6.2]:
			_add_detailed_vat(Vector3(22 + dx, 0, -4 + dz), 0.72, 3.2, _mat_bio)
	# Logical jammed shutter across X axis (must crouch underneath with Ctrl!)
	_box(Vector3(22.0, 4.3, -4.0), Vector3(0.50, 5.8, 17.6), _mat_steel)
	_box(Vector3(22.0, 1.44, -4.0), Vector3(0.58, 0.16, 17.6), _mat_haz, false)
	for sz in [-5.8, 5.8]:
		_box(Vector3(22.0, 2.2, -4.0 + sz), Vector3(0.75, 4.4, 0.8), _mat_dark)
		_box(Vector3(21.55, 2.2, -4.0 + sz), Vector3(0.18, 0.34, 0.34), _mat_red, false)

	# R4: Reactor & Elevator Atrium (skip shared West wall owned by R3!)
	_room(Vector3(44, 0, -4), 18, 22, 10.2, ["W", "N"], ["W"])
	_add_detailed_vat(Vector3(50.0, 0, -4.0), 1.15, 5.8, _mat_warm)
	_add_lab_workbench(Vector3(38.2, 0, 2.0), 1.0)
	# Solid visual steps + SMOOTH INVISIBLE RAMP COLLIDER so Azrail walks up effortlessly (NO jumping!)
	for st in 10:
		var sy: float = float(st + 1) * 0.30
		var sz: float = -3.0 - float(st) * 1.15
		_box(Vector3(44.0, sy * 0.5, sz), Vector3(7.6, sy, 1.25), _mat_dark, false)
		_box(Vector3(44.0, sy + 0.03, sz + 0.56), Vector3(7.6, 0.06, 0.12), _mat_haz, false)
	# Smooth sloped collision ramp from (z=-2.2, y=0.0) -> (z=-14.0, y=3.0)
	_ramp_collider(Vector3(44.0, 1.50, -8.1), Vector3(7.8, 0.30, 12.6), Vector3(atan2(3.0, 11.8), 0.0, 0.0))
	# Side stair handrails
	for rx in [40.0, 48.0]:
		_box(Vector3(rx, 2.2, -8.5), Vector3(0.14, 0.14, 12.2), _mat_steel, false).rotation_degrees = Vector3(14.5, 0, 0)
	_guide_strip(Vector3(44.0, 6.2, -14.2), Vector3(3.4, 0.35, 0.2), _mat_bio)

	# R5: Upper Catwalk Deck (y = 3.0m! skip shared South wall owned by R4!)
	_room(Vector3(44, 3.0, -26), 18, 22, 6.6, ["S", "N"], ["S"])
	_add_server_rack(Vector3(51.2, 3.0, -26.0))
	_add_lab_workbench(Vector3(36.8, 3.0, -26.0), 1.0)
	_box(Vector3(44.0, 3.6, -29.5), Vector3(2.8, 1.2, 1.4), _mat_crate)

	# R6: Upper Cargo & Specimen Hub (skip shared South wall owned by R5!)
	_room(Vector3(44, 3.0, -48), 20, 22, 7.2, ["S", "W"], ["S"])
	_box(Vector3(49.5, 4.4, -48.0), Vector3(3.2, 2.8, 6.2), _mat_rust)
	_box(Vector3(44.0, 3.6, -54.5), Vector3(3.0, 1.2, 1.2), _mat_crate)
	_guide_strip(Vector3(34.6, 6.8, -48.0), Vector3(0.2, 0.35, 3.4), _mat_bio)

	# R7: Descending Cryo Gallery (skip shared East wall owned by R6!)
	_room(Vector3(22, 0, -48), 24, 18, 10.2, ["E", "W"], ["E"])
	for st in 10:
		var sy: float = 3.0 - float(st + 1) * 0.30
		var sx: float = 33.0 - float(st) * 1.45
		if sy > 0.05:
			_box(Vector3(sx, sy * 0.5, -48.0), Vector3(1.55, sy, 7.8), _mat_dark, false)
			_box(Vector3(sx - 0.72, sy + 0.03, -48.0), Vector3(0.12, 0.06, 7.8), _mat_haz, false)
	_ramp_collider(Vector3(26.2, 1.50, -48.0), Vector3(15.2, 0.30, 8.0), Vector3(0.0, 0.0, atan2(3.0, 14.8)))
	# Occasional jump-over quarantine bollard at base of stairs (Space!)
	_box(Vector3(14.2, 0.36, -48.0), Vector3(0.55, 0.72, 8.2), _mat_trim)
	_box(Vector3(14.2, 0.76, -48.0), Vector3(0.60, 0.12, 8.2), _mat_haz, false)

	# R8: Bio-Furnace Core Atrium (skip shared East wall owned by R7!)
	_room(Vector3(0, 0, -48), 20, 22, 8.2, ["E", "N"], ["E"])
	_add_detailed_vat(Vector3(-4.0, 0, -48.0), 1.65, 5.0, _mat_red)
	_add_server_rack(Vector3(-8.2, 0, -54.0))
	_guide_strip(Vector3(0.0, 4.2, -58.4), Vector3(3.4, 0.35, 0.2), _mat_bio)

	# R9: Open Research Bay (skip shared South wall owned by R8!)
	_room(Vector3(0, 0, -70), 22, 22, 7.4, ["S", "N"], ["S"])
	_add_lab_workbench(Vector3(-8.6, 0, -70.0), 1.0)
	_add_lab_workbench(Vector3( 8.6, 0, -70.0), -1.0)
	_box(Vector3(-3.6, 0.65, -70.0), Vector3(2.8, 1.3, 1.2), _mat_crate)
	_box(Vector3( 3.6, 0.65, -70.0), Vector3(2.8, 1.3, 1.2), _mat_crate)

	# R10: Pre-Boss Bio-Prep Vestibule (skip shared South wall owned by R9!)
	_room(Vector3(0, 0, -92), 20, 22, 7.8, ["S", "N"], ["S"])
	for vx in [-7.6, 7.6]:
		_add_detailed_vat(Vector3(vx, 0, -92.0), 0.78, 3.6, _mat_bio)
	_guide_strip(Vector3(0.0, 4.5, -102.4), Vector3(5.6, 0.42, 0.24), _mat_red)

	# BOSS COURTYARD (Open Twilight Sky!)
	var b_mid: float = -126.0
	_box(Vector3(0, -0.5, b_mid), Vector3(34, 1, 46), _mat_floor)
	_box(Vector3(-16.5, 3.2, b_mid), Vector3(1.4, 6.4, 47), _mat_wall)
	_box(Vector3( 16.5, 3.2, b_mid), Vector3(1.4, 6.4, 47), _mat_wall)
	# Back wall with blast door
	_box(Vector3(0, 5.0, -149.0), Vector3(34.4, 10.0, 1.6), _mat_trim)
	_box(Vector3(0, 3.2, -148.0), Vector3(8.2, 6.4, 0.6), _mat_steel)
	_box(Vector3(-4.1, 3.2, -147.7), Vector3(0.45, 6.4, 0.5), _mat_haz, false)
	_box(Vector3( 4.1, 3.2, -147.7), Vector3(0.45, 6.4, 0.5), _mat_haz, false)
	_box(Vector3(0, 6.5, -147.7), Vector3(8.8, 0.55, 0.6), _mat_red, false)
	_omni(Vector3(0, 5.8, -145.0), Color(1.0, 0.22, 0.16), 3.6, 16.0)

	# Courtyard cover & elevated loading dock
	_box(Vector3(10.0, 0.65, b_mid + 2.0), Vector3(8.4, 1.3, 12.0), _mat_trim)
	_box(Vector3( 5.8, 1.35, b_mid + 2.0), Vector3(0.25, 0.16, 12.0), _mat_haz, false)
	_box(Vector3(-5.8, 0.65, b_mid + 6.0), Vector3(3.6, 1.3, 1.0), _mat_trim)
	_box(Vector3( 4.8, 0.65, b_mid - 7.0), Vector3(3.4, 1.3, 1.0), _mat_trim)

	# Streetlamps & skyline monoliths
	for lz in [-114.0, -134.0]:
		for sx in [-13.5, 13.5]:
			_cyl(Vector3(sx, 3.8, lz), 0.14, 7.6, _mat_dark)
			var ad: float = 1.0 if sx < 0 else -1.0
			_box(Vector3(sx + ad * 1.1, 7.4, lz), Vector3(2.4, 0.18, 0.22), _mat_dark, false)
			_box(Vector3(sx + ad * 2.1, 7.25, lz), Vector3(0.7, 0.15, 0.4), _mat_warm, false)
			_omni(Vector3(sx + ad * 2.1, 6.2, lz), Color(1.0, 0.84, 0.56), 4.0, 20.0)

	for t in [
		[Vector3(-28, 22, -172), Vector3(14, 48, 14)],
		[Vector3( -6, 32, -186), Vector3(16, 68, 18)],
		[Vector3( 20, 26, -174), Vector3(14, 56, 14)],
	]:
		_box(t[0], t[1], _mat_trim, false)
		_box(t[0] + Vector3(0, t[1].y * 0.44, t[1].z * 0.52), Vector3(0.8, t[1].y * 0.16, 0.4), _mat_bio, false)


func _room(c: Vector3, sx: float, sz: float, h: float, open_dirs: Array, skip_walls: Array = []) -> void:
	# Exact non-overlapping floor & ceiling (ZERO Z-fighting between adjacent rooms!)
	_box(c + Vector3(0, -0.5, 0), Vector3(sx, 1.0, sz), _mat_floor)
	_box(c + Vector3(0, h + 0.4, 0), Vector3(sx, 0.8, sz), _mat_ceil)

	# 4 walls — skip shared doorway walls owned by adjacent room (ZERO doubled coplanar walls!)
	if not ("N" in skip_walls): _wall_z(c + Vector3(0, 0, -sz * 0.5), sx, h, "N" in open_dirs)
	if not ("S" in skip_walls): _wall_z(c + Vector3(0, 0,  sz * 0.5), sx, h, "S" in open_dirs)
	if not ("W" in skip_walls): _wall_x(c + Vector3(-sx * 0.5, 0, 0), sz, h, "W" in open_dirs)
	if not ("E" in skip_walls): _wall_x(c + Vector3( sx * 0.5, 0, 0), sz, h, "E" in open_dirs)

	# Single steel doorway threshold strip per shared seam (skip duplicated side!)
	if "N" in open_dirs and not ("N" in skip_walls): _box(c + Vector3(0, 0.025, -sz * 0.5), Vector3(8.6, 0.05, 1.25), _mat_dark, false)
	if "S" in open_dirs and not ("S" in skip_walls): _box(c + Vector3(0, 0.025,  sz * 0.5), Vector3(8.6, 0.05, 1.25), _mat_dark, false)
	if "W" in open_dirs and not ("W" in skip_walls): _box(c + Vector3(-sx * 0.5, 0.025, 0), Vector3(1.25, 0.05, 8.6), _mat_dark, false)
	if "E" in open_dirs and not ("E" in skip_walls): _box(c + Vector3( sx * 0.5, 0.025, 0), Vector3(1.25, 0.05, 8.6), _mat_dark, false)

	# Bright clinical ceiling fixture + wall pipe accents + lighting
	_box(c + Vector3(0, h - 0.18, 0), Vector3(minf(sx * 0.45, 4.4), 0.14, 0.55), _mat_cool, false)
	_omni(c + Vector3(0, h - 1.2, 0), Color(0.86, 0.94, 1.0), 3.6, maxf(sx, sz) * 0.95)
	for s in [-1.0, 1.0]:
		_cyl_rot(c + Vector3(s * (sx * 0.5 - 0.78), 3.8, 0), 0.11, sz - 2.4, Vector3(PI * 0.5, 0, 0), _mat_steel, false)


func _wall_z(base: Vector3, span: float, h: float, has_door: bool) -> void:
	if not has_door:
		_box(base + Vector3(0, h * 0.5, 0), Vector3(span, h, 0.92), _mat_wall)
		return
	var dw: float = 8.4
	var seg: float = maxf((span - dw) * 0.5, 0.8)
	_box(base + Vector3(-(dw * 0.5 + seg * 0.5), h * 0.5, 0), Vector3(seg, h, 0.92), _mat_wall)
	_box(base + Vector3( (dw * 0.5 + seg * 0.5), h * 0.5, 0), Vector3(seg, h, 0.92), _mat_wall)
	_box(base + Vector3(0, h - 1.0, 0), Vector3(dw, 2.0, 0.92), _mat_wall)
	_box(base + Vector3(-dw * 0.5, 2.1, 0), Vector3(0.42, 4.2, 1.08), _mat_haz, false)
	_box(base + Vector3( dw * 0.5, 2.1, 0), Vector3(0.42, 4.2, 1.08), _mat_haz, false)


func _wall_x(base: Vector3, span: float, h: float, has_door: bool) -> void:
	if not has_door:
		_box(base + Vector3(0, h * 0.5, 0), Vector3(0.92, h, span), _mat_wall)
		return
	var dw: float = 8.4
	var seg: float = maxf((span - dw) * 0.5, 0.8)
	_box(base + Vector3(0, h * 0.5, -(dw * 0.5 + seg * 0.5)), Vector3(0.92, h, seg), _mat_wall)
	_box(base + Vector3(0, h * 0.5,  (dw * 0.5 + seg * 0.5)), Vector3(0.92, h, seg), _mat_wall)
	_box(base + Vector3(0, h - 1.0, 0), Vector3(0.92, 2.0, dw), _mat_wall)
	_box(base + Vector3(0, 2.1, -dw * 0.5), Vector3(1.08, 4.2, 0.42), _mat_haz, false)
	_box(base + Vector3(0, 2.1,  dw * 0.5), Vector3(1.08, 4.2, 0.42), _mat_haz, false)


func _guide_strip(pos: Vector3, size: Vector3, mat: Material) -> void:
	_box(pos, size, mat, false)


func _add_detailed_vat(pos: Vector3, r: float, h: float, mat_fluid: Material) -> void:
	_cyl(pos + Vector3(0, 0.35, 0), r * 1.32, 0.7, _mat_dark)
	_cyl(pos + Vector3(0, 0.7 + h * 0.5, 0), r, h, mat_fluid, false)
	_cyl(pos + Vector3(0, 0.7 + h + 0.3, 0), r * 1.32, 0.6, _mat_dark)
	for f in [0.25, 0.50, 0.75]:
		_cyl(pos + Vector3(0, 0.7 + h * f, 0), r * 1.09, 0.12, _mat_steel, false)
	for i in 4:
		var ang: float = float(i) * PI * 0.5 + PI * 0.25
		_box(pos + Vector3(cos(ang) * r * 1.16, 0.7 + h * 0.5, sin(ang) * r * 1.16), Vector3(0.10, h + 0.3, 0.10), _mat_steel, false)


func _add_lab_workbench(pos: Vector3, face_x: float) -> void:
	_box(pos + Vector3(0, 0.92, 0), Vector3(1.1, 0.10, 3.0), _mat_steel)
	for lx in [-0.45, 0.45]:
		for lz in [-1.35, 1.35]:
			_box(pos + Vector3(lx, 0.45, lz), Vector3(0.10, 0.90, 0.10), _mat_dark, false)
	for i in 5:
		_cyl(pos + Vector3(0.15 * face_x, 1.14, -0.95 + float(i) * 0.24), 0.045, 0.34, _mat_bio if i % 2 == 0 else _mat_cyan, false)
	_box(pos + Vector3(-0.18 * face_x, 1.24, 0.72), Vector3(0.10, 0.54, 0.86), _mat_dark, false)
	_box(pos + Vector3(-0.12 * face_x, 1.24, 0.72), Vector3(0.04, 0.44, 0.76), _mat_scr, false)


func _add_server_rack(pos: Vector3) -> void:
	_box(pos + Vector3(0, 1.25, 0), Vector3(0.95, 2.5, 1.35), _mat_dark)
	for row in 6:
		var y: float = 0.45 + float(row) * 0.32
		var led: Material = _mat_bio if row % 3 == 0 else (_mat_cyan if row % 3 == 1 else _mat_red)
		_box(pos + Vector3(-0.49, y, 0.32), Vector3(0.04, 0.08, 0.14), led, false)
		_box(pos + Vector3(-0.49, y, -0.10), Vector3(0.04, 0.05, 0.55), _mat_cyan, false)


func _make_tile_tex(base_col: Color, seam_col: Color, sz: int, border: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			img.set_pixel(x, y, seam_col if (x < border or y < border or x >= sz - 1 or y >= sz - 1) else base_col)
	return ImageTexture.create_from_image(img)


func _tex_mat(tex: Texture2D, metallic: float, roughness: float, uv_scale: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex; m.metallic = metallic; m.roughness = roughness; m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _mat(col: Color, metallic: float, roughness: float, emit: bool = false, em_col: Color = Color.BLACK, em_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metallic; m.roughness = roughness
	if emit: m.emission_enabled = true; m.emission = em_col; m.emission_energy_multiplier = em_energy
	return m


func _ramp_collider(pos: Vector3, size: Vector3, rot: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1; sb.collision_mask = 0
	sb.position = pos; sb.rotation = rot
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)


func _box(pos: Vector3, size: Vector3, mat: Material, collide: bool = true) -> Node3D:
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1; sb.collision_mask = 0; sb.position = pos
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
		sb.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat
		sb.add_child(mi)
		add_child(sb)
		return sb
	else:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
		mi.position = pos; mi.material_override = mat
		add_child(mi)
		return mi


func _cyl(pos: Vector3, radius: float, height: float, mat: Material, collide: bool = true) -> void:
	_cyl_rot(pos, radius, height, Vector3.ZERO, mat, collide)


func _cyl_rot(pos: Vector3, radius: float, height: float, rot: Vector3, mat: Material, collide: bool = true) -> void:
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1; sb.collision_mask = 0; sb.position = pos; sb.rotation = rot
		var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = radius; cy.height = height; cs.shape = cy
		sb.add_child(cs)
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = radius; cm.bottom_radius = radius; cm.height = height; cm.radial_segments = 14
		mi.mesh = cm; mi.material_override = mat
		sb.add_child(mi)
		add_child(sb)
	else:
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = radius; cm.bottom_radius = radius; cm.height = height; cm.radial_segments = 14
		mi.mesh = cm; mi.position = pos; mi.rotation = rot; mi.material_override = mat
		add_child(mi)


func _omni(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos; l.light_color = col; l.light_energy = energy; l.omni_range = rng; l.omni_attenuation = 1.3
	add_child(l)

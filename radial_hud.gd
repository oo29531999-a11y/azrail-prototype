extends Control
class_name RadialHUD

## Circular gauges for Azrail:
## - Left circle: Red HP ring + numeric HP value
## - Right circle: Half-red / half-blue Bio-Energy ring + numeric Bio-Energy value

var hp: float = 100.0
var max_hp: float = 100.0
var energy: float = 50.0
var max_energy: float = 100.0
var ammo: int = 30
var weapon_id: int = 1
var wave: int = 1
var kills: int = 0
var recoil_spread: float = 0.0


func update_values(p_hp: float, p_max_hp: float, p_energy: float, p_max_energy: float, p_ammo: int, p_weapon_id: int, p_wave: int, p_kills: int) -> void:
	hp = p_hp
	max_hp = maxf(p_max_hp, 1.0)
	energy = p_energy
	max_energy = maxf(p_max_energy, 1.0)
	ammo = p_ammo
	weapon_id = p_weapon_id
	wave = p_wave
	kills = p_kills
	queue_redraw()


func set_recoil(amount: float) -> void:
	recoil_spread = amount
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var r: float = 42.0
	var hp_center := Vector2(68.0, 68.0)
	var bio_center := Vector2(174.0, 68.0)

	# --- Tactical 4-tick AK Crosshair at exact center of viewport (when Weapon 2 is active!) ---
	if weapon_id == 2 and hp > 0.0:
		var vp_c: Vector2 = get_viewport_rect().size * 0.5
		var gap: float = 7.0 + recoil_spread * 11.0
		var ln: float = 11.0
		var out_c := Color(0.02, 0.04, 0.04, 0.85)
		var fg_c := Color(0.95, 1.0, 0.92, 0.95)
		# Dark outline
		draw_line(vp_c + Vector2(-gap - ln, 0), vp_c + Vector2(-gap, 0), out_c, 4.5)
		draw_line(vp_c + Vector2(gap, 0), vp_c + Vector2(gap + ln, 0), out_c, 4.5)
		draw_line(vp_c + Vector2(0, -gap - ln), vp_c + Vector2(0, -gap), out_c, 4.5)
		draw_line(vp_c + Vector2(0, gap), vp_c + Vector2(0, gap + ln), out_c, 4.5)
		# Crisp inner crosshair ticks + center dot
		draw_line(vp_c + Vector2(-gap - ln, 0), vp_c + Vector2(-gap, 0), fg_c, 2.2)
		draw_line(vp_c + Vector2(gap, 0), vp_c + Vector2(gap + ln, 0), fg_c, 2.2)
		draw_line(vp_c + Vector2(0, -gap - ln), vp_c + Vector2(0, -gap), fg_c, 2.2)
		draw_line(vp_c + Vector2(0, gap), vp_c + Vector2(0, gap + ln), fg_c, 2.2)
		draw_circle(vp_c, 2.4, Color(1.0, 0.28, 0.22, 0.95))

	# --- 1. HP Circle (Red ring + exact number inside) ---
	var hp_ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	_draw_circle_bg(hp_center, r)
	if hp_ratio > 0.005:
		draw_arc(hp_center, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * hp_ratio, 48, Color(0.95, 0.18, 0.18), 8.0, true)
	var hp_str: String = "%d" % int(round(hp))
	_draw_centered_text(font, hp_center + Vector2(0, 6), hp_str, 26, Color(1.0, 0.42, 0.40))
	_draw_centered_text(font, hp_center + Vector2(0, 24), "HP", 11, Color(0.90, 0.72, 0.72))

	# --- 2. Bio-Energy Circle (Single solid electric blue color + exact number inside!) ---
	var bio_ratio: float = clampf(energy / max_energy, 0.0, 1.0)
	_draw_circle_bg(bio_center, r)
	if bio_ratio > 0.005:
		draw_arc(bio_center, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * bio_ratio, 48, Color(0.22, 0.58, 1.0), 8.0, true)
	var bio_str: String = "%d" % int(round(energy))
	_draw_centered_text(font, bio_center + Vector2(0, 6), bio_str, 26, Color(0.56, 0.80, 1.0))
	_draw_centered_text(font, bio_center + Vector2(0, 24), "БИО", 11, Color(0.68, 0.82, 1.0))

	# --- Compact status pill right next to the two circles ---
	var pill_rect := Rect2(Vector2(236, 46), Vector2(210, 44))
	draw_rect(pill_rect, Color(0.06, 0.08, 0.11, 0.78), true)
	draw_rect(pill_rect, Color(0.32, 0.38, 0.44, 0.85), false, 1.5)
	var w_txt: String = "[1] САБЛЯ" if weapon_id == 1 else "[2] КАЛАШ · %d" % ammo
	draw_string(font, Vector2(252, 67), w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.88, 0.98, 0.92))
	draw_string(font, Vector2(252, 84), "ВОЛНА %d  ·  УБИТО %d" % [wave, kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.74, 0.78))


func _draw_circle_bg(center: Vector2, r: float) -> void:
	draw_circle(center, r, Color(0.05, 0.07, 0.10, 0.84))
	draw_arc(center, r, 0.0, TAU, 48, Color(0.36, 0.42, 0.48, 0.85), 2.0, true)
	draw_arc(center, r - 6.0, 0.0, TAU, 48, Color(0.18, 0.20, 0.24, 0.9), 8.0, true)


func _draw_centered_text(font: Font, center: Vector2, text: String, size: int, color: Color) -> void:
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(font, Vector2(center.x - sz.x * 0.5, center.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

extends Control  # Наследование от базового узла интерфейса Control
class_name RadialHUD  # Глобальное имя класса радиального HUD

## Круговые индикаторы для Азраила + 7-уровневая эмблема ранга стиля DMC5 + прицел захвата цели:
## - Левый круг: красное кольцо HP + числовое значение здоровья
## - Правый круг: сплошное синее кольцо биоэнергии + числовое значение
## - Правая сторона экрана: эмблема ранга стиля D/C/B/A/S/SS/SSS с анимированной дугой и названием приёма
## - Экранный красный ромбический прицел фиксации на враге

var hp: float = 100.0  # Текущее здоровье игрока
var max_hp: float = 100.0  # Максимальное здоровье игрока
var energy: float = 50.0  # Текущий запас биоэнергии
var max_energy: float = 100.0  # Максимальный запас биоэнергии
var ammo: int = 30  # Текущее количество патронов
var weapon_id: int = 1  # Идентификатор активного оружия (1 — сабля, 2 — АК)
var wave: int = 1  # Номер текущей волны врагов
var kills: int = 0  # Счётчик убитых врагов
var recoil_spread: float = 0.0  # Текущий разброс прицела от отдачи

# Состояние интерфейса ранга стиля DMC5
var style_rank: String = ""  # Текущий буквенный ранг стиля (D..SSS)
var style_title: String = ""  # Текстовый заголовок текущего ранга стиля
var style_progress: float = 0.0  # Прогресс шкалы внутри текущего ранга (0..1)
var style_move: String = ""  # Название последнего выполненного приёма
var style_hits: int = 0  # Счётчик попаданий в текущем комбо
var style_pop: float = 0.0  # Коэффициент анимации увеличения эмблемы стиля
var rank_flash: float = 0.0  # Интенсивность вспышки при повышении ранга

# Состояние экранного прицела захвата цели
var lock_screen_pos: Vector2 = Vector2(-1000, -1000)  # Экранная позиция захваченной цели
var lock_active: bool = false  # Флаг активности захвата цели


func _process(delta: float) -> void:  # Покадровое обновление анимаций HUD
	var dirty: bool = false  # Флаг необходимости перерисовки интерфейса
	if style_pop > 0.001:  # Если анимация пульсации ранга ещё активна
		style_pop = move_toward(style_pop, 0.0, 4.8 * delta)  # Плавно уменьшаем пульсацию к нулю
		dirty = true  # Помечаем интерфейс для перерисовки
	if rank_flash > 0.001:  # Если вспышка повышения ранга ещё активна
		rank_flash = move_toward(rank_flash, 0.0, 2.6 * delta)  # Плавно гасим вспышку к нулю
		dirty = true  # Помечаем интерфейс для перерисовки
	if dirty:  # Если изменилось хотя бы одно анимируемое значение
		queue_redraw()  # Запрашиваем перерисовку узла Control


func update_values(p_hp: float, p_max_hp: float, p_energy: float, p_max_energy: float, p_ammo: int, p_weapon_id: int, p_wave: int, p_kills: int) -> void:  # Обновляет основные показатели игрока
	hp = p_hp  # Сохраняем текущее здоровье
	max_hp = maxf(p_max_hp, 1.0)  # Сохраняем максимум здоровья (не ниже 1, защита от деления на 0)
	energy = p_energy  # Сохраняем текущую биоэнергию
	max_energy = maxf(p_max_energy, 1.0)  # Сохраняем максимум биоэнергии (не ниже 1)
	ammo = p_ammo  # Сохраняем остаток патронов
	weapon_id = p_weapon_id  # Сохраняем индекс текущего оружия
	wave = p_wave  # Сохраняем номер волны
	kills = p_kills  # Сохраняем количество убийств
	queue_redraw()  # Перерисовываем HUD с новыми значениями


func update_style(rank: String, title: String, progress: float, move_name: String, hits: int, is_rank_up: bool) -> void:  # Обновляет данные счётчика стиля
	var changed_hits: bool = (hits != style_hits and hits > 0) or (move_name != style_move and move_name != "")  # Проверяем, было ли новое попадание или приём
	style_rank = rank  # Сохраняем буквенный ранг стиля
	style_title = title  # Сохраняем название ранга стиля
	style_progress = clampf(progress, 0.0, 1.0)  # Ограничиваем прогресс диапазоном 0..1
	style_move = move_name  # Сохраняем название приёма
	style_hits = hits  # Сохраняем число попаданий в комбо
	if is_rank_up:  # Если ранг стиля только что повысился
		style_pop = 1.0  # Запускаем полную пульсацию эмблемы
		rank_flash = 1.0  # Запускаем полную вспышку кольца
	elif changed_hits:  # Иначе если комбо или приём обновились
		style_pop = maxf(style_pop, 0.42)  # Запускаем лёгкий отскок эмблемы
	queue_redraw()  # Перерисовываем HUD


func update_lock_reticle(active: bool, screen_pos: Vector2) -> void:  # Обновляет состояние и координаты прицела захвата
	lock_active = active  # Включаем или выключаем отображение ромба захвата
	lock_screen_pos = screen_pos  # Сохраняем экранные координаты цели
	queue_redraw()  # Перерисовываем HUD


func set_recoil(amount: float) -> void:  # Задаёт величину разброса перекрестия от отдачи
	recoil_spread = amount  # Сохраняем текущую величину отдачи
	queue_redraw()  # Перерисовываем HUD


func _rank_color(rank: String) -> Color:  # Возвращает фирменный цвет для каждого ранга стиля
	match rank:  # Выбираем цвет по букве ранга
		"D": return Color(0.64, 0.68, 0.72)  # Серо-стальной цвет для ранга D
		"C": return Color(0.32, 0.74, 1.0)  # Голубой цвет для ранга C
		"B": return Color(0.30, 0.96, 0.56)  # Зелёный цвет для ранга B
		"A": return Color(1.0, 0.84, 0.24)  # Золотисто-жёлтый цвет для ранга A
		"S": return Color(1.0, 0.46, 0.18)  # Оранжевый цвет для ранга S
		"SS": return Color(1.0, 0.20, 0.26)  # Алый цвет для ранга SS
		"SSS": return Color(1.0, 0.92, 0.48)  # Ярко-золотой цвет для ранга SSS
	return Color(0.9, 0.9, 0.9)  # Резервный светло-серый цвет по умолчанию


func _draw() -> void:  # Основной метод отрисовки всех элементов HUD
	var font: Font = ThemeDB.fallback_font  # Получаем стандартный шрифт движка
	var vp: Vector2 = get_viewport_rect().size  # Получаем размер экрана (вьюпорта)
	var r: float = 42.0  # Радиус круговых шкал HP и биоэнергии
	var hp_center := Vector2(68.0, 68.0)  # Центр круга здоровья
	var bio_center := Vector2(174.0, 68.0)  # Центр круга биоэнергии

	# --- Ромбический прицел захвата цели, проецируемый на врага ---
	if lock_active:  # Если цель сейчас захвачена
		var lp: Vector2 = lock_screen_pos  # Копируем экранные координаты цели
		var d: float = 20.0  # Половина диагонали ромба прицела
		var lc := Color(1.0, 0.22, 0.18, 0.92)  # Полупрозрачный красный цвет прицела
		var pts := PackedVector2Array([  # Массив вершин замкнутого ромба
			lp + Vector2(0, -d),  # Верхняя вершина ромба
			lp + Vector2(d, 0),  # Правая вершина ромба
			lp + Vector2(0, d),  # Нижняя вершина ромба
			lp + Vector2(-d, 0),  # Левая вершина ромба
			lp + Vector2(0, -d)  # Замыкание контура обратно к верхней вершине
		])  # Конец описания вершин ромба
		draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.65), 5.0, true)  # Рисуем тёмную обводку для контраста
		draw_polyline(pts, lc, 2.2, true)  # Рисуем основную красную линию ромба
		draw_circle(lp, 3.0, Color(1.0, 0.88, 0.82))  # Рисуем яркую точку в центре ромба

	# --- Тактическое перекрестие АК из 4 рисок строго по центру экрана (оружие 2) ---
	if weapon_id == 2 and hp > 0.0:  # Показываем перекрестие только с АК и пока игрок жив
		var vp_c: Vector2 = vp * 0.5  # Точный центр вьюпорта
		var gap: float = 7.0 + recoil_spread * 11.0  # Зазор от центра с учётом отдачи
		var ln: float = 11.0  # Длина каждой риски перекрестия
		var out_c := Color(0.02, 0.04, 0.04, 0.85)  # Цвет тёмной обводки рисок
		var fg_c := Color(0.95, 1.0, 0.92, 0.95)  # Цвет самих светлых рисок
		draw_line(vp_c + Vector2(-gap - ln, 0), vp_c + Vector2(-gap, 0), out_c, 4.5)  # Обводка левой риски
		draw_line(vp_c + Vector2(gap, 0), vp_c + Vector2(gap + ln, 0), out_c, 4.5)  # Обводка правой риски
		draw_line(vp_c + Vector2(0, -gap - ln), vp_c + Vector2(0, -gap), out_c, 4.5)  # Обводка верхней риски
		draw_line(vp_c + Vector2(0, gap), vp_c + Vector2(0, gap + ln), out_c, 4.5)  # Обводка нижней риски
		draw_line(vp_c + Vector2(-gap - ln, 0), vp_c + Vector2(-gap, 0), fg_c, 2.2)  # Левая риска перекрестия
		draw_line(vp_c + Vector2(gap, 0), vp_c + Vector2(gap + ln, 0), fg_c, 2.2)  # Правая риска перекрестия
		draw_line(vp_c + Vector2(0, -gap - ln), vp_c + Vector2(0, -gap), fg_c, 2.2)  # Верхняя риска перекрестия
		draw_line(vp_c + Vector2(0, gap), vp_c + Vector2(0, gap + ln), fg_c, 2.2)  # Нижняя риска перекрестия
		draw_circle(vp_c, 2.4, Color(1.0, 0.28, 0.22, 0.95))  # Красная центральная точка прицела

	# --- 1. Круг HP (красное кольцо + точное число внутри) ---
	var hp_ratio: float = clampf(hp / max_hp, 0.0, 1.0)  # Нормализованная доля здоровья (0..1)
	_draw_circle_bg(hp_center, r)  # Рисуем фоновый круг шкалы HP
	if hp_ratio > 0.005:  # Если здоровье не нулевое
		draw_arc(hp_center, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * hp_ratio, 48, Color(0.95, 0.18, 0.18), 8.0, true)  # Рисуем красную дугу здоровья от верха по часовой стрелке
	var hp_str: String = "%d" % int(round(hp))  # Форматируем здоровье как целое число
	_draw_centered_text(font, hp_center + Vector2(0, 6), hp_str, 26, Color(1.0, 0.42, 0.40))  # Выводим число HP по центру круга
	_draw_centered_text(font, hp_center + Vector2(0, 24), "HP", 11, Color(0.90, 0.72, 0.72))  # Выводим подпись «HP» ниже числа

	# --- 2. Круг биоэнергии (сплошной синий цвет + точное число внутри) ---
	var bio_ratio: float = clampf(energy / max_energy, 0.0, 1.0)  # Нормализованная доля биоэнергии (0..1)
	_draw_circle_bg(bio_center, r)  # Рисуем фоновый круг шкалы биоэнергии
	if bio_ratio > 0.005:  # Если биоэнергия не нулевая
		draw_arc(bio_center, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * bio_ratio, 48, Color(0.22, 0.58, 1.0), 8.0, true)  # Рисуем синюю дугу биоэнергии от верха по часовой стрелке
	var bio_str: String = "%d" % int(round(energy))  # Форматируем биоэнергию как целое число
	_draw_centered_text(font, bio_center + Vector2(0, 6), bio_str, 26, Color(0.56, 0.80, 1.0))  # Выводим число биоэнергии по центру круга
	_draw_centered_text(font, bio_center + Vector2(0, 24), "БИО", 11, Color(0.68, 0.82, 1.0))  # Выводим подпись «БИО» ниже числа

	# --- Компактная плашка статуса ---
	var pill_rect := Rect2(Vector2(236, 46), Vector2(210, 44))  # Прямоугольник плашки оружия и волны
	draw_rect(pill_rect, Color(0.06, 0.08, 0.11, 0.78), true)  # Заливаем тёмный полупрозрачный фон плашки
	draw_rect(pill_rect, Color(0.32, 0.38, 0.44, 0.85), false, 1.5)  # Рисуем тонкую рамку плашки
	var w_txt: String = "[1] САБЛЯ" if weapon_id == 1 else "[2] КАЛАШ · %d" % ammo  # Формируем текст активного оружия и патронов
	draw_string(font, Vector2(252, 67), w_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.88, 0.98, 0.92))  # Выводим строку оружия
	draw_string(font, Vector2(252, 84), "ВОЛНА %d  ·  УБИТО %d" % [wave, kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.74, 0.78))  # Выводим номер волны и число убийств

	# --- 3. 7-уровневая эмблема ранга стиля DMC5 (правая сторона экрана) ---
	if style_rank != "":  # Рисуем эмблему только когда ранг активен
		var sc := Vector2(vp.x - 135.0, 168.0)  # Центр эмблемы ранга стиля справа
		var sr: float = 52.0 + style_pop * 10.0  # Радиус эмблемы с учётом анимации пульсации
		var col: Color = _rank_color(style_rank)  # Получаем цвет текущего ранга

		# Лёгкая тёмная подложка + кольцо свечения при повышении ранга
		draw_circle(sc, sr, Color(0.04, 0.05, 0.08, 0.80))  # Рисуем тёмный круг под эмблемой
		if rank_flash > 0.01:  # Если активна вспышка повышения ранга
			draw_arc(sc, sr + 8.0 + (1.0 - rank_flash) * 18.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, rank_flash * 0.85), 5.0, true)  # Рисуем расширяющееся светящееся кольцо
		draw_arc(sc, sr, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.35), 2.5, true)  # Рисуем тонкое внешнее кольцо цвета ранга
		draw_arc(sc, sr - 6.0, 0.0, TAU, 48, Color(0.16, 0.18, 0.22, 0.90), 8.0, true)  # Рисуем тёмную дорожку шкалы прогресса
		if style_progress > 0.005:  # Если прогресс внутри ранга не нулевой
			draw_arc(sc, sr - 6.0, -PI * 0.5, -PI * 0.5 + TAU * style_progress, 48, col, 8.0, true)  # Рисуем заполненную дугу прогресса ранга

		# Крупные стилизованные буквы ранга
		var fsize: int = (38 if style_rank.length() >= 3 else (46 if style_rank.length() == 2 else 54)) + int(style_pop * 12.0)  # Размер шрифта зависит от числа букв и пульсации
		_draw_centered_text(font, sc + Vector2(2, 16 + int(style_pop * 2)), style_rank, fsize, Color(0.0, 0.0, 0.0, 0.85))  # Рисуем тёмную тень букв ранга
		_draw_centered_text(font, sc + Vector2(0, 14 + int(style_pop * 2)), style_rank, fsize, col.lerp(Color.WHITE, rank_flash * 0.6))  # Рисуем основные буквы ранга со вспышкой к белому

		# Контрастная тёмная плашка, чтобы заголовок, счётчик ударов и приём читались поверх ярких ламп
		var badge_h: float = 28.0 + (22.0 if style_hits > 0 else 0.0) + (22.0 if style_move != "" else 0.0)  # Высота плашки по числу непустых строк
		var badge_w: float = maxf(188.0, font.get_string_size(style_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0)  # Ширина плашки по длине заголовка ранга
		var badge_rect := Rect2(Vector2(sc.x - badge_w * 0.5, sc.y + sr + 6.0), Vector2(badge_w, badge_h))  # Прямоугольник плашки под кругом ранга
		draw_rect(badge_rect, Color(0.03, 0.05, 0.08, 0.86), true)  # Заливаем фон плашки стиля
		draw_rect(badge_rect, Color(col.r, col.g, col.b, 0.55), false, 1.5)  # Рисуем рамку плашки в цвет ранга

		# Заголовок + счётчик попаданий + название приёма
		_draw_centered_text(font, sc + Vector2(0, sr + 25), style_title, 14, col)  # Выводим название ранга
		if style_hits > 0:  # Если есть попадания в комбо
			_draw_centered_text(font, sc + Vector2(0, sr + 47), "×%d" % style_hits, 20, Color(0.98, 1.0, 0.98))  # Выводим множитель/число ударов
		if style_move != "":  # Если передано название последнего приёма
			_draw_centered_text(font, sc + Vector2(0, sr + 69), style_move, 14, Color(0.55, 1.0, 0.78, 1.0))  # Выводим уведомление о приёме


func _draw_circle_bg(center: Vector2, r: float) -> void:  # Рисует стандартный фон кругового индикатора
	draw_circle(center, r, Color(0.05, 0.07, 0.10, 0.84))  # Заполняем тёмный полупрозрачный диск
	draw_arc(center, r, 0.0, TAU, 48, Color(0.36, 0.42, 0.48, 0.85), 2.0, true)  # Рисуем тонкую внешнюю металлическую окантовку
	draw_arc(center, r - 6.0, 0.0, TAU, 48, Color(0.18, 0.20, 0.24, 0.9), 8.0, true)  # Рисуем фоновую канавку под дугу прогресса


func _draw_centered_text(font: Font, center: Vector2, text: String, size: int, color: Color) -> void:  # Рисует текст, отцентрированный по горизонтали относительно точки
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)  # Вычисляем ширину и высоту строки
	draw_string(font, Vector2(center.x - sz.x * 0.5, center.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)  # Отрисовываем строку со смещением на половину ширины

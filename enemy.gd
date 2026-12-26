extends CharacterBody3D  # Базовый класс 3D-персонажа с физикой и столкновениями

## Разные классы гуманоидных биороботов Krios Biotics:
## - BRAWLER (0): тяжелый боец ближнего боя
## - LEAPER  (1): ловкий враг с ножом, приседает и ПРЫГАЕТ по воздуху на Азраила!
## - GUNNER  (2): вооружен АК/дробовиком, стреляет заметными светящимися очередями издалека
## - ELITE   (3): редкий боец с био-плазменной пушкой (много HP, большая награда!)

const BOT_MODEL = preload("res://bio_robot.glb")  # Предзагруженная 3D-модель биоробота

enum BotClass { BRAWLER = 0, LEAPER = 1, GUNNER = 2, ELITE = 3 }  # Типы (классы) врагов
enum BotState { STALK, WINDUP, SWIPE, LEAP_WINDUP, LEAP_AIR, SHOOT_AIM, STAGGER, LAUNCHED, KNOCKDOWN, DEAD }  # Состояния конечного автомата ИИ

@export var bot_class: BotClass = BotClass.BRAWLER  # Выбранный класс врага (доступен в инспекторе)
@export var is_boss: bool = false  # Флаг босса (усиленные параметры и особая логика)
@export var boss_name: String = "БОСС: ОХРАННИК-ПЕРЕРЫВЩИК KB-04"  # Имя босса для интерфейса
@export var max_hp: float = 110.0  # Максимальное здоровье врага
@export var stalk_speed: float = 2.0  # Скорость обычного преследования
@export var lunge_speed: float = 3.2  # Скорость рывка при сближении
@export var attack_damage: float = 12.0  # Урон одной атаки врага
@export var attack_range: float = 2.25  # Дистанция начала ближней атаки
@export var attack_cooldown: float = 2.1  # Пауза между ближними атаками

var hp: float = 110.0  # Текущее здоровье врага
var target: Node3D = null  # Ссылка на цель (игрока)
var attack_timer: float = 0.0  # Таймер перезарядки ближней атаки
var shoot_timer: float = 1.6  # Таймер перезарядки стрельбы
var leap_timer: float = 2.2  # Таймер перезарядки прыжка
var state_timer: float = 0.0  # Таймер длительности текущего состояния ИИ
var stagger_timer: float = 0.0  # Таймер оглушения (шатания) после удара
var flash_timer: float = 0.0  # Таймер вспышки материала при получении урона
var is_dead: bool = false  # Флаг смерти врага
var leap_dir: Vector3 = Vector3.FORWARD  # Зафиксированное направление прыжка

var bot_state: BotState = BotState.STALK  # Текущее состояние ИИ

var model_root: Node3D  # Корневой узел инстанцированной 3D-модели
var p_spine: Node3D  # Узел позвоночника/торса для анимации
var p_head: Node3D  # Узел головы для анимации
var p_leg_l: Node3D  # Узел левого бедра
var p_knee_l: Node3D  # Узел левого колена
var p_leg_r: Node3D  # Узел правого бедра
var p_knee_r: Node3D  # Узел правого колена
var p_arm_l: Node3D  # Узел левого плеча
var p_elbow_l: Node3D  # Узел левого локтя
var p_arm_r: Node3D  # Узел правого плеча
var p_elbow_r: Node3D  # Узел правого локтя

var gait_phase: float = 0.0  # Фаза цикла шага для процедурной походки
var anim_seed: float = 0.0  # Случайное смещение фаз анимаций конкретного бота
var alive_time: float = 0.0  # Время жизни врага (для дыхания и рывков)
var twitch_timer: float = 0.0  # Таймер до следующего подергивания головы
var twitch_head: Vector3 = Vector3.ZERO  # Текущий угол подергивания головы
var strafe_sign: float = 1.0  # Направление бокового обхода (+1 или -1)
var strafe_timer: float = 2.0  # Таймер смены стороны обхода
var dead_time: float = 0.0  # Время, прошедшее с момента смерти
var spark_timer: float = 0.0  # Таймер до следующей искры замыкания трупа
var fall_side: float = 1.0  # Сторона завала тела при смерти (+1 или -1)
var juggle_gravity_scale: float = 1.0  # Множитель гравитации при воздушном жонглировании
var knock_bounced: bool = false  # Флаг уже выполненного отскока от пола
var airborne_time: float = 0.0  # Время пребывания в воздухе
var col_shape_node: CollisionShape3D  # Ссылка на узел коллизии тела
var mesh_nodes: Array[MeshInstance3D] = []  # Список всех мешей модели для вспышки урона
var hit_mat: StandardMaterial3D  # Светящийся материал вспышки попадания
var original_mats: Dictionary = {}  # Словарь исходных материалов каждого меша

signal died(enemy: Node3D)  # Сигнал о смерти врага
signal boss_hp_changed(hp: float, max_hp: float, bname: String)  # Сигнал обновления HP босса для HUD
signal robot_shot(origin: Vector3, end_pos: Vector3, color: Color)  # Сигнал выстрела для отрисовки трассера


func _ready() -> void:  # Инициализация врага при появлении в сцене
	add_to_group("enemies")  # Добавляем в группу врагов для поиска и разделения
	collision_layer = 4  # Помещаем тело на физический слой врагов (бит 3)
	collision_mask = 1 | 2 | 4  # Столкновения с окружением, игроком и другими врагами
	anim_seed = randf() * 100.0  # Задаем случайное смещение анимаций
	gait_phase = randf() * TAU  # Случайная начальная фаза шага (0..2*PI)
	twitch_timer = randf_range(0.8, 2.5)  # Случайная пауза до первого тика головы
	strafe_sign = 1.0 if randf() > 0.5 else -1.0  # Случайный выбор начальной стороны стрейфа
	strafe_timer = randf_range(1.6, 3.4)  # Случайная длительность стрейфа в одну сторону
	shoot_timer = randf_range(1.2, 2.4)  # Случайная начальная задержка перед выстрелом
	leap_timer = randf_range(1.8, 3.2)  # Случайная начальная задержка перед прыжком

	if is_boss:  # Если этот враг отмечен как босс
		bot_class = BotClass.BRAWLER  # Босс использует базовый класс BRAWLER
		max_hp = 480.0  # Увеличенный запас здоровья босса
		stalk_speed = 2.65  # Повышенная скорость преследования босса
		lunge_speed = 4.2  # Быстрый рывок босса при сближении
		attack_damage = 22.0  # Повышенный урон атак босса
		attack_range = 3.1  # Увеличенная дальность ближней атаки
		attack_cooldown = 1.25  # Сокращенная пауза между атаками
		scale = Vector3(1.56, 1.56, 1.56)  # Увеличенный размер модели босса
	else:  # Настройка параметров обычных врагов по классу
		match bot_class:  # Ветвление по выбранному классу бота
			BotClass.LEAPER:  # Настройки ловкого прыгуна с ножом
				max_hp = 95.0  # Сниженное здоровье прыгуна
				stalk_speed = 2.6  # Высокая скорость преследования
				lunge_speed = 4.2  # Быстрый рывок при сближении
				attack_damage = 16.0  # Повышенный урон ножом
				scale = Vector3(0.94, 1.04, 0.94)  # Более узкий и вытянутый силуэт
			BotClass.GUNNER:  # Настройки стрелка
				max_hp = 100.0  # Стандартно-легкий запас здоровья стрелка
				stalk_speed = 1.7  # Замедленная скорость передвижения
				lunge_speed = 2.4  # Осторожное сближение
				attack_damage = 10.0  # Урон очереди/атаки стрелка
				attack_cooldown = 2.3  # Увеличенная пауза между ближними ударами
			BotClass.ELITE:  # Настройки элитного бойца с плазменной пушкой
				max_hp = 170.0  # Высокий запас здоровья элиты
				stalk_speed = 1.8  # Тяжелая поступь элиты
				lunge_speed = 2.6  # Небыстрый рывок элиты
				attack_damage = 18.0  # Высокий урон плазменной пушки и ударов
				scale = Vector3(1.16, 1.16, 1.16)  # Крупный силуэт элитного бойца
	hp = max_hp  # Выставляем текущее здоровье равным максимальному

	var col := CollisionShape3D.new()  # Создаем узел коллизии для врага
	var cap := CapsuleShape3D.new()  # Создаем капсульную форму столкновения
	cap.radius = 0.44  # Радиус капсулы тела
	cap.height = 2.0  # Полная высота капсулы тела
	col.shape = cap  # Назначаем капсулу узлу коллизии
	col.position.y = 1.0  # Поднимаем центр капсулы на половину высоты над полом
	col_shape_node = col  # Сохраняем ссылку для отключения при смерти
	add_child(col)  # Добавляем коллизию в дерево узлов врага

	model_root = BOT_MODEL.instantiate()  # Создаем экземпляр 3D-модели биоробота
	add_child(model_root)  # Присоединяем модель к узлу врага

	p_spine = _find_node(model_root, "Bot_Spine")  # Ищем узел торса в модели
	p_head = _find_node(model_root, "Bot_Head")  # Ищем узел головы в модели
	p_leg_l = _find_node(model_root, "Bot_Leg_L")  # Ищем узел левого бедра
	p_knee_l = _find_node(model_root, "Bot_Knee_L")  # Ищем узел левого колена
	p_leg_r = _find_node(model_root, "Bot_Leg_R")  # Ищем узел правого бедра
	p_knee_r = _find_node(model_root, "Bot_Knee_R")  # Ищем узел правого колена
	p_arm_l = _find_node(model_root, "Bot_Arm_L")  # Ищем узел левого плеча
	p_elbow_l = _find_node(model_root, "Bot_Elbow_L")  # Ищем узел левого локтя
	p_arm_r = _find_node(model_root, "Bot_Arm_R")  # Ищем узел правого плеча
	p_elbow_r = _find_node(model_root, "Bot_Elbow_R")  # Ищем узел правого локтя

	_attach_class_gear()  # Прикрепляем оружие согласно классу врага

	hit_mat = StandardMaterial3D.new()  # Создаем материал вспышки при попадании
	hit_mat.albedo_color = Color(1.0, 0.92, 0.85)  # Светлый теплый базовый цвет вспышки
	hit_mat.emission_enabled = true  # Включаем самосвечение материала
	hit_mat.emission = Color(1.0, 0.35, 0.18)  # Оранжево-красный цвет свечения
	hit_mat.emission_energy_multiplier = 2.4  # Яркость вспышки при уроне
	_collect_meshes(model_root)  # Собираем все меши и сохраняем их исходные материалы


func _attach_class_gear() -> void:  # Процедурно создает и крепит оружие в правую руку
	# Крепим аккуратно в правую кисть робота, явно выдвигая вперед (+Z)!
	var attach_r: Node3D = p_elbow_r if p_elbow_r else model_root  # Родительский узел крепления (локоть или корень)
	var hand_pos := Vector3(0.03, -0.34, 0.08)  # Локальное смещение до правой кисти

	if bot_class == BotClass.LEAPER:  # Снаряжение класса LEAPER: тактический нож
		# Острый составной тактический нож (навершие, рукоять, гарда, клинок, острие!)
		var kroot := Node3D.new()  # Корневой узел для всех деталей ножа
		kroot.position = hand_pos + Vector3(0.02, 0.0, 0.06)  # Позиция ножа в руке со смещением вперед
		attach_r.add_child(kroot)  # Присоединяем нож к руке

		var m_grip := StandardMaterial3D.new()  # Материал рукояти
		m_grip.albedo_color = Color(0.09, 0.10, 0.11); m_grip.metallic = 0.3; m_grip.roughness = 0.72  # Темная матовая поверхность рукояти
		var m_guard := StandardMaterial3D.new()  # Материал гарды и навершия
		m_guard.albedo_color = Color(0.24, 0.26, 0.28); m_guard.metallic = 0.90; m_guard.roughness = 0.28  # Темный полированный металл
		var m_steel := StandardMaterial3D.new()  # Материал стального клинка
		m_steel.albedo_color = Color(0.84, 0.88, 0.94); m_steel.metallic = 0.96; m_steel.roughness = 0.14  # Яркая зеркальная сталь
		var m_edge := StandardMaterial3D.new()  # Материал раскаленной режущей кромки
		m_edge.albedo_color = Color(1.0, 0.26, 0.16)  # Красно-оранжевый цвет кромки
		m_edge.emission_enabled = true; m_edge.emission = Color(1.0, 0.22, 0.14); m_edge.emission_energy_multiplier = 3.2  # Яркое свечение нагретого лезвия

		# Навершие
		var pom := MeshInstance3D.new(); var pm := CylinderMesh.new()  # Меш и цилиндр для навершия
		pm.top_radius = 0.028; pm.bottom_radius = 0.022; pm.height = 0.04  # Размеры цилиндра навершия
		pom.mesh = pm; pom.position = Vector3(0, 0, -0.10); pom.rotation_degrees = Vector3(90, 0, 0); pom.material_override = m_guard  # Позиция, поворот и материал навершия
		kroot.add_child(pom)  # Добавляем навершие к ножу
		# Рифленая рукоять
		var hilt := MeshInstance3D.new(); var hm := CylinderMesh.new()  # Меш и цилиндр для рукояти
		hm.top_radius = 0.024; hm.bottom_radius = 0.026; hm.height = 0.18  # Размеры рукояти
		hilt.mesh = hm; hilt.position = Vector3(0, 0, 0.0); hilt.rotation_degrees = Vector3(90, 0, 0); hilt.material_override = m_grip  # Позиция, поворот и материал рукояти
		kroot.add_child(hilt)  # Добавляем рукоять к ножу
		# Гарда (крестовина)
		var grd := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3(0.045, 0.15, 0.024)  # Меш и размеры поперечной гарды
		grd.mesh = gm; grd.position = Vector3(0, 0, 0.095); grd.material_override = m_guard  # Позиция и материал гарды
		kroot.add_child(grd)  # Добавляем гарду к ножу
		# Основной стальной клинок со скосом
		var blade := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.014, 0.072, 0.40)  # Меш и размеры основной части клинка
		blade.mesh = bm; blade.position = Vector3(0, 0, 0.30); blade.material_override = m_steel  # Позиция и стальной материал клинка
		kroot.add_child(blade)  # Добавляем клинок к ножу
		# Заостренный кончик (сплюснутая призма-клин!)
		var tip := MeshInstance3D.new(); var tm := PrismMesh.new(); tm.size = Vector3(0.072, 0.22, 0.014)  # Меш и призма для острия
		tip.mesh = tm; tip.position = Vector3(0, 0, 0.60); tip.rotation_degrees = Vector3(90, 0, 90); tip.material_override = m_steel  # Позиция, ориентация и материал острия
		kroot.add_child(tip)  # Добавляем острие к ножу
		# Тонкая раскаленная полоска режущей кромки
		var edge := MeshInstance3D.new(); var em := BoxMesh.new(); em.size = Vector3(0.008, 0.012, 0.46)  # Меш и размеры светящейся кромки
		edge.mesh = em; edge.position = Vector3(0, -0.036, 0.32); edge.material_override = m_edge  # Позиция и светящийся материал кромки
		kroot.add_child(edge)  # Добавляем кромку к ножу

	elif bot_class == BotClass.GUNNER:  # Снаряжение класса GUNNER: автомат/дробовик
		# Четкий силуэт винтовки/дробовика, направленный прямо вперед вне корпуса!
		var gun_root := Node3D.new()  # Корневой узел для деталей оружия
		gun_root.position = hand_pos + Vector3(0.03, 0.02, 0.18)  # Позиция оружия в руке со смещением вперед
		attach_r.add_child(gun_root)  # Присоединяем оружие к руке

		var gm := StandardMaterial3D.new()  # Металлический материал ствольной коробки
		gm.albedo_color = Color(0.14, 0.15, 0.17); gm.metallic = 0.88; gm.roughness = 0.34  # Темный оружейный металл
		var wm := StandardMaterial3D.new()  # Материал деревянного приклада
		wm.albedo_color = Color(0.38, 0.20, 0.10); wm.roughness = 0.55  # Коричневое матовое дерево

		var rec := MeshInstance3D.new()  # Меш ствольной коробки
		var rm := BoxMesh.new(); rm.size = Vector3(0.065, 0.10, 0.34)  # Размеры ствольной коробки
		rec.mesh = rm; rec.material_override = gm  # Назначение меша и металлического материала
		gun_root.add_child(rec)  # Добавляем ствольную коробку

		var stock := MeshInstance3D.new()  # Меш приклада
		var stm := BoxMesh.new(); stm.size = Vector3(0.055, 0.10, 0.26)  # Размеры приклада
		stock.mesh = stm; stock.position = Vector3(0.0, -0.01, -0.28); stock.material_override = wm  # Позиция сзади и деревянный материал
		gun_root.add_child(stock)  # Добавляем приклад

		var brl := MeshInstance3D.new()  # Меш ствола
		var brm := BoxMesh.new(); brm.size = Vector3(0.034, 0.038, 0.48)  # Размеры длинного ствола
		brl.mesh = brm; brl.position = Vector3(0.0, 0.02, 0.40); brl.material_override = gm  # Позиция спереди и металлический материал
		gun_root.add_child(brl)  # Добавляем ствол

		var mag := MeshInstance3D.new()  # Меш магазина
		var mgm := BoxMesh.new(); mgm.size = Vector3(0.04, 0.17, 0.075)  # Размеры рожка магазина
		mag.mesh = mgm; mag.position = Vector3(0.0, -0.12, 0.10); mag.rotation_degrees = Vector3(-18, 0, 0); mag.material_override = gm  # Позиция, наклон и материал магазина
		gun_root.add_child(mag)  # Добавляем магазин

	elif bot_class == BotClass.ELITE:  # Снаряжение класса ELITE: био-плазменная пушка
		# Редкая крупная синяя био-плазменная пушка, заметно выступающая вперед!
		var c_root := Node3D.new()  # Корневой узел плазменной пушки
		c_root.position = hand_pos + Vector3(0.05, 0.02, 0.24)  # Позиция пушки в руке со смещением вперед
		attach_r.add_child(c_root)  # Присоединяем пушку к руке

		var cm_dark := StandardMaterial3D.new()  # Темный корпус пушки
		cm_dark.albedo_color = Color(0.14, 0.18, 0.22); cm_dark.metallic = 0.88; cm_dark.roughness = 0.28  # Темный стальной сплав корпуса
		var cm_glow := StandardMaterial3D.new()  # Светящийся материал плазменного узла
		cm_glow.albedo_color = Color(0.22, 0.78, 1.0)  # Голубой базовый цвет плазмы
		cm_glow.emission_enabled = true; cm_glow.emission = Color(0.18, 0.72, 1.0); cm_glow.emission_energy_multiplier = 4.5  # Интенсивное голубое свечение катушки

		var body := MeshInstance3D.new()  # Меш корпуса пушки
		var bm := BoxMesh.new(); bm.size = Vector3(0.14, 0.16, 0.62)  # Массивные габариты корпуса
		body.mesh = bm; body.material_override = cm_dark  # Назначение меша и темного материала
		c_root.add_child(body)  # Добавляем корпус пушки

		var coil := MeshInstance3D.new()  # Меш излучающей плазменной катушки
		var clm := CylinderMesh.new(); clm.top_radius = 0.065; clm.bottom_radius = 0.065; clm.height = 0.44  # Размеры цилиндра катушки
		coil.mesh = clm; coil.position = Vector3(0.0, 0.01, 0.34); coil.rotation_degrees = Vector3(90, 0, 0); coil.material_override = cm_glow  # Позиция, поворот вперед и светящийся материал
		c_root.add_child(coil)  # Добавляем катушку к пушке


func _find_node(root: Node, target_name: String) -> Node3D:  # Рекурсивный поиск узла Node3D по имени
	if root.name == target_name and root is Node3D:  # Если текущий узел подходит по имени и типу
		return root  # Возвращаем найденный узел
	for ch in root.get_children():  # Обходим всех дочерних узлов
		var f: Node3D = _find_node(ch, target_name)  # Рекурсивно ищем внутри потомка
		if f: return f  # Если узел найден, сразу возвращаем его
	return null  # Если ничего не найдено, возвращаем null


func _collect_meshes(node: Node) -> void:  # Рекурсивно собирает все MeshInstance3D и их материалы
	if node is MeshInstance3D:  # Если узел является мешем
		mesh_nodes.append(node)  # Сохраняем ссылку в массив мешей
		original_mats[node] = node.material_override  # Запоминаем исходный материал меша
	for ch in node.get_children():  # Перебираем дочерние узлы
		_collect_meshes(ch)  # Рекурсивно обходим потомков


func _physics_process(delta: float) -> void:  # Главный цикл физики, ИИ и анимации врага
	if is_dead:  # Если враг уже мертв
		_process_dead_corpse(delta)  # Обновляем анимацию падения и искры трупа
		return  # Прекращаем логику живого врага

	alive_time += delta  # Накапливаем время жизни
	if attack_timer > 0.0: attack_timer -= delta  # Уменьшаем таймер ближней атаки
	if shoot_timer > 0.0: shoot_timer -= delta  # Уменьшаем таймер стрельбы
	if leap_timer > 0.0: leap_timer -= delta  # Уменьшаем таймер прыжка
	if state_timer > 0.0: state_timer -= delta  # Уменьшаем таймер текущего состояния

	twitch_timer -= delta  # Уменьшаем таймер до следующего подергивания головы
	if twitch_timer <= 0.0:  # Пора сделать жуткий рывок головой
		twitch_timer = randf_range(0.9, 2.8)  # Случайный интервал до следующего тика
		twitch_head = Vector3(randf_range(-0.10, 0.14), randf_range(-0.22, 0.22), randf_range(-0.24, 0.24))  # Случайный резкий поворот головы
	twitch_head = twitch_head.lerp(Vector3.ZERO, 4.0 * delta)  # Плавно возвращаем голову в исходное положение

	if flash_timer > 0.0:  # Если активна вспышка от попадания
		flash_timer -= delta  # Уменьшаем оставшееся время вспышки
		if flash_timer <= 0.0:  # Когда время вспышки истекло
			for m in mesh_nodes:  # Перебираем все меши врага
				if is_instance_valid(m):  # Проверяем, что меш еще существует
					m.material_override = original_mats.get(m, null)  # Возвращаем исходный материал меша

	if not is_on_floor():  # Если враг находится в воздухе
		var grav: float = 24.0 * (juggle_gravity_scale if bot_state == BotState.LAUNCHED else 1.0)  # Гравитация (ослаблена во время жонглирования)
		velocity.y -= grav * delta  # Применяем ускорение свободного падения
		airborne_time += delta  # Накапливаем время в воздухе
	else:  # Если враг стоит на полу
		airborne_time = 0.0  # Сбрасываем таймер полета
		juggle_gravity_scale = 1.0  # Восстанавливаем обычную гравитацию

	var dist: float = 999.0  # Расстояние до цели по умолчанию (очень далеко)
	var dir_to_target: Vector3 = Vector3.FORWARD  # Направление на цель по умолчанию
	if target and is_instance_valid(target):  # Если цель задана и валидна
		var to_t: Vector3 = target.global_position - global_position  # Вектор от врага к цели
		to_t.y = 0.0  # Игнорируем вертикальную разницу
		dist = to_t.length()  # Вычисляем горизонтальную дистанцию
		if dist > 0.01:  # Защита от деления на ноль
			dir_to_target = to_t / dist  # Нормализуем вектор направления к цели

	# Агрессия только когда Азраил ближе 24 м (чтобы комнаты не агрились одновременно!)
	var aggro: bool = (dist < 24.0) or (is_boss and dist < 34.0)  # Флаг обнаружения и преследования игрока

	# ЗАЩИТА ОТ СТЕКАНИЯ НА ГОЛОВЕ: не даем роботу (или прыгуну!) приземлиться и застрять на голове Азраила!
	if target and is_instance_valid(target) and bot_state not in [BotState.LAUNCHED, BotState.KNOCKDOWN]:  # Проверяем только вне джаггла и нокдауна
		var dy_above: float = global_position.y - target.global_position.y  # Высота врага относительно игрока
		if dy_above > 0.72 and dist < 1.55:  # Если враг завис прямо над головой игрока
			var away: Vector3 = -dir_to_target if dist > 0.05 else Vector3(cos(anim_seed), 0.0, sin(anim_seed))  # Вектор соскальзывания в сторону
			velocity.x = away.x * 8.5  # Резко отталкиваем по X от игрока
			velocity.z = away.z * 8.5  # Резко отталкиваем по Z от игрока
			velocity.y = maxf(velocity.y, 1.6)  # Небольшой подброс вверх для свободного схода
			if bot_state == BotState.LEAP_AIR:  # Если это произошло в полете прыгуна
				bot_state = BotState.STALK  # Возвращаем в состояние преследования
				attack_timer = 1.4  # Ставим паузу перед следующей атакой
			move_and_slide()  # Немедленно применяем смещение
			_update_uncanny_animation(delta)  # Обновляем анимацию
			return  # Пропускаем остальную логику кадра

	# Умный обход препятствий, флангирование и разделение союзников!
	strafe_timer -= delta  # Уменьшаем таймер смены направления стрейфа
	if strafe_timer <= 0.0:  # Если пора сменить сторону обхода
		strafe_timer = randf_range(1.6, 3.4)  # Выбираем новую случайную длительность
		strafe_sign = -strafe_sign  # Меняем знак направления стрейфа
	var sep_force := _compute_enemy_separation()  # Считаем силу отталкивания от соседних врагов
	var steer_dir := _steer_around_obstacles(dir_to_target)  # Корректируем направление с учетом препятствий

	match bot_state:  # Конечный автомат поведения ИИ
		BotState.STALK:  # Состояние преследования и выбора атаки
			if not aggro:  # Если игрок вне зоны обнаружения
				velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)  # Плавно тормозим по X
				velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)  # Плавно тормозим по Z
			elif (is_boss or bot_class == BotClass.LEAPER) and dist > 4.2 and dist < 12.5 and leap_timer <= 0.0 and is_on_floor() and _has_los():  # Условия для прыжковой атаки
				bot_state = BotState.LEAP_WINDUP  # Переходим к приседанию перед прыжком
				state_timer = 0.34 if is_boss else 0.36  # Время подготовки к прыжку
				leap_dir = dir_to_target  # Фиксируем вектор прыжка на игрока
				rotation.y = atan2(dir_to_target.x, dir_to_target.z)  # Поворачиваемся лицом к цели
			elif (is_boss or bot_class == BotClass.GUNNER or bot_class == BotClass.ELITE) and dist > 5.5 and dist < 18.0 and shoot_timer <= 0.0 and _has_los():  # Условия для выстрела
				bot_state = BotState.SHOOT_AIM  # Переходим к прицеливанию
				state_timer = 0.45 if is_boss else (0.55 if bot_class == BotClass.GUNNER else 0.72)  # Задержка перед выстрелом по классу
				rotation.y = atan2(dir_to_target.x, dir_to_target.z)  # Поворачиваемся лицом к цели
			elif (bot_class == BotClass.GUNNER or bot_class == BotClass.ELITE) and dist < 7.5:  # Стрелки держат дистанцию, если игрок близко
				# Умный дальний ИИ: отступает и стрейфится вбок, когда Азраил сближается!
				var flank := Vector3(-dir_to_target.z, 0.0, dir_to_target.x) * strafe_sign  # Перпендикулярный вектор бокового обхода
				var move_v := (-dir_to_target * 0.75 + flank * 0.65 + sep_force).normalized() * (stalk_speed * 0.95)  # Вектор отхода с учетом стрейфа и разделения
				velocity.x = move_toward(velocity.x, move_v.x, 12.0 * delta)  # Плавно ускоряемся по X
				velocity.z = move_toward(velocity.z, move_v.z, 12.0 * delta)  # Плавно ускоряемся по Z
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 7.5 * delta)  # Поворачиваемся к игроку во время отхода
			elif dist > attack_range:  # Если нужно сблизиться для удара
				var spd: float = lunge_speed if dist < 5.5 else stalk_speed  # Ускоряемся вблизи игрока
				var flank := Vector3(-steer_dir.z, 0.0, steer_dir.x) * strafe_sign * (0.34 if dist > 3.6 else 0.12)  # Вектор легкого флангирования
				var move_v := (steer_dir + flank + sep_force).normalized() * spd  # Итоговый вектор движения с обходом и разделением
				velocity.x = move_toward(velocity.x, move_v.x, 14.0 * delta)  # Плавно задаем скорость по X
				velocity.z = move_toward(velocity.z, move_v.z, 14.0 * delta)  # Плавно задаем скорость по Z
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 7.0 * delta)  # Плавно доворачиваемся к цели
			else:  # Если игрок в радиусе ближней атаки
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)  # Останавливаемся по X
				velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)  # Останавливаемся по Z
				rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 8.5 * delta)  # Доворачиваемся точно на цель
				if attack_timer <= 0.0:  # Если атака не на перезарядке
					bot_state = BotState.WINDUP  # Начинаем замах перед ударом
					state_timer = 0.58  # Длительность замаха

		BotState.LEAP_WINDUP:  # Подготовка (приседание) перед прыжком
			velocity.x = 0.0; velocity.z = 0.0  # Останавливаемся на время подготовки
			if state_timer <= 0.0:  # Когда подготовка завершена
				bot_state = BotState.LEAP_AIR  # Переходим в фазу полета
				velocity = leap_dir * 12.5 + Vector3(0.0, 8.8, 0.0)  # Задаем импульс прыжка вперед и вверх
				leap_timer = 3.6  # Устанавливаем перезарядку прыжка

		BotState.LEAP_AIR:  # Фаза полета во время прыжковой атаки
			if is_on_floor() and velocity.y <= 0.0:  # При приземлении на пол
				if target and is_instance_valid(target) and dist <= 2.6:  # Если игрок оказался в зоне поражения
					if target.has_method("take_damage"):  # Проверяем наличие метода получения урона
						target.take_damage(attack_damage)  # Наносим урон от прыжка
				attack_timer = 1.6  # Пауза перед следующей атакой
				bot_state = BotState.STALK  # Возвращаемся к преследованию

		BotState.SHOOT_AIM:  # Прицеливание перед выстрелом
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)  # Тормозим по X во время прицеливания
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)  # Тормозим по Z во время прицеливания
			rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 8.0 * delta)  # Отслеживаем цель поворотом
			if state_timer <= 0.0:  # Когда время прицеливания вышло
				_fire_robot_weapon()  # Выполняем выстрел
				shoot_timer = 2.4 if bot_class == BotClass.GUNNER else 2.8  # Перезарядка выстрела по классу
				bot_state = BotState.STALK  # Возвращаемся к преследованию

		BotState.WINDUP:  # Замах перед ближним ударом
			velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)  # Останавливаемся по X
			velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)  # Останавливаемся по Z
			rotation.y = lerp_angle(rotation.y, atan2(dir_to_target.x, dir_to_target.z), 5.0 * delta)  # Медленно доводим корпус на цель
			if state_timer <= 0.0:  # Когда замах завершен
				bot_state = BotState.SWIPE  # Переходим в фазу удара
				state_timer = 0.36  # Длительность самого взмаха
				velocity.x = dir_to_target.x * 5.2  # Короткий выпад по X к цели
				velocity.z = dir_to_target.z * 5.2  # Короткий выпад по Z к цели
				if target and is_instance_valid(target) and dist <= attack_range + 0.65:  # Проверка попадания с небольшим допуском
					if target.has_method("take_damage"):  # Проверяем наличие метода урона
						target.take_damage(attack_damage)  # Наносим урон игроку

		BotState.SWIPE:  # Активная фаза ближнего удара (выпад)
			velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)  # Замедляем выпад по X
			velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)  # Замедляем выпад по Z
			if state_timer <= 0.0:  # По завершении удара
				attack_timer = attack_cooldown  # Запускаем перезарядку ближней атаки
				bot_state = BotState.STALK  # Возвращаемся к преследованию

		BotState.STAGGER:  # Состояние оглушения (шатания) после попадания
			velocity.x = move_toward(velocity.x, 0.0, 11.0 * delta)  # Гасим горизонтальную скорость по X
			velocity.z = move_toward(velocity.z, 0.0, 11.0 * delta)  # Гасим горизонтальную скорость по Z
			stagger_timer -= delta  # Уменьшаем таймер оглушения
			if stagger_timer <= 0.0:  # Когда оглушение закончилось
				bot_state = BotState.STALK  # Возвращаемся в обычный режим

		BotState.LAUNCHED:  # Состояние подброса в воздух (жонглирование)
			# Воздушное жонглирование в духе DMC5: мягкое сопротивление, пониженная гравитация после удара, отскок при падении!
			velocity.x = move_toward(velocity.x, 0.0, 4.5 * delta)  # Слабое торможение в воздухе по X
			velocity.z = move_toward(velocity.z, 0.0, 4.5 * delta)  # Слабое торможение в воздухе по Z
			juggle_gravity_scale = move_toward(juggle_gravity_scale, 0.92, 0.55 * delta)  # Плавно возвращаем гравитацию к почти полной
			if is_on_floor() and velocity.y <= 0.0 and airborne_time > 0.04:  # При касании пола после полета
				if not knock_bounced and absf(velocity.y) > 9.0:  # Если скорость падения велика и отскока еще не было
					# Жесткий отскок от пола (после Helm Breaker или высокого падения)!
					knock_bounced = true  # Отмечаем, что отскок уже выполнен
					velocity.y = 5.4  # Подбрасываем врага обратно вверх
					juggle_gravity_scale = 0.95  # Почти обычная гравитация для отскока
				else:  # Иначе укладываем врага в нокдаун
					bot_state = BotState.KNOCKDOWN  # Переходим в состояние лежащего на полу
					state_timer = 0.85  # Время пребывания в нокдауне
					knock_bounced = false  # Сбрасываем флаг отскока
					juggle_gravity_scale = 1.0  # Восстанавливаем полную гравитацию

		BotState.KNOCKDOWN:  # Состояние нокдауна (враг сбит на пол)
			velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)  # Быстро тормозим скольжение по X
			velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)  # Быстро тормозим скольжение по Z
			if state_timer <= 0.0:  # Когда время нокдауна вышло
				bot_state = BotState.STALK  # Враг встает и возвращается в бой
				attack_timer = maxf(attack_timer, 0.65)  # Небольшая пауза перед первой атакой

	_update_uncanny_animation(delta)  # Обновляем процедурную анимацию тела
	move_and_slide()  # Выполняем физическое перемещение с учетом столкновений


func _compute_enemy_separation() -> Vector3:  # Вычисляет вектор отталкивания от соседних врагов
	var push := Vector3.ZERO  # Суммарная сила отталкивания
	for other in get_tree().get_nodes_in_group("enemies"):  # Перебираем всех врагов в сцене
		if other == self or not (other is Node3D) or not is_instance_valid(other):  # Пропускаем себя и невалидные узлы
			continue  # К следующему врагу
		var d_vec: Vector3 = global_position - other.global_position  # Вектор от соседа к этому врагу
		d_vec.y = 0.0  # Работаем только в горизонтальной плоскости
		var d: float = d_vec.length()  # Расстояние до соседа
		if d > 0.01 and d < 1.65:  # Если сосед ближе порога разделения
			push += d_vec.normalized() * ((1.65 - d) / 1.65) * 1.4  # Добавляем силу, обратно пропорциональную дистанции
	return push  # Возвращаем суммарный вектор разделения


func _steer_around_obstacles(desired: Vector3) -> Vector3:  # Обходит стены и ящики с помощью боковых лучей
	if desired.length_squared() < 0.01:  # Если желаемого направления почти нет
		return desired  # Возвращаем его без изменений
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state  # Получаем доступ к физическим запросам
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)  # Точка старта лучей на уровне груди
	var q := PhysicsRayQueryParameters3D.create(origin, origin + desired * 2.2)  # Центральный луч проверки препятствия спереди
	q.collision_mask = 1  # Проверяем только слой статического окружения
	q.exclude = [get_rid()]  # Исключаем собственное тело из проверки
	if space_state.intersect_ray(q).is_empty():  # Если путь спереди свободен
		return desired  # Идем прямо по желаемому направлению
	# Проверяем левый и правый «усы» под углом 50 градусов, чтобы плавно обходить ящики и колонны!
	var left_dir: Vector3 = desired.rotated(Vector3.UP, 0.88).normalized()  # Направление левого луча (~50 градусов)
	var right_dir: Vector3 = desired.rotated(Vector3.UP, -0.88).normalized()  # Направление правого луча (~-50 градусов)
	var ql := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * 2.5); ql.collision_mask = 1; ql.exclude = [get_rid()]  # Параметры левого луча
	var qr := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * 2.5); qr.collision_mask = 1; qr.exclude = [get_rid()]  # Параметры правого луча
	var hit_l: bool = not space_state.intersect_ray(ql).is_empty()  # Есть ли препятствие слева
	var hit_r: bool = not space_state.intersect_ray(qr).is_empty()  # Есть ли препятствие справа
	if not hit_l and hit_r: return left_dir  # Свободно только слева — огибаем слева
	if hit_l and not hit_r: return right_dir  # Свободно только справа — огибаем справа
	return left_dir if strafe_sign > 0.0 else right_dir  # Если оба пути равны, выбираем сторону стрейфа


func _has_los() -> bool:  # Проверяет прямую видимость до игрока
	if not target or not is_instance_valid(target):  # Если цели нет
		return false  # Прямая видимость отсутствует
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state  # Состояние физического мира
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.35, 0), target.global_position + Vector3(0, 1.15, 0))  # Луч от глаз бота к торсу игрока
	q.collision_mask = 1  # Проверяем пересечения только с окружением
	q.exclude = [get_rid()]  # Исключаем самого врага
	return space_state.intersect_ray(q).is_empty()  # Видимость есть, если луч ни во что не уперся


func _fire_robot_weapon() -> void:  # Производит выстрел с легким разбросом и проверкой попадания
	if not target or not is_instance_valid(target):  # Если цели нет
		return  # Отменяем выстрел
	var origin: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)  # Точка вылета снаряда на уровне оружия
	var tgt_pos: Vector3 = target.global_position + Vector3(0.0, 1.15, 0.0)  # Базовая точка прицеливания по торсу
	var col: Color = Color(0.22, 0.85, 1.0) if bot_class == BotClass.ELITE else Color(1.0, 0.62, 0.18)  # Голубая плазма у элиты или оранжевая трасса у стрелка
	# Легкий разброс, чтобы игрок мог увернуться или уйти стрейфом!
	var end_pos: Vector3 = tgt_pos + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))  # Конечная точка выстрела со случайным отклонением
	robot_shot.emit(origin, end_pos, col)  # Сообщаем сцене о необходимости нарисовать выстрел
	if target.global_position.distance_to(end_pos) < 1.35 and target.has_method("take_damage"):  # Проверяем попадание по радиусу вокруг точки выстрела
		target.take_damage(attack_damage)  # Наносим урон игроку


func _update_uncanny_animation(delta: float) -> void:  # Процедурная «жутковатая» анимация суставов робота
	var speed: float = Vector2(velocity.x, velocity.z).length()  # Текущая горизонтальная скорость
	var move_w: float = clampf(speed / maxf(stalk_speed, 0.5), 0.0, 1.3)  # Нормализованный вес анимации ходьбы

	var spine_rot := Vector3(0.16, 0.0, 0.0)  # Базовый наклон позвоночника вперед
	var head_rot := Vector3(-0.08, 0.0, 0.0) + twitch_head  # Базовый угол головы с учетом тика
	var leg_l := Vector3.ZERO; var knee_l := Vector3.ZERO  # Целевые углы левого бедра и колена
	var leg_r := Vector3.ZERO; var knee_r := Vector3.ZERO  # Целевые углы правого бедра и колена
	var arm_l := Vector3.ZERO; var elbow_l := Vector3.ZERO  # Целевые углы левого плеча и локтя
	var arm_r := Vector3.ZERO; var elbow_r := Vector3.ZERO  # Целевые углы правого плеча и локтя

	var breath: float = sin(alive_time * 2.6 + anim_seed)  # Синусоида дыхания/холостой вибрации
	spine_rot.x += breath * 0.04  # Легкое покачивание торса от дыхания

	match bot_state:  # Выбор позы и движений по текущему состоянию
		BotState.STALK:  # Цикл ходьбы и преследования
			var freq: float = lerpf(4.0, 7.4, clampf(move_w, 0.0, 1.0))  # Частота шагов растет со скоростью
			gait_phase += delta * freq * maxf(move_w, 0.08)  # Продвигаем фазу походки
			var s: float = sin(gait_phase); var c: float = cos(gait_phase)  # Синус и косинус текущей фазы шага
			leg_l.x = -s * 0.38 * move_w  # Мах левой ноги
			leg_r.x = s * 0.34 * move_w  # Мах правой ноги (чуть асимметричный)
			knee_l.x = maxf(0.0, c) * 0.58 * move_w + 0.14  # Сгибание левого колена при подъеме ноги
			knee_r.x = maxf(0.0, -c) * 0.52 * move_w + 0.14  # Сгибание правого колена в противофазе
			arm_l.x = s * 0.24 * move_w - 0.28  # Мах левой руки при ходьбе
			arm_r.x = -s * 0.24 * move_w - (0.95 if bot_class in [BotClass.GUNNER, BotClass.ELITE] else 0.24)  # Правая рука приподнята у стрелков и элиты
			arm_l.z = 0.12; arm_r.z = -0.14  # Небольшое разведение рук в стороны
			elbow_l.x = -0.45  # Полусогнутый левый локоть
			elbow_r.x = -0.22 if bot_class in [BotClass.GUNNER, BotClass.ELITE] else -0.52  # Сгиб правого локтя под оружие или ближний бой
			spine_rot.y = s * 0.08 * move_w  # Легкое скручивание торса при шаге
			head_rot.z += -0.10 + s * 0.05  # Жутковатый наклон головы набок с покачиванием
			if model_root:  # Если корень модели существует
				model_root.position.y = absf(s) * 0.038 * move_w  # Легкое вертикальное подпрыгивание корпуса

		BotState.LEAP_WINDUP:  # Поза приседания перед прыжком
			spine_rot.x = 0.45; knee_l.x = 0.85; knee_r.x = 0.85  # Сильный наклон корпуса и сгиб коленей
			arm_r = Vector3(-0.4, 0.0, -0.5); arm_l = Vector3(-0.4, 0.0, 0.5)  # Разведенные в стороны руки для баланса
		BotState.LEAP_AIR:  # Поза полета с занесенным оружием
			spine_rot.x = 0.52; leg_l.x = -0.55; leg_r.x = 0.45  # Корпус вперед, ноги в разножке
			arm_r = Vector3(-2.35, 0.0, -0.2); elbow_r.x = -0.35  # Правая рука высоко занесена для удара сверху
		BotState.SHOOT_AIM:  # Стойка прицеливания
			arm_r = Vector3(-1.42, 0.0, -0.08); elbow_r.x = -0.10  # Правая рука вытянута с оружием вперед
			arm_l = Vector3(-0.75, 0.35, 0.25); elbow_l.x = -0.45  # Левая рука поддерживает оружие
		BotState.WINDUP:  # Поза замаха ближней атаки
			spine_rot = Vector3(-0.18, -0.45, 0.08)  # Торс отклонен назад и скручен
			arm_r = Vector3(-1.95, 0.0, -0.42); elbow_r.x = -0.65  # Правая рука отведена назад для замаха
			knee_l.x = 0.28; knee_r.x = 0.28  # Колени слегка присогнуты
		BotState.SWIPE:  # Поза проноса удара вперед
			spine_rot = Vector3(0.38, 0.65, -0.10)  # Торс резко закручен вперед
			arm_r = Vector3(-0.28, 0.95, 0.52); elbow_r.x = -0.20  # Правая рука проводит рубящий взмах
			leg_l.x = -0.35; leg_r.x = 0.35  # Широкая опора ногами при выпаде
		BotState.STAGGER:  # Поза отшатывания от удара
			spine_rot = Vector3(-0.34, 0.22, 0.16)  # Корпус откинут назад и вбок
			head_rot = Vector3(-0.42, -0.25, 0.28)  # Голова запрокинута от удара
			arm_l = Vector3(-0.65, 0.0, 0.45); arm_r = Vector3(-0.55, 0.0, -0.48)  # Руки беспорядочно разлетаются
		BotState.LAUNCHED:  # Поза беспомощного барахтанья в воздухе
			# Барахтающаяся реакция на воздушное жонглирование в стиле DMC5!
			var spin_w: float = sin(alive_time * 16.0 + anim_seed)  # Быстрое колебание конечностей в воздухе
			spine_rot = Vector3(-0.55 + spin_w * 0.14, 0.35 * spin_w, 0.24)  # Выгнутый назад и качающийся торс
			head_rot = Vector3(-0.65, -0.35 * spin_w, 0.30)  # Запрокинутая и мотающаяся голова
			arm_l = Vector3(-2.15 + spin_w * 0.35, 0.0, 0.68)  # Левая рука взметается вверх и машет
			arm_r = Vector3(-1.95 - spin_w * 0.35, 0.0, -0.72)  # Правая рука машет в противофазе
			leg_l = Vector3(-0.35, 0.0, 0.18); knee_l = Vector3(0.65, 0.0, 0.0)  # Левая нога поджата в воздухе
			leg_r = Vector3(0.28, 0.0, -0.18); knee_r = Vector3(0.85, 0.0, 0.0)  # Правая нога болтается в воздухе
		BotState.KNOCKDOWN:  # Поза лежащего на спине врага
			spine_rot = Vector3(-0.78, 0.0, 0.15)  # Торс сильно отклонен назад
			head_rot = Vector3(-0.35, 0.25, 0.0)  # Голова слегка повернута вбок
			arm_l = Vector3(-1.2, 0.0, 0.5); arm_r = Vector3(-1.0, 0.0, -0.5)  # Руки раскинуты на полу
			leg_l = Vector3(-0.2, 0.0, 0.0); knee_l = Vector3(0.95, 0.0, 0.0)  # Левая нога согнута в колене
			leg_r = Vector3(-0.2, 0.0, 0.0); knee_r = Vector3(0.95, 0.0, 0.0)  # Правая нога согнута в колене

	var sp: float = 14.0 * delta  # Коэффициент скорости сглаживания суставов
	if model_root and bot_state != BotState.DEAD:  # Поворот и высота всей модели для живых состояний
		var target_rx: float = -PI * 0.44 if bot_state == BotState.KNOCKDOWN else (-0.28 if bot_state == BotState.LAUNCHED else 0.0)  # Наклон всего тела в нокдауне или полете
		model_root.rotation.x = lerp_angle(model_root.rotation.x, target_rx, 10.0 * delta)  # Плавно поворачиваем модель по оси X
		if bot_state == BotState.KNOCKDOWN:  # В нокдауне слегка приподнимаем лежащее тело над полом
			model_root.position.y = move_toward(model_root.position.y, 0.26, 4.5 * delta)  # Плавный переход высоты для лежачей позы
		elif bot_state != BotState.STALK:  # В прочих состояниях кроме ходьбы
			model_root.position.y = move_toward(model_root.position.y, 0.0, 4.0 * delta)  # Возвращаем модель на базовую высоту пола
	if p_spine: p_spine.rotation = _lerp_v(p_spine.rotation, spine_rot, sp)  # Плавно применяем поворот торса
	if p_head: p_head.rotation = _lerp_v(p_head.rotation, head_rot, 16.0 * delta)  # Плавно применяем поворот головы (быстрее)
	if p_leg_l: p_leg_l.rotation = _lerp_v(p_leg_l.rotation, leg_l, sp)  # Плавно применяем поворот левого бедра
	if p_knee_l: p_knee_l.rotation = _lerp_v(p_knee_l.rotation, knee_l, sp)  # Плавно применяем поворот левого колена
	if p_leg_r: p_leg_r.rotation = _lerp_v(p_leg_r.rotation, leg_r, sp)  # Плавно применяем поворот правого бедра
	if p_knee_r: p_knee_r.rotation = _lerp_v(p_knee_r.rotation, knee_r, sp)  # Плавно применяем поворот правого колена
	if p_arm_l: p_arm_l.rotation = _lerp_v(p_arm_l.rotation, arm_l, sp)  # Плавно применяем поворот левого плеча
	if p_elbow_l: p_elbow_l.rotation = _lerp_v(p_elbow_l.rotation, elbow_l, sp)  # Плавно применяем поворот левого локтя
	if p_arm_r: p_arm_r.rotation = _lerp_v(p_arm_r.rotation, arm_r, 18.0 * delta)  # Плавно применяем поворот правого плеча (резче)
	if p_elbow_r: p_elbow_r.rotation = _lerp_v(p_elbow_r.rotation, elbow_r, 18.0 * delta)  # Плавно применяем поворот правого локтя (резче)


func _lerp_v(a: Vector3, b: Vector3, w: float) -> Vector3:  # Угловая интерполяция каждого компонента Vector3
	return Vector3(lerp_angle(a.x, b.x, w), lerp_angle(a.y, b.y, w), lerp_angle(a.z, b.z, w))  # Интерполируем углы X, Y, Z по кратчайшей дуге


func launch(up_velocity: float, push_velocity: float, attacker: Node) -> void:  # Подбрасывает врага в воздух для комбо-жонглирования
	if is_dead:  # Мертвых врагов не подбрасываем
		return  # Выходим из функции
	var k: float = 0.0 if is_boss else (0.78 if bot_class == BotClass.ELITE else 1.0)  # Коэффициент восприимчивости к подбросу
	if k <= 0.0:  # Если подброс запрещен (босс)
		# Босса нельзя свободно жонглировать в воздухе, только слегка отталкивать!
		if attacker is Node3D:  # Если атакующий имеет позицию в 3D
			var bp: Vector3 = global_position - attacker.global_position  # Вектор от атакующего к боссу
			bp.y = 0.0  # Оставляем только горизонтальную составляющую
			if bp.length_squared() > 0.001:  # Защита от нулевого вектора
				velocity += bp.normalized() * 3.8  # Небольшое отталкивание босса назад
		return  # Завершаем обработку для босса
	bot_state = BotState.LAUNCHED  # Переводим врага в состояние полета
	knock_bounced = false  # Разрешаем будущий отскок от пола
	airborne_time = 0.05  # Начальный отсчет времени в воздухе
	juggle_gravity_scale = 0.72  # Слегка снижаем гравитацию после подброса
	velocity.y = up_velocity * k  # Задаем вертикальную скорость подброса
	if attacker is Node3D:  # Если есть атакующий в пространстве
		var push: Vector3 = global_position - attacker.global_position  # Направление от атакующего к врагу
		push.y = 0.0  # Игнорируем вертикальную разницу
		if push.length_squared() > 0.001:  # Если вектор ненулевой
			velocity.x = push.normalized().x * push_velocity * k  # Горизонтальный импульс по X
			velocity.z = push.normalized().z * push_velocity * k  # Горизонтальный импульс по Z
	attack_timer = maxf(attack_timer, 1.8)  # Откладываем следующую атаку врага


func juggle_bump(up_velocity: float = 5.4) -> void:  # Поддерживает врага в воздухе при повторных попаданиях
	if is_dead or is_boss:  # Не действует на трупы и босса
		return  # Выходим из функции
	if bot_state == BotState.LAUNCHED or not is_on_floor():  # Работает только если враг уже в воздухе
		bot_state = BotState.LAUNCHED  # Удерживаем состояние воздушного жонглирования
		juggle_gravity_scale = 0.42  # Сильно ослабляем гравитацию для зависания
		velocity.y = maxf(velocity.y, up_velocity)  # Поддерживаем скорость вверх не ниже заданной
		attack_timer = maxf(attack_timer, 1.2)  # Сбрасываем таймер атаки врага


func slam_down(down_velocity: float = -22.0) -> void:  # Резко швыряет врага вниз (например, Helm Breaker)
	if is_dead or is_boss:  # Не действует на трупы и босса
		return  # Выходим из функции
	bot_state = BotState.LAUNCHED  # Переводим в состояние полета для обработки отскока
	knock_bounced = false  # Включаем возможность отскока от пола
	airborne_time = 0.08  # Небольшое начальное время полета
	juggle_gravity_scale = 1.25  # Усиливаем гравитацию для тяжелого падения
	velocity.y = down_velocity  # Задаем сильный импульс вниз


func take_damage(amount: float, _source: String, attacker: Node) -> void:  # Обрабатывает получение урона, реакции на удары и смерть
	if is_dead:  # Мертвый враг урон больше не получает
		return  # Выходим из функции
	hp -= amount  # Вычитаем урон из текущего здоровья
	flash_timer = 0.09  # Запускаем короткую вспышку попадания
	for m in mesh_nodes:  # Перебираем все меши модели
		if is_instance_valid(m):  # Проверяем валидность меша
			m.material_override = hit_mat  # Подменяем материал на светящуюся вспышку

	var was_airborne: bool = (bot_state == BotState.LAUNCHED or not is_on_floor())  # Был ли враг в воздухе до удара
	if _source == "sabre_high_time":  # Апперкот саблей (подброс)
		launch(11.6, 2.4, attacker)  # Высоко подбрасываем врага вверх
	elif _source == "sabre_helm_breaker":  # Вертикальный удар сверху саблей
		if was_airborne:  # Если враг был в воздухе
			slam_down(-24.0)  # Швыряем врага на пол с отскоком
		elif not is_boss:  # Если враг на земле и это не босс
			bot_state = BotState.KNOCKDOWN  # Сбиваем врага с ног в нокдаун
			state_timer = 0.95  # Длительность нокдауна
			velocity.y = 3.2  # Легкий подброс при падении
	elif _source == "sabre_air_rave":  # Воздушное комбо саблей
		juggle_bump(5.6)  # Поддерживаем врага в воздухе
	elif _source == "sabre_stinger":  # Выпад саблей (Стингер)
		if is_boss:  # Реакция босса
			attack_timer = maxf(attack_timer, 0.55)  # Немного сбиваем темп атаки босса
		else:  # Реакция обычного врага
			bot_state = BotState.LAUNCHED if was_airborne else BotState.STAGGER  # В воздухе остается в полете, на земле оглушается
			stagger_timer = 0.85  # Длительность оглушения
			velocity.y = maxf(velocity.y, 4.2) if was_airborne else 2.2  # Подброс или легкий отрыв от пола
			attack_timer = maxf(attack_timer, 1.65)  # Откладываем атаку врага
	elif _source == "sabre_million_stab":  # Серия быстрых колющих ударов саблей
		if was_airborne:  # Если цель в воздухе
			juggle_bump(3.6)  # Легкое поддержание в воздухе
		elif not is_boss:  # Если цель на земле и не босс
			bot_state = BotState.STAGGER  # Короткое оглушение
			stagger_timer = 0.42  # Время оглушения
			attack_timer = maxf(attack_timer, 0.95)  # Небольшая задержка атаки
	elif _source.begins_with("sabre"):  # Прочие удары саблей
		if is_boss:  # Особая устойчивость босса к стану
			# Босс сопротивляется полному стан-локу, чтобы оставаться опасным противником!
			if randf() < 0.45:  # Лишь с шансом 45% босс кратковременно пошатнется
				bot_state = BotState.STAGGER  # Кратковременное оглушение
				stagger_timer = 0.22  # Короткая длительность шатания
			attack_timer = maxf(attack_timer, 0.35)  # Минимальная задержка следующей атаки
		elif was_airborne:  # Если обычный враг в воздухе
			juggle_bump(5.2)  # Поддерживаем воздушное жонглирование
		else:  # Если обычный враг на земле
			bot_state = BotState.STAGGER  # Оглушаем врага
			stagger_timer = 0.72  # Длительность оглушения
			attack_timer = maxf(attack_timer, 1.55)  # Сдвигаем таймер атаки
	elif _source == "ak":  # Попадание из автомата АК
		if was_airborne and not is_boss:  # Если обычный враг уже в воздухе
			# Настоящий ган-джаггл как в DMC5! Пули АК удерживают подброшенных роботов в воздухе!
			juggle_bump(3.8)  # Поддерживаем врага в воздухе очередями
		elif not is_boss:  # Наземное попадание по обычному врагу
			bot_state = BotState.STAGGER  # Легкое оглушение от пули
			stagger_timer = 0.24  # Короткое время оглушения
			attack_timer = maxf(attack_timer, 0.70)  # Небольшая пауза до атаки

	if is_boss:  # Если урон получил босс
		boss_hp_changed.emit(maxf(hp, 0.0), max_hp, boss_name)  # Обновляем полоску здоровья босса в HUD

	if attacker is Node3D and _source != "sabre_high_time":  # Горизонтальная отдача от ударов (кроме апперкота)
		var push: Vector3 = global_position - attacker.global_position  # Вектор от атакующего к врагу
		push.y = 0.0  # Только горизонтальная плоскость
		if push.length_squared() > 0.001:  # Защита от нулевого вектора
			var k: float = 0.45 if is_boss else 1.0  # Босс отталкивается слабее обычных врагов
			var force: float = 14.5 if _source == "sabre_stinger" else (8.8 if _source == "sabre_heavy" else (1.8 if _source == "sabre_million_stab" else 4.8))  # Сила отдачи в зависимости от приема
			velocity += push.normalized() * (force * k)  # Применяем импульс отталкивания

	if hp <= 0.0:  # Если здоровье врага опустилось до нуля
		is_dead = true  # Помечаем врага мертвым
		bot_state = BotState.DEAD  # Переводим в состояние смерти
		remove_from_group("enemies")  # Убираем из группы активных врагов
		dead_time = 0.0  # Обнуляем счетчик времени после смерти
		spark_timer = 0.0  # Первая искра сработает почти сразу
		fall_side = 1.0 if randf() > 0.5 else -1.0  # Случайный наклон трупа при падении
		# Отключаем коллизию, чтобы Азраил спокойно проходил по упавшим телам роботов!
		collision_layer = 0  # Убираем физический слой
		collision_mask = 0  # Убираем маску столкновений
		if col_shape_node:  # Если узел коллизии существует
			col_shape_node.set_deferred("disabled", true)  # Отложенно отключаем форму коллизии
		if attacker and attacker.has_method("absorb_bio_energy"):  # Если атакующий умеет поглощать биоэнергию
			var e_gain: float = 40.0 if bot_class == BotClass.ELITE else (35.0 if _source == "sabre_finisher" else 25.0)  # Количество получаемой биоэнергии
			var a_gain: int = 10 if bot_class == BotClass.ELITE else (8 if _source == "sabre_finisher" else 5)  # Количество получаемых патронов
			attacker.absorb_bio_energy(e_gain, a_gain)  # Передаем награду игроку
		died.emit(self)  # Сообщаем сцене о гибели врага


func _process_dead_corpse(delta: float) -> void:  # Анимация падения, судорог и искрения трупа
	dead_time += delta  # Накапливаем время с момента смерти
	# Плавно роняем тело на пол лаборатории (остается навсегда как обломки!)
	if model_root:  # Если корень модели существует
		model_root.rotation.x = lerp_angle(model_root.rotation.x, -PI * 0.48, 5.2 * delta)  # Заваливаем модель назад на пол
		model_root.rotation.z = lerp_angle(model_root.rotation.z, fall_side * 0.16, 4.0 * delta)  # Слегка креним тело в выбранную сторону
		model_root.position.y = move_toward(model_root.position.y, 0.22, 2.2 * delta)  # Опускаем центр лежачего тела к полу

	# Хаотичные сбои/подергивания при коротком замыкании био-реактора
	if dead_time < 4.5:  # Первые 4.5 секунды труп дергается и искрит
		if randf() < 0.22:  # Случайные судороги конечностей с вероятностью 22% за кадр
			if p_head: p_head.rotation = Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), randf_range(-0.5, 0.5))  # Рывок головы в случайный угол
			if p_arm_r: p_arm_r.rotation = Vector3(randf_range(-1.2, 0.3), 0.0, randf_range(-0.6, 0.4))  # Судорога правой руки
			if p_knee_l: p_knee_l.rotation.x = randf_range(0.0, 0.7)  # Подергивание левого колена
		# Вспышка оранжевых/голубых электрических искр короткого замыкания!
		spark_timer -= delta  # Уменьшаем таймер до следующей искры
		if spark_timer <= 0.0:  # Пора выпустить сноп искр
			spark_timer = randf_range(0.14, 0.38)  # Случайный интервал между разрядами
			_spawn_death_spark()  # Создаем искры короткого замыкания
		if flash_timer > 0.0:  # Если еще активна последняя вспышка урона
			flash_timer -= delta  # Уменьшаем ее таймер
			if flash_timer <= 0.0:  # После окончания вспышки
				for m in mesh_nodes:  # Перебираем все меши трупа
					if is_instance_valid(m):  # Проверяем валидность меша
						m.material_override = original_mats.get(m, null)  # Восстанавливаем исходный материал
	elif flash_timer > -1.0:  # Одноразовая финальная очистка материала после 4.5 секунд
		flash_timer = -2.0  # Ставим метку, чтобы больше не повторять цикл
		for m in mesh_nodes:  # Перебираем все меши трупа
			if is_instance_valid(m):  # Проверяем валидность меша
				m.material_override = original_mats.get(m, null)  # Гарантированно возвращаем исходные материалы


func _spawn_death_spark() -> void:  # Создает короткую вспышку из 3 светящихся искр
	for i in 3:  # Генерируем три искры за один разряд
		var sp := MeshInstance3D.new()  # Создаем узел меша для искры
		var bm := BoxMesh.new()  # Используем вытянутый параллелепипед
		bm.size = Vector3(0.045, 0.045, 0.18)  # Размеры частицы искры
		sp.mesh = bm  # Назначаем геометрию узлу искры
		var mat := StandardMaterial3D.new()  # Создаем светящийся материал искры
		var is_cyan: bool = (randf() > 0.5)  # Случайный выбор цвета: голубой или оранжевый
		mat.albedo_color = Color(0.32, 0.85, 1.0) if is_cyan else Color(1.0, 0.55, 0.15)  # Базовый цвет искры
		mat.emission_enabled = true  # Включаем самосвечение искры
		mat.emission = mat.albedo_color  # Цвет свечения совпадает с базовым
		mat.emission_energy_multiplier = 7.0  # Высокая яркость свечения
		sp.material_override = mat  # Применяем материал к искре
		get_parent().add_child(sp)  # Добавляем искру в родительскую сцену
		sp.global_position = global_position + Vector3(randf_range(-0.25, 0.25), randf_range(0.20, 0.52), randf_range(-0.35, 0.35))  # Начальная позиция рядом с лежащим телом
		sp.rotation = Vector3(randf_range(-1.4, 1.4), randf_range(-3.1, 3.1), 0.0)  # Случайная ориентация искры
		var tw := create_tween()  # Создаем твин для анимации разлета
		tw.tween_property(sp, "global_position", sp.global_position + Vector3(randf_range(-0.7, 0.7), randf_range(0.3, 0.9), randf_range(-0.7, 0.7)), 0.22)  # Быстро уводим искру вверх и в сторону за 0.22 с
		tw.tween_callback(sp.queue_free)  # Удаляем искру после окончания анимации

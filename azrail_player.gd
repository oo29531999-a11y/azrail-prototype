extends CharacterBody3D  # базовый класс для 3D-персонажа с физикой скольжения
class_name AzrailPlayer  # глобальное имя класса игрока для редактора и ссылок

## Контроллер боя и анимаций в стиле DMC5 для Azrail (Godot 4.8, слэшер от 3-го лица)
## - 3-фазные кривые анимации: Замах -> Взрывной хлёсткий удар -> Весомое доведение
## - Наземное Комбо A (ЛКМ x4 -> автоматическое добивание с пробитием головы на 5-м ударе)
## - Комбо с паузой B -> серия уколов Million Stab (ЛКМ, ЛКМ, пауза, быстрые нажатия ЛКМ)
## - Выпад Stinger (Захват цели / Вперёд + ПКМ)
## - Подбрасывающий удар High Time (Назад/Нейтраль + ПКМ, удерживать ПКМ для погони в воздухе)
## - Воздушное комбо Aerial Rave (ЛКМ x3 с антигравитационным зависанием) + Helm Breaker (ПКМ/S+ЛКМ в воздухе)
## - Отпрыжка от врага Enemy Step / Jump Cancel (Пробел рядом с врагом в воздухе сбрасывает комбо)
## - Мгновенная отмена анимации сменой оружия на АК (клавиша 2 посреди комбо, пули жонглируют роботами)
## - 7-уровневый рейтинг стиля DMC5 (D/C/B/A/S/SS/SSS) с множителем разнообразия и затуханием свежести

@export_group("Movement")  # группа настроек передвижения в инспекторе
@export var walk_speed: float = 4.3  # скорость обычной ходьбы
@export var run_speed: float = 8.0  # скорость бега (спринта) с саблей
@export var ak_move_speed: float = 4.1  # скорость передвижения с автоматом АК
@export var rotation_speed: float = 16.0  # скорость поворота модели персонажа
@export var gravity: float = 25.0  # сила гравитации, действующая на игрока
@export var jump_velocity: float = 10.0  # начальная вертикальная скорость прыжка
@export var coyote_time: float = 0.14  # время койота (допуск прыжка после схода с края)
@export var dash_speed: float = 24.5  # скорость рывка (Trickster Dash)
@export var dash_duration: float = 0.17  # длительность рывка в секундах
@export var dash_cooldown: float = 0.36  # время перезарядки рывка

@export_group("Sabre Combos")  # группа параметров комбо сабли
@export var combo_window: float = 1.15  # окно сохранения шага комбо после удара
@export var pause_combo_min: float = 0.22  # минимальная пауза после 2-го удара для Million Stab
@export var pause_combo_max: float = 0.78  # максимальная пауза после 2-го удара для Million Stab
@export var attack_lunge_speed: float = 6.8  # базовая скорость шага-выпада при обычном ударе
@export var light_damages: Array[float] = [18.0, 22.0, 28.0, 38.0]  # урон по 4 ударам наземного комбо A
@export var air_rave_damages: Array[float] = [16.0, 20.0, 30.0]  # урон по 3 ударам воздушного комбо Air Rave
@export var stinger_damage: float = 46.0  # урон колющего выпада Stinger
@export var high_time_damage: float = 28.0  # урон подбрасывающего удара High Time
@export var million_stab_damage: float = 10.0  # урон одного укола в серии Million Stab
@export var helm_breaker_damage: float = 56.0  # урон обрушивающего удара Helm Breaker

@export_group("AK")  # группа параметров автомата АК
@export var ak_damage: float = 16.0  # урон одного попадания из АК
@export var ak_fire_rate: float = 0.10  # интервал между выстрелами (скорострельность)
@export var ak_range: float = 48.0  # максимальная дальность стрельбы лучом
@export var ak_ammo_max: int = 30  # максимальная ёмкость магазина АК
@export var ak_ammo_current: int = 30  # текущее количество патронов в магазине

@export_group("Bio-Energy")  # группа параметров здоровья и биоэнергии
@export var max_hp: float = 100.0  # максимальный запас здоровья
@export var max_bio_energy: float = 100.0  # максимальный запас биоэнергии
@export var energy_per_kill: float = 25.0  # прирост биоэнергии за убийство врага
@export var heal_cost: float = 25.0  # стоимость одного лечения в биоэнергии
@export var heal_amount: float = 30.0  # количество восстанавливаемого здоровья за лечение

@export_group("References")  # группа ссылок на дочерние узлы сцены
@export var camera_pivot: Node3D  # опорный узел вращения камеры вокруг персонажа
@export var camera_3d: Camera3D  # ссылка на активную 3D-камеру
@export var mesh_root: Node3D  # корневой узел поворота всей геометрии персонажа
@export var visual_model: Node3D  # узел визуальной 3D-модели персонажа
@export var sabre_hitbox: Area3D  # зона попадания (хитбокс) сабли
@export var ak_muzzle: Marker3D  # точка дульного среза автомата АК

enum Weapon { SABRE = 1, AK = 2 }  # перечисление доступных типов оружия (сабля и АК)
enum State {  # перечисление состояний конечного автомата игрока
	LOCOMOTION,  # обычное передвижение, бег, прыжок и стрельба
	ATTACK_LIGHT,  # наземный лёгкий удар из комбо A
	STINGER,  # быстрый пронзающий выпад Stinger
	HIGH_TIME,  # подбрасывающий апперкот High Time
	MILLION_STAB,  # серия скоростных уколов Million Stab
	AIR_RAVE,  # трёхударное воздушное комбо Air Rave
	HELM_BREAKER,  # вертикальный удар в падении Helm Breaker
	SABRE_FINISHER,  # добивание с пробитием головы на 5-м ударе
	TAUNT,  # насмешка (провокация) с саблей
	DASH,  # уклоняющий рывок с неуязвимостью
	DEAD  # состояние смерти персонажа
}  # конец перечисления состояний

var current_weapon: Weapon = Weapon.SABRE  # текущее активное оружие (по умолчанию сабля)
var state: State = State.LOCOMOTION  # текущее состояние персонажа
var hp: float = 100.0  # текущее здоровье игрока
var bio_energy: float = 50.0  # текущий запас биоэнергии
var has_regen_core: bool = false  # флаг установленного ядра регенерации

# Комбо и буферизация ввода
var combo_step: int = 0  # текущий шаг наземного комбо (0..4)
var air_rave_step: int = 0  # текущий шаг воздушного комбо Air Rave (0..3)
var air_rave_used: bool = false  # флаг использования Air Rave в текущем прыжке
var combo_queued: bool = false  # флаг постановки следующего удара комбо в очередь
var combo_count: int = 0  # счётчик непрерывных попаданий в серии
var combo_reset_timer: float = 0.0  # таймер сброса шага комбо после паузы
var pause_elapsed: float = 0.0  # накопленное время паузы после 2-го удара
var can_branch_million_stab: bool = false  # разрешено ли ответвление в Million Stab
var buffer_action: String = ""  # название буферизованного действия атаки
var buffer_timer: float = 0.0  # оставшееся время жизни буфера ввода

var state_timer: float = 0.0  # оставшееся время текущего состояния
var state_duration: float = 0.28  # общая длительность текущего состояния
var dash_cd_timer: float = 0.0  # таймер перезарядки рывка
var dash_direction: Vector3 = Vector3.FORWARD  # вектор направления активного рывка
var fire_cd_timer: float = 0.0  # таймер задержки до следующего выстрела АК
var hit_targets: Array[Node] = []  # список целей, уже поражённых текущим ударом

# Состояние серии быстрых уколов Million Stab
var stab_ticks: int = 0  # число выполненных уколов в текущей серии
var stab_max_ticks: int = 6  # максимальное число уколов (растёт от нажатий ЛКМ)
var stab_tick_timer: float = 0.0  # таймер интервала до следующего укола серии
var stab_side: float = 1.0  # знак чередования стороны укола (+1 или -1)

# Флаги погони после High Time (удерживайте ПКМ, чтобы взлететь вслед за врагом)
var high_time_hit_done: bool = false  # выполнено ли попадание подбрасывания High Time
var high_time_chasing: bool = false  # летит ли игрок вверх вслед за целью (удержание ПКМ)
var helm_slam_landed: bool = false  # выполнено ли приземление удара Helm Breaker

# Захват цели (Lock-On)
var locked_target: Node3D = null  # текущая захваченная цель для Lock-On

# Ощущения прыжка и приземления
var coyote_timer: float = 0.0  # оставшееся время койота для прыжка с края
var was_on_floor: bool = true  # был ли персонаж на полу в прошлом кадре физики
var land_squash: float = 0.0  # интенсивность приседа-сжатия при приземлении
var has_air_stepped: bool = false  # выполнялся ли отпрыжок Enemy Step в воздухе

# 7-уровневая система рангов стиля DMC5 (D -> C -> B -> A -> S -> SS -> SSS)
const STYLE_RANKS: Array[String] = ["D", "C", "B", "A", "S", "SS", "SSS"]  # буквенные обозначения 7 рангов стиля
const STYLE_TITLES: Array[String] = [  # текстовые названия для каждого ранга стиля
	"DISMAL",  # название ранга D
	"CRAZY",  # название ранга C
	"BADASS",  # название ранга B
	"APOCALYPTIC",  # название ранга A
	"SAVAGE",  # название ранга S
	"SICK SKILLS",  # название ранга SS
	"SMOKIN' SEXY STYLE!"  # название высшего ранга SSS
]  # конец массива названий рангов
var style_score: float = 0.0  # числовые очки стиля (0..699)
var last_style_tier: int = -1  # индекс предыдущего ранга (-1 если стиль пуст)
var recent_moves: Array[String] = []  # кольцевая история последних приёмов для расчёта свежести
var last_move_label: String = ""  # текстовая метка последнего засчитанного приёма
var combo_decay_timer: float = 0.0  # таймер до обнуления счётчика ударов комбо
var taunt_reward_given: bool = false  # начислена ли уже награда за текущую насмешку

# Шарнирные опорные узлы (пивоты) из модели azrail_after.glb (бёдра, колени, плечи, локти)
var p_leg_l: Node3D  # пивот левого бедра
var p_knee_l: Node3D  # пивот левого колена
var p_leg_r: Node3D  # пивот правого бедра
var p_knee_r: Node3D  # пивот правого колена
var p_arm_l: Node3D  # пивот левого плеча
var p_elbow_l: Node3D  # пивот левого локтя
var p_arm_r: Node3D  # пивот правого плеча
var p_elbow_r: Node3D  # пивот правого локтя
var sabre_node: Node3D  # узел сабли в руке персонажа
var sabre_rest_pos: Vector3 = Vector3.ZERO  # базовая локальная позиция сабли в руке
var sabre_rest_rot: Vector3 = Vector3.ZERO  # базовый локальный поворот сабли в руке
var sabre_sheathed: bool = true  # находится ли сабля сейчас в ножнах
var combat_calm_timer: float = 10.0  # таймер спокойствия вне боя до авто-убирания сабли
var draw_anim_timer: float = 0.0  # таймер анимации выхватывания или вложения сабли
var draw_anim_duration: float = 0.56  # длительность анимации скольжения сабли в ножнах
var draw_mode: int = 0  # режим анимации ножен: 0=нет, 1=выхватывание, -1=вложение
var scabbard_node: Node3D  # узел ножен на поясе модели
var sabre_in_scabbard: MeshInstance3D  # меш рукояти сабли, торчащей из ножен
var draw_blade_mesh: Node3D  # вспомогательный меш клинка для анимаций скольжения и броска
var ak_node: Node3D  # узел автомата АК на модели

var rest_leg_l: Vector3 = Vector3.ZERO  # базовый поворот левого бедра в покое
var rest_knee_l: Vector3 = Vector3.ZERO  # базовый поворот левого колена в покое
var rest_leg_r: Vector3 = Vector3.ZERO  # базовый поворот правого бедра в покое
var rest_knee_r: Vector3 = Vector3.ZERO  # базовый поворот правого колена в покое
var rest_arm_l: Vector3 = Vector3.ZERO  # базовый поворот левого плеча в покое
var rest_elbow_l: Vector3 = Vector3.ZERO  # базовый поворот левого локтя в покое
var rest_arm_r: Vector3 = Vector3.ZERO  # базовый поворот правого плеча в покое
var rest_elbow_r: Vector3 = Vector3.ZERO  # базовый поворот правого локтя в покое
var base_model_pos: Vector3 = Vector3.ZERO  # базовая локальная позиция визуальной модели
var base_model_rot: Vector3 = Vector3.ZERO  # базовый локальный поворот визуальной модели

# Состояние плавных процедурных анимаций
var gait_phase: float = 0.0  # фаза цикла шага для синусоидальной походки
var move_blend: float = 0.0  # коэффициент смешивания походки (0=покой, 1=ходьба)
var sprint_blend: float = 0.0  # коэффициент смешивания бега (0=шаг, 1=спринт)
var idle_time: float = 0.0  # накопленное время для дыхания и высокочастотных эффектов
var recoil_amount: float = 0.0  # текущая величина отдачи автомата АК
var hitstop_timer: float = 0.0  # таймер заморозки кадра (hitstop) при сильном ударе
var is_sprinting: bool = false  # флаг активного спринта
var is_crouching: bool = false  # флаг активного приседа
var crouch_blend: float = 0.0  # плавный коэффициент высоты приседа (0..1)
var body_col_node: CollisionShape3D  # ссылка на узел коллайдера тела
var body_cap: CapsuleShape3D  # ссылка на ресурс капсулы коллайдера
var stinger_dir: Vector3 = Vector3.FORWARD  # зафиксированное направление выпада Stinger

var finisher_target: Node3D = null  # цель для анимации добивания с пробитием головы
var finisher_impale_done: bool = false  # выполнен ли уже момент пробития головы в добивании

signal stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, ammo: int, weapon_id: int)  # сигнал обновления HUD (здоровье, энергия, патроны, оружие)
signal combo_changed(count: int, rank: String)  # сигнал изменения счётчика комбо и буквы ранга
signal style_changed(rank: String, title: String, tier_progress: float, move_name: String, combo_count: int, is_rank_up: bool)  # сигнал обновления панели стиля (ранг, титул, прогресс, приём)
signal lock_on_changed(target: Node3D)  # сигнал смены или сброса захваченной цели Lock-On
signal enemy_hit(target: Node, damage: float, source: String)  # сигнал попадания по врагу с уроном и источником
signal slash_started(combo_step: int, is_heavy: bool)  # сигнал начала взмаха саблей для визуальных эффектов
signal slash_styled(move_id: String)  # сигнал запуска стилизованного шлейфа или звука приёма
signal head_impaled(world_pos: Vector3)  # сигнал точки пробития головы при добивании
signal impact_burst(world_pos: Vector3, color: Color, count: int)  # сигнал создания вспышки искр или частиц в мире
signal ak_fired(origin: Vector3, end_pos: Vector3, hit_something: bool)  # сигнал выстрела АК (старт трассера, конец, попадание)
signal camera_shake(intensity: float)  # сигнал тряски камеры с заданной силой
signal fov_kick(amount: float)  # сигнал кратковременного импульса угла обзора (FOV)


func _ready() -> void:  # инициализация узлов, коллизий и сигналов при появлении
	collision_layer = 2  # назначаем слой коллизии игрока (слой 2)
	collision_mask = 1 | 4  # столкновения с окружением (1) и врагами (4)
	floor_max_angle = deg_to_rad(52.0)  # максимальный угол проходимого склона 52 градуса
	floor_snap_length = 0.35  # длина прилипания к полу на спусках и ступеньках
	hp = max_hp  # выставляем стартовое здоровье равным максимуму
	if visual_model:  # если визуальная модель назначена — кэшируем пивоты
		base_model_pos = visual_model.position  # сохраняем исходную позицию модели
		base_model_rot = visual_model.rotation  # сохраняем исходный поворот модели
		p_leg_l = _find_node(visual_model, "Pivot_Leg_L")  # находим пивот левого бедра
		p_knee_l = _find_node(visual_model, "Pivot_Knee_L")  # находим пивот левого колена
		p_leg_r = _find_node(visual_model, "Pivot_Leg_R")  # находим пивот правого бедра
		p_knee_r = _find_node(visual_model, "Pivot_Knee_R")  # находим пивот правого колена
		p_arm_l = _find_node(visual_model, "Pivot_Arm_L")  # находим пивот левого плеча
		p_elbow_l = _find_node(visual_model, "Pivot_Elbow_L")  # находим пивот левого локтя
		p_arm_r = _find_node(visual_model, "Pivot_Arm_R")  # находим пивот правого плеча
		p_elbow_r = _find_node(visual_model, "Pivot_Elbow_R")  # находим пивот правого локтя
		sabre_node = _find_node(visual_model, "After_Sabre_Root")  # находим корневой узел сабли в руке
		ak_node = _find_node(visual_model, "After_AK_Root")  # находим корневой узел автомата АК
		if sabre_node:  # если сабля найдена — запоминаем её позу в руке
			sabre_rest_pos = sabre_node.position  # сохраняем локальную позицию покоя сабли
			sabre_rest_rot = sabre_node.rotation  # сохраняем локальный поворот покоя сабли
		if p_leg_l: rest_leg_l = p_leg_l.rotation  # запоминаем базовый поворот левого бедра
		if p_knee_l: rest_knee_l = p_knee_l.rotation  # запоминаем базовый поворот левого колена
		if p_leg_r: rest_leg_r = p_leg_r.rotation  # запоминаем базовый поворот правого бедра
		if p_knee_r: rest_knee_r = p_knee_r.rotation  # запоминаем базовый поворот правого колена
		if p_arm_l: rest_arm_l = p_arm_l.rotation  # запоминаем базовый поворот левого плеча
		if p_elbow_l: rest_elbow_l = p_elbow_l.rotation  # запоминаем базовый поворот левого локтя
		if p_arm_r: rest_arm_r = p_arm_r.rotation  # запоминаем базовый поворот правого плеча
		if p_elbow_r: rest_elbow_r = p_elbow_r.rotation  # запоминаем базовый поворот правого локтя
	_build_scabbard()  # процедурно создаём ножны и клинок для анимации скольжения
	for ch in get_children():  # ищем капсульный коллайдер среди дочерних узлов
		if ch is CollisionShape3D and ch.shape is CapsuleShape3D:  # проверяем, что это CollisionShape3D с формой капсулы
			body_col_node = ch  # сохраняем ссылку на узел коллайдера
			body_cap = ch.shape  # сохраняем ссылку на ресурс формы капсулы
			break  # прерываем цикл после первого найденного коллайдера
	_apply_weapon_visibility()  # синхронизируем видимость оружия с текущим состоянием
	if sabre_hitbox:  # настраиваем хитбокс сабли, если он назначен
		sabre_hitbox.monitoring = false  # выключаем мониторинг хитбокса до начала атаки
		sabre_hitbox.body_entered.connect(_on_sabre_body_entered)  # подключаем обработку входа физических тел в хитбокс
		sabre_hitbox.area_entered.connect(_on_sabre_area_entered)  # подключаем обработку входа зон (hurtbox) в хитбокс
	_emit_stats()  # отправляем начальные значения показателей в HUD
	combo_changed.emit(0, "")  # сбрасываем отображение комбо в интерфейсе
	style_changed.emit("", "", 0.0, "", 0, false)  # сбрасываем отображение ранга стиля в интерфейсе


func _find_node(root: Node, target_name: String) -> Node3D:  # рекурсивный поиск дочернего узла Node3D по имени
	if root.name == target_name and root is Node3D:  # возвращаем узел, если имя совпало и это Node3D
		return root  # возвращаем найденный узел
	for child in root.get_children():  # перебираем всех прямых потомков текущего узла
		var found: Node3D = _find_node(child, target_name)  # выполняем рекурсивный поиск в поддереве
		if found:  # если узел найден в поддереве — возвращаем его
			return found  # пробрасываем найденный узел вверх по стеку
	return null  # если узел не найден, возвращаем null


func _build_scabbard() -> void:  # процедурное построение ножен и прокси-клинка для выхватывания
	if not visual_model or scabbard_node:  # выходим, если нет модели или ножны уже созданы
		return  # завершаем построение раньше
	scabbard_node = Node3D.new()  # создаём корневой узел ножен
	scabbard_node.position = Vector3(-0.22, 0.90, -0.04)  # крепим ножны с левой стороны пояса
	scabbard_node.rotation_degrees = Vector3(48.0, 0.0, 12.0)  # наклоняем ножны под удобным углом для выхватывания
	visual_model.add_child(scabbard_node)  # добавляем ножны в иерархию визуальной модели

	var body := MeshInstance3D.new()  # создаём меш корпуса ножен
	var bx := BoxMesh.new()  # создаём прямоугольную форму для корпуса ножен
	bx.size = Vector3(0.032, 0.96, 0.056)  # задаём габариты длинного тонкого футляра ножен
	body.mesh = bx  # назначаем меш корпусу ножен
	body.position = Vector3(0.0, -0.34, 0.0)  # смещаем корпус вниз относительно точки крепления
	var smat := StandardMaterial3D.new()  # создаём тёмный металлический материал для ножен
	smat.albedo_color = Color(0.08, 0.09, 0.11)  # задаём тёмно-стальной цвет поверхности
	smat.metallic = 0.55  # устанавливаем умеренную металличность
	smat.roughness = 0.42  # задаём среднюю шероховатость материала
	body.material_override = smat  # применяем материал к корпусу ножен
	scabbard_node.add_child(body)  # прикрепляем корпус к узлу ножен

	sabre_in_scabbard = MeshInstance3D.new()  # создаём меш рукояти сабли внутри ножен
	var hbm := BoxMesh.new()  # создаём прямоугольный примитив для рукояти
	hbm.size = Vector3(0.040, 0.20, 0.048)  # задаём размеры видимой части рукояти
	sabre_in_scabbard.mesh = hbm  # назначаем геометрию рукояти
	sabre_in_scabbard.position = Vector3(0.0, 0.20, 0.0)  # размещаем рукоять у устья ножен
	var hmat := StandardMaterial3D.new()  # создаём золотистый материал для гарды и рукояти
	hmat.albedo_color = Color(0.76, 0.58, 0.26)  # задаём латунно-золотой оттенок
	hmat.metallic = 0.90  # задаём высокую металличность детали
	hmat.roughness = 0.28  # устанавливаем глянцевую шероховатость
	sabre_in_scabbard.material_override = hmat  # применяем материал к рукояти в ножнах
	scabbard_node.add_child(sabre_in_scabbard)  # прикрепляем рукоять к узлу ножен

	draw_blade_mesh = Node3D.new()  # создаём корневой узел временного клинка для анимаций
	draw_blade_mesh.visible = false  # скрываем временный клинок до начала выхватывания или броска
	var bm := StandardMaterial3D.new()  # создаём материал отполированной стали лезвия
	bm.albedo_color = Color(0.82, 0.87, 0.93); bm.metallic = 0.96; bm.roughness = 0.14  # настраиваем серебристый цвет, блеск и гладкость стали
	var em := StandardMaterial3D.new()  # создаём светящийся энергетический материал кромки
	em.albedo_color = Color(0.32, 1.0, 0.62)  # задаём ярко-изумрудный базовый цвет кромки
	em.emission_enabled = true; em.emission = Color(0.28, 1.0, 0.58); em.emission_energy_multiplier = 2.2  # включаем зелёное свечение (emission) с усилением 2.2
	var db_g := MeshInstance3D.new(); var dgm := BoxMesh.new(); dgm.size = Vector3(0.11, 0.018, 0.08)  # создаём гарду временного клинка и её геометрию
	db_g.mesh = dgm; db_g.position = Vector3(0, 0.06, 0); db_g.material_override = hmat  # назначаем меш, позицию и золотистый материал гарды
	draw_blade_mesh.add_child(db_g)  # добавляем гарду к временному клинку
	var db_h := MeshInstance3D.new(); var dhm := CylinderMesh.new()  # создаём рукоять временного клинка и цилиндр
	dhm.top_radius = 0.016; dhm.bottom_radius = 0.018; dhm.height = 0.19  # задаём радиусы и высоту цилиндрической рукояти
	db_h.mesh = dhm; db_h.position = Vector3(0, -0.04, 0); db_h.material_override = smat  # назначаем меш, смещение и тёмный материал рукояти
	draw_blade_mesh.add_child(db_h)  # добавляем рукоять к временному клинку
	for si in 3:  # собираем слегка изогнутое лезвие из 3 сегментов
		var seg := MeshInstance3D.new(); var sbm := BoxMesh.new()  # создаём меш очередного сегмента клинка и его куб
		sbm.size = Vector3(0.012, 0.28, 0.040 - float(si) * 0.005)  # сужаем ширину сегментов к острию сабли
		seg.mesh = sbm  # привязываем геометрию сегмента клинка
		seg.position = Vector3(0, 0.20 + float(si) * 0.26, float(si * si) * 0.018)  # располагаем сегмент с лёгким параболическим изгибом
		seg.rotation_degrees = Vector3(float(si) * 7.5, 0, 0)  # поворачиваем каждый сегмент по дуге сабли
		seg.material_override = bm  # назначаем стальной материал сегменту
		draw_blade_mesh.add_child(seg)  # добавляем сегмент к временному клинку
		var ed := MeshInstance3D.new(); var ebm := BoxMesh.new()  # создаём светящуюся режущую кромку для сегмента
		ebm.size = Vector3(0.005, 0.27, 0.008)  # задаём тонкие габариты энергетической кромки
		ed.mesh = ebm  # привязываем геометрию кромки
		ed.position = seg.position + Vector3(0, 0, -0.020)  # сдвигаем кромку на передний край сегмента
		ed.rotation_degrees = seg.rotation_degrees  # повторяем угол наклона соответствующего сегмента
		ed.material_override = em  # применяем светящийся изумрудный материал
		draw_blade_mesh.add_child(ed)  # добавляем кромку к временному клинку
	var stip := MeshInstance3D.new(); var stm := PrismMesh.new(); stm.size = Vector3(0.028, 0.18, 0.012)  # создаём остриё сабли в виде призмы
	stip.mesh = stm; stip.position = Vector3(0, 0.94, 0.11); stip.rotation_degrees = Vector3(18, 90, 0); stip.material_override = bm  # назначаем геометрию, позицию, поворот и стальной материал острия
	draw_blade_mesh.add_child(stip)  # добавляем остриё к временному клинку
	add_child(draw_blade_mesh)  # добавляем временный клинок в сцену игрока
	draw_blade_mesh.top_level = true  # отвязываем трансформацию клинка от локальной системы игрока


func _apply_weapon_visibility() -> void:  # синхронизация видимости сабли, рукояти в ножнах и АК
	var show_hand_sabre: bool = (current_weapon == Weapon.SABRE and not sabre_sheathed)  # сабля в руке видна только если выбрана и вынута из ножен
	if sabre_node: sabre_node.visible = show_hand_sabre  # обновляем видимость сабли в руке
	if sabre_in_scabbard: sabre_in_scabbard.visible = not show_hand_sabre  # показываем рукоять в ножнах, когда сабля убрана
	if ak_node: ak_node.visible = (current_weapon == Weapon.AK)  # показываем АК только когда он выбран как текущее оружие
	_emit_stats()  # оповещаем HUD об актуальном активном оружии


func _has_nearby_enemy(rng: float = 9.5) -> bool:  # проверяет наличие живых врагов в заданном радиусе
	for e in get_tree().get_nodes_in_group("enemies"):  # перебираем всех врагов из группы enemies
		if e is Node3D and is_instance_valid(e) and not ("is_dead" in e and e.is_dead):  # фильтруем валидные живые узлы Node3D
			if global_position.distance_to(e.global_position) < rng:  # проверяем дистанцию до врага меньше заданного порога
				return true  # возвращаем true при первом найденном враге рядом
	return false  # если живых врагов поблизости нет — возвращаем false


func _unsheathe_sabre() -> void:  # запуск плавного выхватывания сабли из ножен
	if not sabre_sheathed and draw_mode != -1:  # не перезапускаем, если сабля уже вынута и не убирается
		return  # прекращаем вызов без изменений
	sabre_sheathed = false  # помечаем саблю как вынутую из ножен
	draw_mode = 1  # устанавливаем режим анимации выхватывания (1)
	draw_anim_timer = draw_anim_duration  # запускаем таймер анимации скольжения
	if sabre_node: sabre_node.visible = false  # скрываем постоянную саблю в руке на время скольжения
	if sabre_in_scabbard: sabre_in_scabbard.visible = false  # скрываем рукоять внутри ножен на время скольжения
	if draw_blade_mesh: draw_blade_mesh.visible = true  # показываем прокси-клинок для плавного выдвижения
	camera_shake.emit(0.03)  # добавляем лёгкий толчок камеры при обнажении клинка


func _sheathe_sabre() -> void:  # запуск плавного вложения сабли обратно в ножны
	if sabre_sheathed and draw_mode != 1:  # не перезапускаем, если сабля уже в ножнах и не вынимается
		return  # выходим без действий
	draw_mode = -1  # устанавливаем режим анимации вложения (-1)
	draw_anim_timer = draw_anim_duration  # запускаем таймер анимации возврата клинка
	if sabre_node: sabre_node.visible = false  # скрываем постоянную саблю в руке на время анимации
	if sabre_in_scabbard: sabre_in_scabbard.visible = false  # скрываем рукоять в ножнах на время анимации
	if draw_blade_mesh: draw_blade_mesh.visible = true  # включаем прокси-клинок для скольжения в ножны


func _instant_unsheathe() -> void:  # мгновенное выхватывание сабли при входе в атаку
	# Мгновенное обнажение для резкой отмены анимации в стиле DMC5 (без ожидания таймера)
	if draw_mode != 0 or sabre_sheathed:  # срабатывает, если сабля ещё в ножнах или в процессе анимации
		draw_mode = 0  # сбрасываем режим анимации ножен
		draw_anim_timer = 0.0  # обнуляем таймер анимации ножен
		sabre_sheathed = false  # отмечаем саблю как обнажённую
		if draw_blade_mesh: draw_blade_mesh.visible = false  # скрываем временный прокси-клинок
		_apply_weapon_visibility()  # немедленно отображаем саблю в руке


func _switch_weapon(w: Weapon) -> void:  # переключение между саблей и АК с отменой анимации
	if current_weapon == w or state == State.DEAD:  # игнорируем, если оружие уже активно или игрок мёртв
		return  # выходим из переключения
	current_weapon = w  # записываем новое активное оружие
	_set_sabre_active(false)  # немедленно отключаем хитбокс сабли
	combo_queued = false  # сбрасываем очередь следующего удара комбо
	buffer_action = ""  # очищаем буфер нажатий атак
	if state in [State.ATTACK_LIGHT, State.STINGER, State.HIGH_TIME, State.MILLION_STAB, State.AIR_RAVE, State.HELM_BREAKER, State.TAUNT]:  # если оружие меняется посреди атаки или насмешки
		# Настоящая отмена сменой оружия в стиле DMC5
		state = State.LOCOMOTION  # мгновенно возвращаемся в состояние свободного движения
		_add_style_points(12.0, "switch_cancel", "SWITCH CANCEL", false)  # начисляем очки стиля за отмену анимации сменой оружия
	if sabre_node:  # сбрасываем позу сабли в руке, если узел существует
		sabre_node.position = sabre_rest_pos  # возвращаем саблю в базовую локальную позицию
		sabre_node.rotation = sabre_rest_rot  # возвращаем саблю в базовый локальный поворот
	if w == Weapon.SABRE and _has_nearby_enemy(12.0):  # при выборе сабли рядом с врагом выхватываем мгновенно
		_instant_unsheathe()  # пропускаем анимацию скольжения для быстрого старта боя
	else:  # иначе просто обновляем видимость моделей оружия
		_apply_weapon_visibility()  # применяем видимость для текущего оружия


func _toggle_lock_on() -> void:  # включение или сброс захвата цели Lock-On
	if locked_target and is_instance_valid(locked_target) and not ("is_dead" in locked_target and locked_target.is_dead):  # если уже захвачен живой враг — снимаем захват
		locked_target = null  # очищаем ссылку на захваченную цель
		lock_on_changed.emit(null)  # уведомляем интерфейс о снятии метки цели
		return  # выходим из функции
	var best: Node3D = null  # лучший кандидат на захват цели
	var best_score: float = -1.0  # лучшая оценка направления и дистанции
	var cam_fwd: Vector3 = _get_camera_forward_flat()  # горизонтальное направление взгляда камеры
	for e in get_tree().get_nodes_in_group("enemies"):  # перебираем всех врагов в группе enemies
		if not (e is Node3D) or not is_instance_valid(e) or ("is_dead" in e and e.is_dead):  # пропускаем невалидные или уже мёртвые объекты
			continue  # переходим к следующему врагу
		var to_e: Vector3 = e.global_position - global_position  # вектор от игрока к врагу
		var dist: float = to_e.length()  # расстояние до потенциальной цели
		if dist > 28.0 or dist < 0.2:  # отсекаем врагов дальше 28 м или ближе 0.2 м
			continue  # пропускаем врага вне допустимой дистанции
		var dot_f: float = Vector2(to_e.x, to_e.z).normalized().dot(Vector2(cam_fwd.x, cam_fwd.z))  # косинус угла между камерой и направлением на врага
		var score: float = (dot_f * 1.4 + 1.0) / maxf(dist * 0.25, 0.5)  # взвешенный скор: приоритет направлению взгляда и близости
		if score > best_score:  # если текущий враг лучше предыдущего кандидата
			best_score = score  # обновляем лучший скор
			best = e  # запоминаем нового лучшего кандидата
	locked_target = best  # фиксируем выбранную цель захвата
	lock_on_changed.emit(locked_target)  # сообщаем HUD о новой захваченной цели


func _physics_process(delta: float) -> void:  # главный цикл физики, ввода и боевой машины состояний
	if state == State.DEAD:  # после смерти отключаем обработку физики игрока
		return  # прекращаем обновление кадра

	if hitstop_timer > 0.0:  # при активном hitstop замораживаем логику для тяжести удара
		hitstop_timer -= delta  # уменьшаем оставшееся время паузы попадания
		return  # пропускаем кадр до завершения hitstop

	if has_regen_core and hp < max_hp:  # если установлено ядро регенерации — восстанавливаем здоровье
		hp = minf(hp + 3.5 * delta, max_hp)  # плавно повышаем здоровье со скоростью 3.5 ед/с до максимума
		_emit_stats()  # обновляем полоску здоровья в HUD

	# Проверка актуальности захваченной цели
	if locked_target and (not is_instance_valid(locked_target) or ("is_dead" in locked_target and locked_target.is_dead) or global_position.distance_to(locked_target.global_position) > 32.0):  # снимаем Lock-On, если цель удалена, погибла или дальше 32 м
		locked_target = null  # очищаем ссылку на потерянную цель
		lock_on_changed.emit(null)  # убираем индикатор захвата в интерфейсе

	idle_time += delta  # накапливаем время для анимаций дыхания и дрожания
	_update_timers(delta)  # обновляем боевые таймеры и перезарядки
	_update_style_decay(delta)  # применяем естественное затухание очков стиля

	var on_floor_now: bool = is_on_floor()  # проверяем, стоит ли персонаж на полу
	if on_floor_now:  # если игрок на земле — сбрасываем воздушные флаги
		coyote_timer = coyote_time  # полностью восстанавливаем время койота
		air_rave_step = 0  # сбрасываем счётчик шагов воздушного комбо
		air_rave_used = false  # разрешаем снова использовать Air Rave
		has_air_stepped = false  # сбрасываем флаг отпрыжки Enemy Step
		if not was_on_floor:  # обрабатываем момент первого касания земли
			land_squash = 1.0  # запускаем анимацию сжатия ног при приземлении
			if state == State.HELM_BREAKER:  # если падали в приёме Helm Breaker — делаем удар о землю
				_finish_helm_breaker()  # завершаем Helm Breaker взрывной волной
			elif state == State.AIR_RAVE:  # если приземлились посреди Air Rave — прерываем атаку
				_set_sabre_active(false)  # выключаем хитбокс сабли
				state = State.LOCOMOTION  # возвращаем персонажа в обычное движение
	else:  # если игрок в воздухе — считаем койот и гравитацию
		coyote_timer = maxf(coyote_timer - delta, 0.0)  # уменьшаем оставшееся время койота
		var g_scale: float = 0.28 if (state == State.AIR_RAVE and velocity.y < 1.5) else (0.55 if (state == State.HIGH_TIME and high_time_chasing) else 1.0)  # понижаем гравитацию для зависания Air Rave (0.28) и погони High Time (0.55)
		velocity.y -= gravity * g_scale * delta  # применяем масштабированную гравитацию к вертикальной скорости
	was_on_floor = on_floor_now  # сохраняем текущее состояние касания пола для следующего кадра

	# Быстрое переключение оружия (отменяет восстановление ЛЮБОЙ атаки)
	if Input.is_action_just_pressed("weapon_1"):  # клавиша 1 переключает оружие на саблю
		_switch_weapon(Weapon.SABRE)  # вызываем переключение на саблю
	elif Input.is_action_just_pressed("weapon_2"):  # клавиша 2 переключает оружие на автомат АК
		_switch_weapon(Weapon.AK)  # вызываем переключение на АК

	if Input.is_action_just_pressed("lock_on"):  # нажатие клавиши захвата переключает Lock-On
		_toggle_lock_on()  # включаем или снимаем захват цели

	# Запись в буфер ввода, чтобы быстрые нажатия в стиле DMC5 не терялись
	if Input.is_action_just_pressed("attack_light"):  # запоминаем нажатие лёгкой атаки (ЛКМ) в буфер
		buffer_action = "light"  # кладём действие лёгкой атаки в буфер
		buffer_timer = 0.20  # выставляем срок действия буфера 0.20 с
	elif Input.is_action_just_pressed("attack_heavy"):  # запоминаем нажатие тяжёлой атаки (ПКМ) в буфер
		buffer_action = "heavy"  # кладём действие тяжёлой атаки в буфер
		buffer_timer = 0.20  # выставляем срок действия буфера 0.20 с

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")  # считываем вектор клавиш движения WASD
	var move_dir: Vector3 = _get_camera_relative_dir(input_dir)  # переводим направление ввода в мировое пространство камеры
	var want_crouch: bool = Input.is_action_pressed("crouch") and on_floor_now  # приседать можно только стоя на земле
	is_crouching = want_crouch or (is_crouching and _has_low_ceiling())  # остаёмся в приседе под низким потолком даже при отпущенной клавише
	_update_crouch_collider(delta)  # плавно меняем высоту капсулы коллайдера приседа
	is_sprinting = (  # условия включения спринта
		not is_crouching  # нельзя спринтовать в приседе
		and current_weapon == Weapon.SABRE  # спринт доступен только с саблей
		and Input.is_action_pressed("sprint")  # должна быть зажата клавиша спринта
		and move_dir.length_squared() > 0.001  # должно быть ненулевое направление движения
	)  # закрытие выражения условий спринта

	if Input.is_action_just_pressed("bio_heal"):  # нажатие клавиши биолечения
		_try_bio_heal()  # пытаемся потратить биоэнергию на лечение

	# ПРЫЖОК + ENEMY STEP (отмена отпрыжкой от ближайшего врага)
	if Input.is_action_just_pressed("jump") and state != State.SABRE_FINISHER:  # обработка прыжка и Enemy Step (кроме фазы добивания)
		if coyote_timer > 0.0:  # если игрок на земле или в окне койота — обычный прыжок
			_set_sabre_active(false)  # выключаем хитбокс сабли перед прыжком
			combo_queued = false  # сбрасываем очередь ударов комбо
			buffer_action = ""  # очищаем буфер ввода атак
			velocity.y = jump_velocity  # задаём вертикальный импульс прыжка
			coyote_timer = 0.0  # расходуем время койота, чтобы не прыгнуть дважды
			if state in [State.ATTACK_LIGHT, State.STINGER, State.HIGH_TIME, State.MILLION_STAB, State.TAUNT]:  # отменяем текущую наземную атаку или насмешку прыжком
				state = State.LOCOMOTION  # переводим персонажа в состояние движения
		else:  # если мы уже в воздухе — пробуем выполнить Enemy Step
			var step_target: Node3D = _find_enemy_step_target()  # ищем врага достаточно близко для отталкивания
			if step_target:  # если враг рядом найден
				_perform_enemy_step(step_target)  # выполняем отпрыжку с обновлением воздушного комбо

	# Рывок Trickster (отменяет восстановление почти любого приёма)
	if Input.is_action_just_pressed("dash") and dash_cd_timer <= 0.0 and state not in [State.DASH, State.SABRE_FINISHER]:  # рывок Trickster с отменой почти любых атак (кроме рывка и добивания)
		_start_dash(move_dir)  # запускаем рывок в направлении ввода

	# Автоматическое обнажение и убирание сабли (один чистый тик за кадр физики)
	if draw_anim_timer > 0.0:  # обновляем таймер анимации скольжения сабли в ножнах
		draw_anim_timer -= delta  # уменьшаем оставшееся время анимации ножен
		if draw_anim_timer <= 0.0:  # когда анимация скольжения завершилась
			if draw_blade_mesh: draw_blade_mesh.visible = false  # скрываем временный прокси-клинок
			if draw_mode == -1:  # если это было вложение в ножны
				sabre_sheathed = true  # фиксируем, что сабля убрана
			draw_mode = 0  # сбрасываем режим анимации ножен
			_apply_weapon_visibility()  # обновляем видимость постоянной сабли и рукояти
	var enemy_close: bool = _has_nearby_enemy(9.5)  # проверяем, есть ли враг в радиусе 9.5 м
	if current_weapon == Weapon.SABRE:  # логика авто-обнажения работает только когда активна сабля
		if enemy_close or state not in [State.LOCOMOTION, State.DASH]:  # вблизи врага или во время атаки сабля должна быть обнажена
			combat_calm_timer = 0.0  # обнуляем таймер мирного спокойствия
			if sabre_sheathed and draw_mode != 1:  # если сабля в ножнах и ещё не вынимается
				_unsheathe_sabre()  # запускаем анимацию выхватывания сабли
		else:  # когда врагов рядом нет и мы просто ходим
			combat_calm_timer += delta  # накапливаем время спокойствия вне боя
			if combat_calm_timer >= 3.2 and not sabre_sheathed and draw_mode != -1 and state == State.LOCOMOTION:  # через 3.2 с покоя автоматически убираем саблю в ножны
				_sheathe_sabre()  # запускаем анимацию вложения сабли

	# Отслеживание паузы между 2-м и 3-м ударом для ветки Million Stab
	if state == State.LOCOMOTION and can_branch_million_stab:  # отслеживаем паузу после 2-го удара в состоянии ходьбы
		pause_elapsed += delta  # увеличиваем прошедшее время паузы
		if pause_elapsed > pause_combo_max:  # если пауза превысила верхний предел для Million Stab
			can_branch_million_stab = false  # закрываем окно ответвления Million Stab
			pause_elapsed = 0.0  # сбрасываем таймер паузы

	match state:  # ветвление логики по текущему состоянию персонажа
		State.LOCOMOTION:  # состояние свободного перемещения и старта приёмов
			_process_locomotion(move_dir, delta)  # обновляем горизонтальную скорость и поворот тела
			if current_weapon == Weapon.SABRE:  # если активна сабля — проверяем атаки ближнего боя
				if Input.is_action_just_pressed("taunt") and on_floor_now:  # нажатие насмешки на земле запускает провокацию
					_start_taunt()  # переходим в состояние насмешки
				elif _consume_buffer("light"):  # потребляем буферизованное нажатие ЛКМ
					if not on_floor_now:  # если игрок находится в воздухе
						if input_dir.y > 0.45:  # при отклонении назад (S) запускаем удар вниз
							_start_helm_breaker(move_dir)  # начинаем пикирующий Helm Breaker
						else:  # иначе выполняем воздушный удар
							_start_air_rave(move_dir)  # запускаем очередной шаг Air Rave
					elif can_branch_million_stab and pause_elapsed >= pause_combo_min:  # на земле после нужной паузы после 2-го удара
						_start_million_stab(move_dir)  # запускаем шквал уколов Million Stab
					else:  # иначе выполняем обычный шаг комбо A
						_start_light_attack(move_dir)  # начинаем лёгкую атаку саблей
				elif _consume_buffer("heavy"):  # потребляем буферизованное нажатие ПКМ
					if not on_floor_now:  # в воздухе ПКМ всегда запускает Helm Breaker
						_start_helm_breaker(move_dir)  # начинаем пикирующий Helm Breaker
					elif _is_forward_command(input_dir, move_dir):  # при движении вперёд к врагу запускаем Stinger
						_start_stinger(move_dir)  # выполняем скоростной выпад Stinger
					else:  # в нейтрали или назад запускаем High Time
						_start_high_time(move_dir)  # выполняем подбрасывающий апперкот High Time
			else:  # если активен автомат АК
				if Input.is_action_pressed("attack_light") and fire_cd_timer <= 0.0:  # удерживание ЛКМ ведёт непрерывную стрельбу по кулдауну
					_fire_ak()  # производим выстрел лучом из АК

		State.ATTACK_LIGHT:  # состояние обычного удара комбо A
			if Input.is_action_just_pressed("attack_light"):  # при повторном нажатии ЛКМ ставим следующий удар в очередь
				combo_queued = true  # включаем флаг продолжения комбо
			_process_attack_motion(delta)  # плавно тормозим инерцию выпада
			var p: float = _state_progress()  # нормализованный прогресс текущей атаки (0..1)
			# Активное окно попадания совпадает со взрывной фазой удара DMC5
			var active_start: float = 0.22 if combo_step <= 2 else (0.18 if combo_step == 3 else 0.26)  # начало активного окна урона в зависимости от номера удара
			var active_end: float = 0.62 if combo_step <= 2 else (0.72 if combo_step == 3 else 0.68)  # конец активного окна урона в зависимости от номера удара
			_set_sabre_active(p >= active_start and p <= active_end)  # включаем хитбокс сабли строго внутри активного окна
			# Разрешаем ответвление в Stinger или High Time во время восстановления
			if p >= 0.72 and _consume_buffer("heavy"):  # с 72% анимации можно прерваться в тяжёлый спецприём
				_set_sabre_active(false)  # выключаем хитбокс перед переходом
				if _is_forward_command(input_dir, move_dir):  # если ввод направлен вперёд — Stinger
					_start_stinger(move_dir)  # переходим к выпаду Stinger
				else:  # иначе — High Time
					_start_high_time(move_dir)  # переходим к подбрасыванию High Time
			elif p >= 0.74 and combo_queued:  # с 74% анимации можно продолжить цепочку комбо A
				_set_sabre_active(false)  # выключаем хитбокс перед следующим ударом
				combo_queued = false  # снимаем флаг очереди
				if combo_step >= light_damages.size():  # после 4-го удара запускаем финальное добивание
					_start_sabre_finisher(move_dir)  # переходим к 5-му удару с пробитием головы
				else:  # иначе продолжаем следующий шаг комбо
					_start_light_attack(move_dir)  # запускаем очередной лёгкий удар
			elif state_timer <= 0.0:  # когда таймер атаки полностью истёк
				_set_sabre_active(false)  # выключаем хитбокс сабли
				if combo_step == 2:  # после 2-го удара даём шанс войти в Million Stab паузой
					# Открываем окно комбо с паузой для перехода в Million Stab
					can_branch_million_stab = true  # разрешаем ветку Million Stab
					pause_elapsed = 0.0  # обнуляем счётчик времени паузы
				state = State.LOCOMOTION  # возвращаемся в свободное движение
				combo_reset_timer = combo_window  # запускаем окно сохранения шага комбо

		State.STINGER:  # состояние скоростного выпада Stinger
			var p: float = _state_progress()  # прогресс анимации выпада (0..1)
			if p < 0.16:  # первые 16% анимации — пружинящий замах на месте
				# Фаза собранной подготовки перед выпадом
				velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)  # резко гасим горизонтальную скорость по X
				velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)  # резко гасим горизонтальную скорость по Z
				_set_sabre_active(false)  # хитбокс ещё выключен на фазе подготовки
			elif p < 0.62:  # фаза 16%..62% — активный рывок с пробиванием
				# Молниеносный выпад вперёд для быстрого сближения с врагом
				var speed_k: float = 1.0 - ((p - 0.16) / 0.46) * 0.42  # плавное затухание скорости к концу выпада
				velocity.x = stinger_dir.x * 26.0 * speed_k  # скоростное движение по X в направлении выпада
				velocity.z = stinger_dir.z * 26.0 * speed_k  # скоростное движение по Z в направлении выпада
				_set_sabre_active(true)  # включаем хитбокс сабли на весь рывок
			else:  # финальная фаза восстановления и торможения
				velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)  # жёстко тормозим скорость по X после выпада
				velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)  # жёстко тормозим скорость по Z после выпада
				_set_sabre_active(false)  # выключаем хитбокс сабли
				if _consume_buffer("heavy"):  # на выходе можно связать с другой тяжёлой атакой
					if _is_forward_command(input_dir, move_dir):  # при вводе вперёд повторяем Stinger
						_start_stinger(move_dir)  # запускаем повторный выпад Stinger
					else:  # иначе переходим в High Time
						_start_high_time(move_dir)  # подбрасываем врага после выпада
				elif _consume_buffer("light"):  # буфер ЛКМ переводит Stinger сразу в Million Stab
					_start_million_stab(move_dir)  # запускаем серию быстрых уколов
			if state_timer <= 0.0:  # по окончании длительности выпада
				_set_sabre_active(false)  # гарантированно выключаем хитбокс
				state = State.LOCOMOTION  # возвращаемся в обычное движение
				combo_step = 0  # сбрасываем шаг наземного комбо

		State.HIGH_TIME:  # состояние подбрасывающего удара High Time
			var p: float = _state_progress()  # прогресс анимации High Time (0..1)
			_process_attack_motion(delta)  # плавно замедляем горизонтальный импульс
			_set_sabre_active(p >= 0.20 and p <= 0.66)  # активное окно подбрасывающего взмаха 20%..66%
			# Удержание ПКМ запускает игрока в воздух вслед за подброшенным врагом
			if p >= 0.34 and not high_time_chasing and Input.is_action_pressed("attack_heavy"):  # при удержании ПКМ с 34% анимации взлетаем за врагом
				high_time_chasing = true  # отмечаем активный режим воздушной погони
				velocity.y = 11.4  # подпрыгиваем вверх с импульсом 11.4
				fov_kick.emit(5.0)  # расширяем FOV для драйва взлёта
			if p >= 0.72 and high_time_chasing and _consume_buffer("light"):  # на высоте погони ЛКМ переводит в Air Rave
				_set_sabre_active(false)  # выключаем хитбокс перед переходом
				_start_air_rave(move_dir)  # начинаем воздушное комбо Air Rave
			elif state_timer <= 0.0:  # по завершении таймера High Time
				_set_sabre_active(false)  # выключаем хитбокс сабли
				high_time_chasing = false  # сбрасываем флаг воздушной погони
				state = State.LOCOMOTION  # возвращаемся в обычное движение
				combo_step = 0  # сбрасываем шаг наземного комбо

		State.MILLION_STAB:  # состояние серии уколов Million Stab
			_process_attack_motion(delta)  # гасим лишнюю скорость между уколами
			stab_tick_timer -= delta  # уменьшаем таймер интервала до следующего укола
			if Input.is_action_just_pressed("attack_light") and stab_max_ticks < 10:  # быстрые нажатия ЛКМ продлевают серию до 10 уколов
				stab_max_ticks = mini(stab_max_ticks + 1, 10)  # увеличиваем предел уколов, не превышая 10
			if stab_tick_timer <= 0.0 and stab_ticks < stab_max_ticks:  # пора нанести очередной укол серии
				stab_ticks += 1  # увеличиваем счётчик нанесённых уколов
				stab_side = -stab_side  # чередуем левую и правую сторону удара
				stab_tick_timer = 0.095  # выставляем короткий интервал 0.095 с между уколами
				state_timer = maxf(state_timer, 0.20)  # продлеваем состояние, чтобы серия успела завершиться
				hit_targets.clear()  # очищаем список целей, чтобы бить тех же врагов снова
				_set_sabre_active(true)  # активируем хитбокс для нового укола
				velocity.x = _get_mesh_forward().x * 3.8  # слегка толкаем персонажа вперёд по X
				velocity.z = _get_mesh_forward().z * 3.8  # слегка толкаем персонажа вперёд по Z
				slash_styled.emit("million_stab")  # запускаем эффект стилизованного укола
				camera_shake.emit(0.11)  # добавляем короткую тряску камеры на каждом уколе
			elif stab_tick_timer < 0.045:  # между уколами кратко отключаем хитбокс
				_set_sabre_active(false)  # выключаем хитбокс для повторной регистрации урона
			if state_timer <= 0.0 and stab_ticks >= stab_max_ticks:  # завершаем приём после всех запланированных уколов
				_set_sabre_active(false)  # выключаем хитбокс сабли
				can_branch_million_stab = false  # сбрасываем возможность повторного ветвления
				combo_step = 0  # сбрасываем шаг наземного комбо
				state = State.LOCOMOTION  # возвращаемся в состояние движения

		State.AIR_RAVE:  # состояние воздушного комбо Air Rave
			var p: float = _state_progress()  # прогресс текущего воздушного взмаха (0..1)
			# Плавное зависание в воздухе рядом с подброшенной целью
			velocity.x = move_toward(velocity.x, move_dir.x * 3.2, 8.0 * delta)  # мягкое подруливание в воздухе по X
			velocity.z = move_toward(velocity.z, move_dir.z * 3.2, 8.0 * delta)  # мягкое подруливание в воздухе по Z
			_set_sabre_active(p >= 0.18 and p <= 0.72)  # активное окно попадания Air Rave 18%..72%
			if p >= 0.62 and _consume_buffer("heavy"):  # с 62% анимации можно завершить серию Helm Breaker
				_set_sabre_active(false)  # выключаем хитбокс перед переходом
				_start_helm_breaker(move_dir)  # начинаем вертикальное пике Helm Breaker
			elif p >= 0.65 and _consume_buffer("light") and air_rave_step < 3:  # с 65% анимации можно выполнить следующий удар Air Rave
				_set_sabre_active(false)  # выключаем хитбокс перед новым взмахом
				_start_air_rave(move_dir)  # запускаем следующий шаг воздушного комбо
			elif state_timer <= 0.0:  # по истечении таймера воздушного удара
				_set_sabre_active(false)  # выключаем хитбокс сабли
				state = State.LOCOMOTION  # возвращаемся в состояние обычного полёта/движения

		State.HELM_BREAKER:  # состояние пикирующего удара Helm Breaker
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)  # гасим горизонтальную скорость по X в падении
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)  # гасим горизонтальную скорость по Z в падении
			velocity.y = minf(velocity.y - 52.0 * delta, -24.0)  # ускоряем падение вниз до -24 м/с и быстрее
			_set_sabre_active(true)  # держим хитбокс активным всё время падения

		State.SABRE_FINISHER:  # состояние добивания 5-го удара с пробитием головы
			_process_attack_motion(delta)  # плавно замедляем инерцию во время добивания
			var p: float = _state_progress()  # прогресс анимации добивания (0..1)
			if finisher_target and is_instance_valid(finisher_target):  # если зафиксирована живая цель добивания
				var to_e: Vector3 = finisher_target.global_position - global_position  # горизонтальный вектор к цели добивания
				to_e.y = 0.0  # обнуляем вертикальную составляющую вектора
				var dist_e: float = to_e.length()  # считаем дистанцию по земле до цели
				if dist_e > 0.05:  # если дистанция значима — поворачиваемся к цели
					_face_dir_instant(to_e.normalized())  # мгновенно разворачиваем модель лицом к врагу
				if p >= 0.30 and p <= 0.54 and dist_e > 1.35:  # на фазе 30%..54% совершаем рывок к далёкой цели
					velocity.x = to_e.normalized().x * 16.5  # скоростной подлёт к врагу по X
					velocity.z = to_e.normalized().z * 16.5  # скоростной подлёт к врагу по Z
				elif p >= 0.54 and not finisher_impale_done:  # на 54% анимации наносим решающее пробитие головы
					finisher_impale_done = true  # защищаемся от повторного срабатывания казни
					_execute_head_impale(finisher_target)  # вызываем казнь с эффектом пробития головы
			elif p >= 0.54 and not finisher_impale_done:  # если цель потеряна, но дошли до точки удара
				finisher_impale_done = true  # помечаем момент удара выполненным
				_set_sabre_active(true)  # просто включаем хитбокс сабли
			if state_timer <= 0.0:  # по завершении всей анимации добивания
				_set_sabre_active(false)  # выключаем хитбокс сабли
				finisher_target = null  # очищаем ссылку на цель добивания
				finisher_impale_done = false  # сбрасываем флаг выполненного пробития
				if draw_blade_mesh: draw_blade_mesh.visible = false  # скрываем временный вращающийся клинок
				if sabre_node:  # возвращаем постоянную саблю в руке в нормальный вид
					sabre_node.visible = (current_weapon == Weapon.SABRE and not sabre_sheathed)  # показываем саблю, если она выбрана и вынута
					sabre_node.position = sabre_rest_pos  # сбрасываем локальную позицию сабли
					sabre_node.rotation = sabre_rest_rot  # сбрасываем локальный поворот сабли
				state = State.LOCOMOTION  # возвращаемся в свободное движение
				combo_step = 0  # сбрасываем шаг комбо на начало

		State.TAUNT:  # состояние насмешки (провокации)
			_process_attack_motion(delta)  # гасим остаточную скорость перемещения
			var p: float = _state_progress()  # прогресс анимации насмешки (0..1)
			if p >= 0.45 and not taunt_reward_given:  # на 45% анимации начисляем бонус за насмешку
				taunt_reward_given = true  # отмечаем, что награда уже выдана
				if _has_nearby_enemy(18.0):  # награда даётся только если враг в радиусе 18 м
					bio_energy = minf(bio_energy + 12.0, max_bio_energy)  # восполняем 12 ед. биоэнергии
					_add_style_points(48.0, "taunt", "НАСМЕШКА!", false)  # даём крупный бонус стиля за смелую насмешку
					_emit_stats()  # обновляем шкалу биоэнергии в HUD
			if _consume_buffer("light"):  # насмешку можно мгновенно прервать лёгкой атакой
				_start_light_attack(move_dir)  # начинаем комбо A
			elif _consume_buffer("heavy"):  # насмешку можно прервать тяжёлой атакой
				if _is_forward_command(input_dir, move_dir):  # если ввод вперёд — Stinger
					_start_stinger(move_dir)  # выполняем выпад Stinger
				else:  # иначе — High Time
					_start_high_time(move_dir)  # выполняем подбрасывающий удар
			elif state_timer <= 0.0:  # по истечении анимации насмешки
				state = State.LOCOMOTION  # возвращаемся в состояние движения

		State.DASH:  # состояние уклоняющего рывка Trickster
			velocity.x = dash_direction.x * dash_speed  # движемся с полной скоростью рывка по X
			velocity.z = dash_direction.z * dash_speed  # движемся с полной скоростью рывка по Z
			if state_timer <= 0.0:  # по завершении длительности рывка
				state = State.LOCOMOTION  # возвращаемся в обычное движение

	# Обновляем маркер дульного среза АК точно на кончике ствола
	if ak_muzzle and current_weapon == Weapon.AK and ak_node:  # если в руках АК — смещаем маркер дула к концу ствола
		ak_muzzle.global_position = ak_node.global_position + (ak_node.global_basis.y.normalized() * 0.56)  # вычисляем мировую позицию дульного среза вдоль оси Y узла АК

	_update_natural_animation(delta)  # обновляем все процедурные позы и анимации суставов
	move_and_slide()  # выполняем физическое перемещение с коллизиями и скольжением


## Помощник истинных 3-фазных кривых анимации DMC5:
## возвращает словарь {phase: 0=замах, 1=взрывной удар, 2=доведение; u: кривая 0..1}
func _dmc_phase(t: float, antic_end: float, snap_end: float) -> Dictionary:  # делит прогресс удара t на фазы замаха, удара и доведения
	if t < antic_end:  # фаза 0: замах до antic_end
		var u: float = clampf(t / maxf(antic_end, 0.001), 0.0, 1.0)  # нормализуем прогресс внутри фазы замаха
		return {"phase": 0, "u": u * u}  # квадратичное ускорение для пружинящей подготовки замаха
	elif t < snap_end:  # фаза 1: резкий удар между antic_end и snap_end
		var u: float = clampf((t - antic_end) / maxf(snap_end - antic_end, 0.001), 0.0, 1.0)  # нормализуем прогресс внутри фазы взрывного удара
		return {"phase": 1, "u": 1.0 - pow(1.0 - u, 4.0)}  # взрывная кривая 4-й степени для хлёсткого рывка клинка
	else:  # фаза 2: инерционное доведение и возврат после snap_end
		var u: float = clampf((t - snap_end) / maxf(1.0 - snap_end, 0.001), 0.0, 1.0)  # нормализуем прогресс внутри фазы доведения
		return {"phase": 2, "u": _ease_out_cubic(u)}  # кубическое замедление для весомой остановки и возврата


func _state_progress() -> float:  # возвращает нормализованный прогресс текущего состояния (0..1)
	return clampf(1.0 - (state_timer / maxf(state_duration, 0.01)), 0.0, 1.0)  # вычисляем долю прошедшего времени с защитой от деления на 0


func _update_natural_animation(delta: float) -> void:  # расчёт процедурной анимации тела, ног, рук и оружия
	if not visual_model:  # выходим, если визуальная модель отсутствует
		return  # прерываем расчёт анимаций

	recoil_amount = move_toward(recoil_amount, 0.0, 7.5 * delta)  # плавно гасим отдачу от выстрелов АК
	land_squash = move_toward(land_squash, 0.0, 6.5 * delta)  # плавно убираем присед от приземления

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)  # выделяем горизонтальную составляющую скорости
	var horiz_speed: float = horiz_vel.length()  # считаем текущую горизонтальную скорость
	var on_floor_now: bool = is_on_floor()  # запоминаем, касается ли игрок земли

	var target_move_blend: float = clampf(horiz_speed / walk_speed, 0.0, 1.0)  # целевой коэффициент ходьбы по отношению к walk_speed
	var target_sprint_blend: float = 1.0 if is_sprinting else 0.0  # целевой коэффициент бега (1 при спринте)
	move_blend = move_toward(move_blend, target_move_blend, 7.5 * delta)  # плавно приближаем текущий коэффициент ходьбы
	sprint_blend = move_toward(sprint_blend, target_sprint_blend, 6.5 * delta)  # плавно приближаем текущий коэффициент спринта

	var stride_sign: float = 1.0  # направление шага: вперёд (+1) или назад (-1)
	if horiz_speed > 0.25:  # определяем знак шага только при заметном движении
		var fwd_dot: float = horiz_vel.normalized().dot(_get_mesh_forward())  # проектируем скорость на переднюю ось модели
		stride_sign = 1.0 if fwd_dot >= -0.25 else -1.0  # инвертируем цикл походки при движении спиной вперёд

	var body_pos: Vector3 = base_model_pos  # целевое смещение всей модели тела
	var body_rot: Vector3 = base_model_rot  # целевой поворот всей модели тела
	var leg_l := Vector3.ZERO  # целевой дополнительный поворот левого бедра
	var knee_l := Vector3.ZERO  # целевой дополнительный поворот левого колена
	var leg_r := Vector3.ZERO  # целевой дополнительный поворот правого бедра
	var knee_r := Vector3.ZERO  # целевой дополнительный поворот правого колена
	var arm_l := Vector3.ZERO  # целевой дополнительный поворот левого плеча
	var elbow_l := Vector3.ZERO  # целевой дополнительный поворот левого локтя
	var arm_r := Vector3.ZERO  # целевой дополнительный поворот правого плеча
	var elbow_r := Vector3.ZERO  # целевой дополнительный поворот правого локтя

	# Точный расчёт приседа со стопами на полу (ботинки не проваливаются)
	body_pos.y -= land_squash * 0.08 + crouch_blend * 0.14  # опускаем таз пропорционально приземлению и приседу
	var land_knee: float = land_squash * 0.36 + crouch_blend * 1.26  # сгибаем колени для компенсации снижения таза
	var crouch_hip: float = -crouch_blend * 0.76  # наклоняем бёдра назад в приседе для сохранения опоры

	var snap_mult: float = 22.0  # базовая скорость интерполяции позы тела

	match state:  # формируем целевые углы суставов по текущему состоянию
		State.LOCOMOTION:  # поза для обычного передвижения, прыжка и покоя
			if not on_floor_now:  # ветка анимации в воздухе
				var rising: bool = velocity.y > 0.0  # определяем, поднимается ли персонаж вверх
				leg_l.x = -0.38 if rising else -0.18  # поднимаем левое бедро на взлёте сильнее, чем при падении
				knee_l.x = 0.72 if rising else 0.45  # сгибаем левое колено в прыжке
				leg_r.x = 0.22 if rising else -0.28  # отводим правое бедро для динамичного силуэта
				knee_r.x = 0.55 if rising else 0.35  # сгибаем правое колено в воздухе
				arm_l = Vector3(-0.45 if rising else -0.65, 0.0, 0.28)  # поднимаем левую руку для баланса в полёте
				elbow_l.x = -0.55  # полусогнутый левый локоть в воздухе
				arm_r = Vector3(-0.25 if rising else -0.55, 0.0, -0.28)  # разводим правую руку для равновесия
				elbow_r.x = -0.45  # полусогнутый правый локоть в воздухе
				body_rot.x = 0.16 if rising else -0.06  # лёгкий наклон корпуса вперёд при взлёте и назад при падении
			else:  # ветка анимации ходьбы и спринта на земле
				var freq: float = lerpf(6.8, 10.4, sprint_blend)  # частота шагов зависит от доли спринта
				gait_phase += delta * freq * move_blend * stride_sign  # продвигаем фазу цикла ходьбы с учётом направления
				var s: float = sin(gait_phase)  # синус фазы для размаха бёдер и рук
				var c: float = cos(gait_phase)  # косинус фазы для подъёма коленей

				var hip_amp: float = lerpf(0.24, 0.38, sprint_blend) * move_blend  # амплитуда маха бёдер, растущая при спринте
				var knee_lift: float = lerpf(0.26, 0.50, sprint_blend) * move_blend  # амплитуда сгибания коленей при подъёме ноги
				var arm_amp: float = lerpf(0.18, 0.30, sprint_blend) * move_blend  # амплитуда маха рук
				var bob_amp: float = lerpf(0.014, 0.032, sprint_blend) * move_blend  # вертикальная раскачка тела (боббинг) при шаге

				leg_l.x = -s * hip_amp + crouch_hip  # движение левого бедра с добавлением поправки приседа
				leg_r.x = s * hip_amp + crouch_hip  # противофазное движение правого бедра с приседом
				knee_l.x = maxf(0.0, c) * knee_lift + land_knee  # сгибание левого колена при выносе ноги и приседе
				knee_r.x = maxf(0.0, -c) * knee_lift + land_knee  # сгибание правого колена при выносе ноги и приседе

				arm_l.x = s * arm_amp  # маятниковое движение левой руки
				arm_r.x = -s * arm_amp * (0.60 if current_weapon == Weapon.SABRE else 0.35)  # ослабленный мах правой руки, несущей оружие
				elbow_l.x = -0.14 - lerpf(0.14, 0.45, sprint_blend) * move_blend  # сгибание левого локтя усиливается при спринте
				elbow_r.x = -0.18 - lerpf(0.18, 0.42, sprint_blend) * move_blend  # сгибание правого локтя усиливается при спринте

				var breath: float = sin(idle_time * 2.1) * (1.0 - move_blend * 0.65)  # спокойное дыхание, ослабевающее на полном ходу
				body_pos.y += absf(s) * bob_amp + breath * 0.010  # складываем вертикальный ритм шагов и дыхания
				body_rot.x += lerpf(0.03, 0.14, sprint_blend) * move_blend + crouch_blend * 0.14  # наклон корпуса вперёд при беге и в приседе
				body_rot.y += s * lerpf(0.02, 0.048, sprint_blend) * move_blend  # лёгкое скручивание плеч в такт шагам

				arm_l.z = 0.04  # слегка отводим левую руку в сторону от корпуса
				arm_r.z = -0.06  # слегка отводим правую руку от корпуса

			if current_weapon == Weapon.AK:  # переопределение позы рук при прицеливании из АК
				var cam_pitch: float = camera_pivot.rotation.x if camera_pivot else 0.0  # берём вертикальный наклон камеры для слежения руками
				arm_l = Vector3(-1.38 - cam_pitch * 0.85 + recoil_amount * 0.14, 0.0, 0.04)  # поднимаем левую руку по углу прицеливания и отдаче
				elbow_l = Vector3(-0.18 + recoil_amount * 0.10, 0.0, 0.0)  # сгибаем левый локоть с учётом толчка отдачи
				arm_r = Vector3(-0.22, 0.0, -0.10)  # удерживаем правую руку в нейтральной опорной позе
				elbow_r = Vector3(-0.48, 0.0, 0.0)  # сгибаем правый локоть на опоре
				body_rot.x -= recoil_amount * 0.04  # лёгкий кивок корпуса назад от отдачи выстрела
			elif on_floor_now:  # если на земле и в руках сабля
				if draw_anim_timer > 0.0 and draw_mode != 0:  # анимация руки, тянущейся к ножнам при выхватывании/вложении
					var p_d: float = 1.0 - (draw_anim_timer / maxf(draw_anim_duration, 0.01))  # прогресс анимации скольжения (0..1)
					var w_d: float = _ease_out_cubic(p_d) if draw_mode == 1 else (1.0 - _ease_out_cubic(p_d))  # весовой коэффициент вынимания (прямой) или вложения (обратный)
					var reach: float = sin(p_d * PI)  # дуга приближения руки к рукояти на середине движения
					arm_r = Vector3(lerpf(-1.05, -0.22, w_d), lerpf(1.05, 0.0, w_d), lerpf(0.42, -0.08, w_d))  # переводим правую руку от пояса с ножнами к боевому хвату
					elbow_r = Vector3(-0.82 * reach - 0.16 * w_d, 0.0, 0.0)  # сгибаем правый локоть в момент захвата рукояти
					arm_l = Vector3(-0.30 * reach, 0.16 * reach, 0.08)  # слегка придерживаем ножны левой рукой
					body_rot.y += 0.24 * reach  # скручиваем корпус в сторону ножен во время движения
				elif not sabre_sheathed:  # когда сабля обнажена и анимации ножен завершены
					# Уверенная низкая боевая стойка Данте из DMC5 при обнажённой сабле
					arm_r.x -= 0.26  # слегка выставляем правую руку с саблей вперёд
					arm_r.z = -0.20  # отводим правую руку чуть в сторону
					elbow_r.x -= 0.34  # присгибаем правый локоть в боевой готовности
					body_rot.y -= 0.10 * (1.0 - move_blend * 0.6)  # лёгкий разворот корпуса боком в стойке покоя

		State.ATTACK_LIGHT:  # анимации 4 ударов наземного комбо A
			var t: float = _state_progress()  # нормализованный прогресс удара
			snap_mult = 38.0  # повышенная резкость отклика суставов в бою
			if combo_step == 1:  # первый удар комбо A (диагональ сверху вниз)
				# Удар 1: резкий замах с правого плеча -> взрывной диагональный рубящий вниз-влево -> весомая пауза
				var dp := _dmc_phase(t, 0.24, 0.44)  # разбиваем удар на замах (0.24), хлёсткий рывок (0.44) и доведение
				if dp["phase"] == 0:  # фаза 0: заведение клинка за правое плечо
					var u: float = dp["u"]  # локальный прогресс внутри фазы замаха
					body_rot = Vector3(-0.10 * u, -0.68 * u, -0.08 * u)  # отклоняем и скручиваем корпус вправо
					body_pos.y -= 0.06 * u  # слегка подседаем для накопления энергии удара
					arm_r = Vector3(lerpf(-0.4, -2.18, u), lerpf(0.0, -0.62, u), lerpf(-0.2, -0.82, u))  # высоко заносим правую руку назад и вверх
					elbow_r = Vector3(lerpf(-0.3, -0.92, u), 0.0, 0.0)  # сильно сгибаем правый локоть на замахе
					arm_l = Vector3(lerpf(0.0, 0.38, u), 0.0, 0.28)  # выводим левую руку для противовеса
					leg_l.x = -0.28 * u; knee_l.x = 0.42 * u  # шаг левой ногой с подгибом колена
					leg_r.x = 0.26 * u; knee_r.x = 0.22 * u  # опора на правую ногу с лёгким сгибом
				elif dp["phase"] == 1:  # фаза 1: взрывной диагональный взмах вниз-влево
					var u: float = dp["u"]  # локальный прогресс внутри фазы удара
					body_rot = Vector3(lerpf(-0.10, 0.26, u), lerpf(-0.68, 0.86, u), lerpf(-0.08, 0.12, u))  # резко наклоняем и разворачиваем корпус влево
					body_pos.y = lerpf(-0.06, -0.02, u)  # приподнимаемся из подседа при переносе веса
					arm_r = Vector3(lerpf(-2.18, -0.28, u), lerpf(-0.62, 1.05, u), lerpf(-0.82, 0.84, u))  # резко протягиваем саблю по диагонали через корпус
					elbow_r = Vector3(lerpf(-0.92, -0.10, u), 0.0, 0.0)  # почти полностью выпрямляем правый локоть на ударе
					arm_l = Vector3(lerpf(0.38, -0.45, u), 0.0, 0.28)  # отбрасываем левую руку назад для баланса
					leg_l.x = -0.34; knee_l.x = 0.48  # широкий упор левой ногой вперёд
					leg_r.x = 0.34; knee_r.x = 0.18  # прямая толчковая правая нога сзади
				else:  # фаза 2: весомое доведение после взмаха
					var u: float = dp["u"]  # локальный прогресс фазы доведения
					body_rot = Vector3(lerpf(0.26, 0.10, u), lerpf(0.86, 0.62, u), lerpf(0.12, 0.04, u))  # плавно расслабляем разворот корпуса
					arm_r = Vector3(lerpf(-0.28, -0.46, u), lerpf(1.05, 0.88, u), lerpf(0.84, 0.62, u))  # слегка возвращаем правую руку к центру
					elbow_r = Vector3(lerpf(-0.10, -0.26, u), 0.0, 0.0)  # чуть подгибаем правый локоть
					arm_l = Vector3(-0.36, 0.0, 0.26)  # удерживаем левую руку сзади в противовесе
					leg_l.x = -0.26; knee_l.x = 0.36  # слегка уменьшаем выпад левой ноги
					leg_r.x = 0.24; knee_r.x = 0.22  # уравновешиваем положение правой ноги
			elif combo_step == 2:  # второй удар комбо A (восходящий обратный взмах)
				# Удар 2: отвод клинка за левое бедро -> хлёсткий восходящий диагональный удар обратной стороной
				var dp := _dmc_phase(t, 0.22, 0.44)  # фазы 2-го удара: замах 0.22, удар 0.44
				if dp["phase"] == 0:  # фаза 0: заведение клинка к левому бедру
					var u: float = dp["u"]  # локальный прогресс фазы замаха
					body_rot = Vector3(0.14 * u, lerpf(0.55, 0.88, u), 0.06 * u)  # доворачиваем корпус влево для бэкхенда
					arm_r = Vector3(lerpf(-0.46, -0.42, u), lerpf(0.88, 1.24, u), lerpf(0.62, 0.96, u))  # уводим правую руку поперёк корпуса влево
					elbow_r = Vector3(-0.32, 0.0, 0.0)  # держим правый локоть слегка согнутым
					arm_l = Vector3(-0.42, 0.0, 0.28)  # отводим левую руку в сторону
				elif dp["phase"] == 1:  # фаза 1: резкий обратный взмах вверх и вправо
					var u: float = dp["u"]  # локальный прогресс фазы удара
					body_rot = Vector3(lerpf(0.14, -0.06, u), lerpf(0.88, -0.92, u), lerpf(0.06, -0.10, u))  # резко раскручиваем корпус обратно вправо
					arm_r = Vector3(lerpf(-0.42, -1.96, u), lerpf(1.24, -0.95, u), lerpf(0.96, -0.90, u))  # выстреливаем правую руку вверх-вправо по дуге
					elbow_r = Vector3(lerpf(-0.32, -0.48, u), 0.0, 0.0)  # разгибаем локоть в верхней точке дуги
					arm_l = Vector3(lerpf(-0.42, 0.48, u), 0.0, 0.28)  # подаём левую руку вперёд-вверх для баланса
					leg_l.x = 0.24; knee_l.x = 0.24  # опираемся на левую ногу
					leg_r.x = -0.32; knee_r.x = 0.44  # выносим правую ногу с согнутым коленом
				else:  # фаза 2: фиксация и возврат после бэкхенда
					var u: float = dp["u"]  # локальный прогресс фазы доведения
					body_rot = Vector3(lerpf(-0.06, 0.08, u), lerpf(-0.92, -0.70, u), -0.05)  # частично возвращаем поворот корпуса
					arm_r = Vector3(lerpf(-1.96, -1.62, u), -0.82, -0.74)  # опускаем правую руку из крайней верхней точки
					elbow_r = Vector3(-0.55, 0.0, 0.0)  # присгибаем правый локоть после взмаха
					arm_l = Vector3(0.36, 0.0, 0.24)  # мягко опускаем левую руку
					leg_l.x = 0.18; leg_r.x = -0.24; knee_r.x = 0.34  # собираем стойку ног ближе к центру
			elif combo_step == 3:  # третий удар комбо A (круговое торнадо 360°)
				# Удар 3: взрывное горизонтальное вращение торнадо на 360 градусов
				var dp := _dmc_phase(t, 0.16, 0.62)  # растянутая фаза взрывного вращения 0.16..0.62
				var spin_angle: float = 0.0 if dp["phase"] == 0 else (TAU * dp["u"] if dp["phase"] == 1 else TAU)  # полный оборот на TAU (360°) за фазу удара
				body_rot.y = spin_angle - (0.35 * dp["u"] if dp["phase"] == 0 else 0.0)  # добавляем контр-скрутку на фазе замаха
				body_rot.x = 0.26 * sin(t * PI)  # динамичный наклон корпуса в середине вращения
				body_pos.y -= 0.06 * sin(t * PI)  # занижаем центр тяжести на пике вихря
				arm_r = Vector3(-1.32, -0.25, -0.92)  # широко отводим правую руку с саблей горизонтально
				elbow_r = Vector3(-0.14, 0.0, 0.0)  # держим локоть почти прямым для максимального радиуса
				arm_l = Vector3(-0.85, 0.0, 0.58)  # отводим левую руку для центробежного баланса
				elbow_l = Vector3(-0.52, 0.0, 0.0)  # сгибаем левый локоть ближе к корпусу
				leg_l.x = -0.28; knee_l.x = 0.46  # подгибаем левую ногу в низкой стойке вращения
				leg_r.x = 0.22; knee_r.x = 0.42  # подгибаем правую ногу для устойчивости на круге
			else:  # четвёртый удар комбо A (тяжёлый горизонтальный срез)
				# Удар 4: тяжёлый горизонтальный обезглавливающий удар на уровне головы (БЕЗ прыжка)
				var dp := _dmc_phase(t, 0.28, 0.48)  # выраженный тяжёлый замах (0.28) перед молниеносным срезом
				body_pos.y = 0.0  # жёстко прижимаем стойку к полу без прыжка
				if dp["phase"] == 0:  # фаза 0: глубокий отвод сабли назад-вправо
					var u: float = dp["u"]  # локальный прогресс фазы замаха
					body_rot = Vector3(0.08 * u, -1.18 * u, -0.10 * u)  # сильно скручиваем корпус вправо
					arm_r = Vector3(-1.58, lerpf(0.0, -0.95, u), -0.32 * u)  # отводим выпрямленную правую руку на уровне плеч
					elbow_r = Vector3(-0.32 * u, 0.0, 0.0)  # чуть подгибаем локоть перед выбросом
					arm_l = Vector3(-0.55 * u, 0.0, 0.30)  # выносим левую руку вперёд к линии прицела
				elif dp["phase"] == 1:  # фаза 1: широкий горизонтальный срез на уровне головы
					var u: float = dp["u"]  # локальный прогресс фазы удара
					body_rot = Vector3(0.24, lerpf(-1.18, 1.48, u), 0.08)  # перекручиваем корпус резко вперёд и влево
					arm_r = Vector3(-1.58, lerpf(-0.95, 1.24, u), 0.0)  # проводим саблю по широкой горизонтальной дуге
					elbow_r = Vector3(-0.04, 0.0, 0.0)  # почти полностью разгибаем правый локоть
					arm_l = Vector3(lerpf(-0.55, 0.65, u), 0.0, 0.28)  # резко отводим левую руку назад
					leg_l.x = -0.34; knee_l.x = 0.32  # широкий фронтальный выпад левой ногой
					leg_r.x = 0.34; knee_r.x = 0.20  # задняя опорная правая нога
				else:  # фаза 2: удержание крайней позы после среза
					var u: float = dp["u"]  # локальный прогресс фазы доведения
					body_rot = Vector3(lerpf(0.24, 0.12, u), lerpf(1.48, 1.12, u), 0.0)  # частично возвращаем корпус из крайнего скручивания
					arm_r = Vector3(-1.52, lerpf(1.24, 0.95, u), 0.08)  # чуть опускаем и возвращаем правую руку
					elbow_r = Vector3(-0.18, 0.0, 0.0)  # слегка расслабляем локоть
					arm_l = Vector3(0.45, 0.0, 0.24)  # удерживаем левую руку в равновесии
					leg_l.x = -0.26; knee_l.x = 0.26  # мягко сближаем левую ногу
					leg_r.x = 0.26; knee_r.x = 0.20  # мягко сближаем правую ногу

		State.STINGER:  # анимация выпада Stinger
			# Культовый горизонтальный торпедный выпад Stinger из DMC5
			var t: float = _state_progress()  # нормализованный прогресс выпада
			snap_mult = 42.0  # сверхрезкая скорость отклика суставов
			if t < 0.16:  # фаза сжатия перед стартом торпеды (0..16%)
				var u: float = t / 0.16  # локальный прогресс фазы сжатия
				body_pos.y -= 0.14 * u  # низкий присед перед выстрелом тела вперёд
				body_rot = Vector3(0.32 * u, -0.58 * u, 0.0)  # глубокий наклон и отвод правого плеча назад
				arm_r = Vector3(-1.35, -0.35 * u, -0.25)  # оттягиваем руку с саблей к рёбрам
				elbow_r = Vector3(-1.15 * u, 0.0, 0.0)  # сильно сгибаем локоть для заряженного укола
				arm_l = Vector3(0.55 * u, 0.0, 0.35)  # отбрасываем левую руку назад
				leg_l.x = -0.45 * u; knee_l.x = 0.72 * u  # сгибаем переднюю левую ногу как пружину
				leg_r.x = 0.38 * u; knee_r.x = 0.38 * u  # отставляем правую ногу для толчка
			elif t < 0.65:  # фаза полёта в выпаде (16%..65%)
				var u: float = _ease_out_cubic((t - 0.16) / 0.49)  # быстрый выход в финальную вытянутую позу
				body_pos.y -= 0.10  # удерживаем низкий аэродинамический силуэт
				body_rot = Vector3(0.42, lerpf(-0.58, 0.18, u), 0.0)  # сильный наклон вперёд, разворачиваем плечи вперёд
				arm_r = Vector3(-1.56, 0.04, -0.05)  # вытянутая строго вперёд рука-копьё для пробития
				elbow_r = Vector3(-0.04, 0.0, 0.0)  # практически прямой локоть на полном уколе
				arm_l = Vector3(0.85, 0.0, 0.28)  # левая рука отведена далеко назад для скорости
				leg_l.x = -0.58; knee_l.x = 0.38  # длинный выпад левой ногой вперёд
				leg_r.x = 0.62; knee_r.x = 0.16  # выпрямленная задняя правая нога
			else:  # фаза торможения и выхода (65%..100%)
				var u: float = _ease_out_cubic((t - 0.65) / 0.35)  # плавное затухание возврата в стойку
				body_pos.y = lerpf(-0.10, 0.0, u)  # поднимаем корпус из низкого выпада
				body_rot = Vector3(lerpf(0.42, 0.08, u), lerpf(0.18, 0.0, u), 0.0)  # выравниваем наклон и поворот торса
				arm_r = Vector3(lerpf(-1.56, -0.55, u), 0.0, -0.15)  # отводим правую руку от укола к себе
				elbow_r = Vector3(-0.25, 0.0, 0.0)  # слегка сгибаем правый локоть
				arm_l = Vector3(lerpf(0.85, 0.0, u), 0.0, 0.22)  # возвращаем левую руку к корпусу
				leg_l.x = lerpf(-0.58, -0.15, u); knee_l.x = 0.22  # подтягиваем левую ногу в нейтральную стойку
				leg_r.x = lerpf(0.62, 0.15, u); knee_r.x = 0.18  # подтягиваем правую ногу в нейтральную стойку

		State.HIGH_TIME:  # анимация подбрасывающего удара High Time
			# Драматичный восходящий апперкот-подбрасыватель High Time
			var t: float = _state_progress()  # нормализованный прогресс приёма
			snap_mult = 40.0  # быстрая отзывчивость суставов
			var dp := _dmc_phase(t, 0.22, 0.46)  # фазы: глубокий присед-замах (0.22), взмах вверх (0.46)
			if dp["phase"] == 0:  # фаза 0: опускание сабли к земле перед апперкотом
				var u: float = dp["u"]  # локальный прогресс замаха
				body_pos.y -= 0.18 * u  # низко приседаем для мощного импульса снизу
				body_rot = Vector3(0.28 * u, -0.45 * u, 0.10 * u)  # наклоняем и скручиваем корпус вправо
				arm_r = Vector3(lerpf(-0.4, 0.52, u), 0.25 * u, -0.25)  # опускаем правую руку с саблей ниже бедра
				elbow_r = Vector3(-0.45 * u, 0.0, 0.0)  # подгибаем локоть перед рывком вверх
				arm_l = Vector3(-0.65 * u, 0.0, 0.32)  # поднимаем левую руку в противофазе
				leg_l.x = -0.42 * u; knee_l.x = 0.78 * u  # глубоко сгибаем левое колено
				leg_r.x = 0.26 * u; knee_r.x = 0.62 * u  # глубоко сгибаем правое колено
			elif dp["phase"] == 1:  # фаза 1: взрывной вертикальный взмах в небо
				var u: float = dp["u"]  # локальный прогресс подъёма
				body_pos.y = lerpf(-0.18, 0.06, u)  # выстреливаем корпус вверх из приседа
				body_rot = Vector3(lerpf(0.28, -0.22, u), lerpf(-0.45, 0.42, u), 0.0)  # откидываем торс назад с доворотом плеч
				arm_r = Vector3(lerpf(0.52, -2.72, u), 0.0, -0.12)  # проносим правую руку по высокой вертикальной дуге в небо
				elbow_r = Vector3(-0.08, 0.0, 0.0)  # почти прямой локоть в апогее подбрасывания
				arm_l = Vector3(lerpf(-0.65, 0.45, u), 0.0, 0.32)  # резко опускаем левую руку для импульса
				leg_l.x = lerpf(-0.42, 0.18, u); knee_l.x = 0.22  # выпрямляем опорную левую ногу
				leg_r.x = lerpf(0.26, -0.34, u); knee_r.x = 0.48  # подтягиваем правое колено вверх в прыжке
			else:  # фаза 2: удержание клинка наверху после подброса
				var u: float = dp["u"]  # локальный прогресс доведения
				body_rot = Vector3(lerpf(-0.22, 0.04, u), lerpf(0.42, 0.18, u), 0.0)  # выравниваем корпус после запрокидывания
				arm_r = Vector3(lerpf(-2.72, -2.15, u), 0.0, -0.16)  # мягко приспускаем правую руку из зенита
				elbow_r = Vector3(-0.22, 0.0, 0.0)  # слегка сгибаем правый локоть
				arm_l = Vector3(0.22, 0.0, 0.24)  # стабилизируем левую руку у бедра

		State.MILLION_STAB:  # анимация пулемётной серии уколов Million Stab
			# Пулемётный шквал молниеносных прямых уколов
			snap_mult = 45.0  # максимальная резкость отслеживания вибраций руки
			var fl: float = sin(idle_time * 58.0)  # высокочастотная синусоида быстрых возвратно-поступательных уколов
			body_rot = Vector3(0.24, stab_side * 0.18, 0.0)  # наклон вперёд и чередующееся скручивание плеч
			body_pos.y -= 0.08  # низкая устойчивая стойка во время серии
			arm_r = Vector3(-1.54 + fl * 0.12, stab_side * 0.16, -0.06)  # стремительное чередование выпадов руки по углу и стороне
			elbow_r = Vector3(-0.06 - maxf(0.0, -fl) * 0.85, 0.0, 0.0)  # резкое сгибание/выпрямление локтя на каждом поршневом уколе
			arm_l = Vector3(0.35 - fl * 0.15, 0.0, 0.32)  # противофазные рывки левой руки для равновесия
			leg_l.x = -0.38; knee_l.x = 0.52  # широко расставленная передняя левая нога
			leg_r.x = 0.34; knee_r.x = 0.28  # упорная задняя правая нога

		State.AIR_RAVE:  # анимации 3 ударов воздушного комбо Air Rave
			# Чёткое трёхударное воздушное комбо в стиле DMC5
			var t: float = _state_progress()  # нормализованный прогресс удара в воздухе
			snap_mult = 40.0  # резкая отзывчивость суставов в воздухе
			var dp := _dmc_phase(t, 0.16, 0.48)  # быстрый замах (0.16) и взмах (0.48)
			var u: float = dp["u"]  # кривая прогресса текущей фазы
			leg_l.x = -0.32; knee_l.x = 0.72  # поджатое в воздухе левое колено
			leg_r.x = 0.28; knee_r.x = 0.58  # поджатое в воздухе правое колено
			if air_rave_step == 1:  # 1-й воздушный удар: диагональ вниз
				body_rot = Vector3(0.18, lerpf(-0.55, 0.65, u) if dp["phase"] > 0 else -0.55, 0.12)  # скрутка корпуса с небольшим креном в воздухе
				arm_r = Vector3(lerpf(-2.1, -0.4, u) if dp["phase"] > 0 else -2.1, lerpf(-0.5, 0.9, u), -0.6)  # рубящий взмах сверху вниз в полёте
				elbow_r = Vector3(-0.18, 0.0, 0.0)  # слегка согнутый локоть на первом ударе
			elif air_rave_step == 2:  # 2-й воздушный удар: обратный взмах вверх
				body_rot = Vector3(0.14, lerpf(0.65, -0.75, u) if dp["phase"] > 0 else 0.65, -0.14)  # обратная скрутка корпуса в воздухе
				arm_r = Vector3(lerpf(-0.5, -1.9, u) if dp["phase"] > 0 else -0.5, lerpf(0.9, -0.8, u), 0.55)  # взмах снизу вверх по диагонали
				elbow_r = Vector3(-0.22, 0.0, 0.0)  # слегка согнутый локоть на втором ударе
			else:  # 3-й воздушный удар: широкий горизонтальный финишёр
				body_rot = Vector3(0.32, lerpf(-0.4, 1.3, u), 0.0)  # сильный наклон и полный разворот торса
				arm_r = Vector3(-1.55, lerpf(-0.85, 1.25, u), 0.0)  # широкая горизонтальная дуга сабли
				elbow_r = Vector3(-0.08, 0.0, 0.0)  # выпрямленный локоть на финальном ударе
			arm_l = Vector3(-0.65, 0.0, 0.42)  # отведённая левая рука для баланса в невесомости

		State.HELM_BREAKER:  # анимация пикирующего удара Helm Breaker
			# Знаменитое вертикальное пикирующее сокрушение Helm Breaker
			snap_mult = 38.0  # высокая скорость фиксации пикирующей позы
			body_rot = Vector3(0.62, 0.0, 0.0)  # агрессивный наклон корпуса вниз
			arm_r = Vector3(-2.62, 0.0, -0.04)  # сабля высоко занесена над головой двумя руками
			elbow_r = Vector3(-0.12, 0.0, 0.0)  # почти прямая правая рука для вертикального раскола
			arm_l = Vector3(-1.35, 0.0, 0.36)  # левая рука поднята на помощь замаху
			leg_l.x = -0.42; knee_l.x = 0.78  # компактно поджатая левая нога
			leg_r.x = 0.32; knee_r.x = 0.62  # компактно поджатая правая нога

		State.SABRE_FINISHER:  # анимация добивания с броском клинка и пробитием головы
			var t: float = _state_progress()  # нормализованный прогресс добивания
			snap_mult = 30.0  # умеренно резкая интерполяция для кинематографичности
			if t < 0.28:  # фаза 0..28%: подброс сабли вверх
				var u: float = _ease_out_cubic(t / 0.28)  # плавный выход кривой подброса
				arm_r = Vector3(lerpf(-0.35, -1.15, u), 0.0, -0.22)  # вскидываем правую руку вверх, отправляя клинок в полёт
				elbow_r = Vector3(lerpf(-0.25, -0.45, u), 0.0, 0.0)  # присгибаем локоть при толчке клинка
				arm_l = Vector3(-0.32 * u, 0.0, 0.24)  # готовим левую руку к балансировке
				body_rot.x = -0.08 * u  # слегка отклоняем корпус назад, провожая клинок взглядом
			elif t < 0.56:  # фаза 28%..56%: слежение за вращающимся клинком и рывок
				var sp: float = (t - 0.28) / 0.28  # локальный прогресс середины анимации
				arm_r = Vector3(lerpf(-1.15, -1.35, sp), -0.18 * sp, -0.26)  # тянемся правой рукой вверх для ловли рукояти
				elbow_r = Vector3(lerpf(-0.45, -0.78, sp), 0.0, 0.0)  # сгибаем локоть в предвкушении перехвата
				arm_l = Vector3(-0.45, 0.0, 0.28)  # поднимаем левую руку в напряжённую стойку
				body_rot.x = lerpf(-0.08, 0.14, sp)  # наклоняем корпус вперёд навстречу врагу
				body_rot.y = -0.28 * sp  # закручиваем плечо перед выпадом
				leg_l.x = -0.26 * sp; knee_l.x = 0.38 * sp  # выходим в атакующий шаг левой ногой
				leg_r.x = 0.24 * sp; knee_r.x = 0.22 * sp  # подставляем правую ногу для рывка
			else:  # фаза 56%..100%: перехват и молниеносное пробитие головы
				var st: float = _ease_out_cubic((t - 0.56) / 0.44)  # резкая кривая раскручивания удара
				var punch: float = sin(minf(st * 1.5, 1.0) * PI * 0.5)  # импульс финального тычка в цель
				body_rot.x = 0.24 * punch  # подаём корпус вперёд на пике пробития
				body_rot.y = lerpf(-0.28, 0.22, st)  # раскручиваем плечи вслед за ударом
				arm_r = Vector3(-1.55, 0.02, -0.08)  # выпрямляем правую руку точно вперёд в голову врага
				elbow_r = Vector3(-0.06, 0.0, 0.0)  # полностью распрямляем локоть в момент прокола
				arm_l = Vector3(0.45 * punch, 0.0, 0.26)  # отбрасываем левую руку назад для жёсткого упора
				leg_l.x = -0.34 * punch; knee_l.x = 0.22  # передняя опорная левая нога
				leg_r.x = 0.38 * punch; knee_r.x = 0.16  # задняя толчковая правая нога

		State.TAUNT:  # анимация дерзкой насмешки (вращение сабли)
			var t: float = _state_progress()  # прогресс анимации насмешки
			var spin_w: float = sin(t * PI)  # плавный колоколообразный вес позы
			body_rot.y = 0.36 * spin_w  # лёгкий разворот корпуса в сторону зрителя
			body_rot.x = -0.08 * spin_w  # высокомерный наклон головы и груди назад
			arm_r = Vector3(-1.35, -0.45, -0.52)  # поднимаем правую руку перед собой для кручения клинка
			elbow_r = Vector3(-0.55 - sin(t * TAU * 2.0) * 0.25, 0.0, 0.0)  # покачиваем локтём дважды в такт вращения сабли
			arm_l = Vector3(-0.25, 0.2, 0.35)  # расслабленно держим левую руку на уровне пояса

		State.DASH:  # анимация скоростного рывка Trickster
			body_rot.x = 0.46  # сильный аэродинамический наклон вперёд
			body_pos.y -= 0.08  # слегка принижаем силуэт
			leg_l.x = -0.48; knee_l.x = 0.72  # выносим левое колено далеко вперёд
			leg_r.x = 0.42; knee_r.x = 0.42  # отставляем правую ногу назад
			arm_l.x = 0.65; elbow_l.x = -0.68  # резко отводим левую руку назад за спину
			arm_r.x = 0.65; elbow_r.x = -0.68  # резко отводим правую руку назад за спину

	var sp_body: float = minf(snap_mult * delta, 1.0)  # коэффициент сглаживания позиции и наклона тела
	var sp_limb: float = minf((snap_mult + 4.0) * delta, 1.0)  # коэффициент сглаживания углов рук и ног (чуть быстрее тела)
	visual_model.position = visual_model.position.lerp(body_pos, sp_body)  # плавно перемещаем модель к целевому смещению
	visual_model.rotation.x = lerp_angle(visual_model.rotation.x, body_rot.x, sp_body)  # плавно интерполируем наклон модели по X
	visual_model.rotation.y = lerp_angle(visual_model.rotation.y, body_rot.y, minf((snap_mult + 6.0) * delta, 1.0))  # плавно интерполируем разворот модели по Y (ещё чуть резче)
	visual_model.rotation.z = lerp_angle(visual_model.rotation.z, body_rot.z, sp_body)  # плавно интерполируем крен модели по Z

	if p_leg_l: p_leg_l.rotation = _lerp_v(p_leg_l.rotation, rest_leg_l + leg_l, sp_limb)  # применяем сглаженный поворот к левому бедру
	if p_knee_l: p_knee_l.rotation = _lerp_v(p_knee_l.rotation, rest_knee_l + knee_l, sp_limb)  # применяем сглаженный поворот к левому колену
	if p_leg_r: p_leg_r.rotation = _lerp_v(p_leg_r.rotation, rest_leg_r + leg_r, sp_limb)  # применяем сглаженный поворот к правому бедру
	if p_knee_r: p_knee_r.rotation = _lerp_v(p_knee_r.rotation, rest_knee_r + knee_r, sp_limb)  # применяем сглаженный поворот к правому колену
	if p_arm_l: p_arm_l.rotation = _lerp_v(p_arm_l.rotation, rest_arm_l + arm_l, sp_limb)  # применяем сглаженный поворот к левому плечу
	if p_elbow_l: p_elbow_l.rotation = _lerp_v(p_elbow_l.rotation, rest_elbow_l + elbow_l, sp_limb)  # применяем сглаженный поворот к левому локтю
	if p_arm_r: p_arm_r.rotation = _lerp_v(p_arm_r.rotation, rest_arm_r + arm_r, sp_limb)  # применяем сглаженный поворот к правому плечу
	if p_elbow_r: p_elbow_r.rotation = _lerp_v(p_elbow_r.rotation, rest_elbow_r + elbow_r, sp_limb)  # применяем сглаженный поворот к правому локтю

	# Тонкая подстройка положения сабли для отдельных приёмов DMC5
	if sabre_node and state not in [State.SABRE_FINISHER] and draw_mode == 0:  # не трогаем саблю в руке во время добивания и анимаций ножен
		if state in [State.STINGER, State.MILLION_STAB]:  # на уколах Stinger и Million Stab выдвигаем клинок остриём вперёд
			var thrust_z: float = 0.22 if state == State.STINGER else (0.12 + sin(idle_time * 58.0) * 0.18)  # вынос вперёд постоянный для Stinger и вибрирующий для Million Stab
			sabre_node.position = sabre_node.position.lerp(sabre_rest_pos + Vector3(0.0, 0.02, thrust_z), 30.0 * delta)  # плавно выдвигаем саблю по оси Z ладони
			sabre_node.rotation = _lerp_v(sabre_node.rotation, Vector3(-PI * 0.48, 0.0, 0.0), 30.0 * delta)  # наклоняем клинок почти горизонтально (-90°)
		elif state == State.TAUNT:  # во время насмешки эффектно крутим саблю в кисти
			sabre_node.rotation.x += delta * 18.0  # непрерывное быстрое вращение сабли по оси X
		else:  # в остальных состояниях возвращаем обычный хват
			sabre_node.position = sabre_node.position.lerp(sabre_rest_pos, 18.0 * delta)  # возвращаем саблю в исходную позицию в руке
			sabre_node.rotation = _lerp_v(sabre_node.rotation, sabre_rest_rot, 18.0 * delta)  # возвращаем саблю в исходный угол хвата

	# Чистое вращение сабли в воздухе в мировом пространстве во время добивания
	if state == State.SABRE_FINISHER and draw_blade_mesh and sabre_node:  # управляем отдельным клинком в воздухе на анимации добивания
		var pf: float = _state_progress()  # прогресс добивания (0..1)
		var fwd_w: Vector3 = _get_mesh_forward()  # вектор взгляда персонажа в мировом пространстве
		var right_w: Vector3 = fwd_w.cross(Vector3.UP).normalized()  # правый горизонтальный вектор относительно взгляда
		if pf < 0.56:  # до 56% клинок подброшен и вращается в воздухе
			sabre_node.visible = false  # прячем саблю в руке, пока она летит
			draw_blade_mesh.visible = true  # показываем отдельный прокси-клинок
			var arc_h: float = sin((pf / 0.56) * PI) * 1.05  # параболическая высота дуги подброса до 1.05 м
			var spin_pos: Vector3 = global_position + Vector3(0.0, 1.55 + arc_h, 0.0) + fwd_w * 0.62 - right_w * 0.32  # мировая позиция летящего клинка перед правым плечом
			var spin_basis := Basis(Vector3.UP, mesh_root.rotation.y) * Basis(Vector3.RIGHT, pf * TAU * 4.0)  # базис вращения: 4 полных оборота вокруг оси X
			draw_blade_mesh.global_transform = Transform3D(spin_basis.orthonormalized(), spin_pos)  # устанавливаем ортонормированную мировую трансформацию клинку
		else:  # после 56% игрок ловит саблю и вонзает в голову
			draw_blade_mesh.visible = false  # прячем временный летающий клинок
			sabre_node.visible = true  # возвращаем видимость сабли в руке
			sabre_node.position = sabre_rest_pos + Vector3(0.0, 0.04, 0.14)  # слегка выдвигаем саблю вперёд для прокола
			sabre_node.rotation = Vector3(-PI * 0.48, 0.0, 0.0)  # направляем остриё строго горизонтально в цель

	# Прокси-анимация скольжения сабли при выхватывании и вложении в ножны
	if draw_blade_mesh and draw_mode != 0 and scabbard_node and sabre_node:  # интерполяция прокси-клинка вдоль оси ножен в руку
		var p_s: float = clampf(1.0 - (draw_anim_timer / maxf(draw_anim_duration, 0.01)), 0.0, 1.0)  # нормализованный прогресс скольжения сабли (0..1)
		var w_s: float = _ease_out_cubic(p_s) if draw_mode == 1 else (1.0 - _ease_out_cubic(p_s))  # плавная кривая движения вперёд при выхватывании или назад при вложении
		var scab_gt: Transform3D = scabbard_node.global_transform  # мировая трансформация ножен на поясе
		var scab_axis: Vector3 = scab_gt.basis.y.normalized()  # направляющая ось длины ножен
		var t_in := Transform3D(scab_gt.basis, scab_gt.origin - scab_axis * 0.62)  # точка полностью убранного клинка внутри ножен
		var t_mouth := Transform3D(scab_gt.basis, scab_gt.origin + scab_axis * 0.24)  # точка выхода клинка из устья ножен
		var t_hand: Transform3D = sabre_node.global_transform  # целевая мировая трансформация сабли в руке
		if w_s < 0.55:  # первые 55% клинок прямолинейно скользит вдоль ножен
			draw_blade_mesh.global_transform = t_in.interpolate_with(t_mouth, w_s / 0.55)  # интерполируем движение изнутри до устья
		else:  # последние 45% клинок переносится от устья к кисти руки
			draw_blade_mesh.global_transform = t_mouth.interpolate_with(t_hand, (w_s - 0.55) / 0.45)  # интерполируем переход от устья прямо в хват руки

	# Наводим ствол автомата АК ТОЧНО в точку прицеливания камеры
	if current_weapon == Weapon.AK and ak_node and camera_3d:  # прицельное доведение модели АК на луч камеры
		var aim_target: Vector3 = _get_aim_world_point()  # находим мировую точку под перекрестием камеры
		var barrel_dir: Vector3 = (aim_target - ak_node.global_position).normalized()  # вектор направления от ствола АК к точке прицела
		if barrel_dir.length_squared() > 0.001:  # защищаемся от вырожденного нулевого вектора
			var x_axis: Vector3 = Vector3.UP.cross(barrel_dir).normalized()  # строим перпендикулярную ось X через векторное произведение с верхом
			if x_axis.length_squared() < 0.001:  # резервная ось X при прицеливании строго вверх или вниз
				x_axis = Vector3.RIGHT  # подставляем глобальный вектор вправо
			var z_axis: Vector3 = x_axis.cross(barrel_dir).normalized()  # строим ортогональную ось Z правого базиса
			var aim_basis := Basis(x_axis, barrel_dir, z_axis).orthonormalized()  # собираем базис, где локальная ось +Y ствола смотрит в цель
			var recoil_basis := Basis(Vector3.RIGHT, recoil_amount * 0.14)  # добавляем поворот подброса от текущей отдачи
			ak_node.global_basis = (aim_basis * recoil_basis).orthonormalized()  # назначаем итоговую мировую ориентацию узлу АК
			if ak_muzzle:  # если маркер дула существует — ставим его точно на кончик
				ak_muzzle.global_position = ak_node.global_position + barrel_dir * 0.56  # смещаем маркер на 0.56 м вдоль нового вектора ствола


func _get_aim_world_point() -> Vector3:  # вычисление мировой точки пересечения луча прицела камеры
	if not camera_3d:  # резервная точка впереди игрока, если камера не назначена
		return global_position + _get_mesh_forward() * 20.0 + Vector3.UP * 1.3  # возвращаем точку в 20 м перед персонажем на уровне груди
	var cam_o: Vector3 = camera_3d.global_position  # начальная точка луча — позиция камеры
	var cam_d: Vector3 = -camera_3d.global_basis.z.normalized()  # направление луча — вперёд по оси взгляда камеры
	var end_p: Vector3 = cam_o + cam_d * ak_range  # максимальная конечная точка луча на дистанции ak_range
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state  # получаем доступ к состоянию физического мира 3D
	var q := PhysicsRayQueryParameters3D.create(cam_o, end_p)  # создаём параметры луча из камеры в дальнюю точку
	q.collision_mask = 1 | 4  # проверяем коллизии только с окружением (1) и врагами (4)
	q.exclude = [get_rid()]  # исключаем коллайдер самого игрока из пересечений
	var hit: Dictionary = space_state.intersect_ray(q)  # выполняем трассировку луча в физическом пространстве
	if not hit.is_empty():  # если луч попал в стену или врага
		return hit["position"]  # возвращаем точную мировую точку попадания
	return end_p  # иначе возвращаем конечную точку максимальной дальности


func _consume_buffer(action: String) -> bool:  # проверяет и забирает буферизованное действие ввода
	if buffer_action == action and buffer_timer > 0.0:  # если нужное действие в буфере и срок ещё не истёк
		buffer_action = ""  # очищаем буферизованное действие
		buffer_timer = 0.0  # сбрасываем таймер буфера
		return true  # подтверждаем успешное потребление команды
	return false  # возвращаем false, если команда не активна


func _is_forward_command(input_dir: Vector2, move_dir: Vector3) -> bool:  # определяет, считается ли ввод движением вперёд к цели
	# Классическое правило DMC: движение вперёд к цели -> STINGER, назад/нейтрально -> HIGH TIME
	if input_dir.y < -0.35:  # отклонение стика/клавиши W вперёд (input_dir.y < -0.35)
		return true  # подтверждаем команду вперёд (Stinger)
	if input_dir.y > 0.35:  # отклонение назад (S) всегда отменяет команду вперёд
		return false  # возвращаем false (High Time)
	if locked_target and is_instance_valid(locked_target) and move_dir.length_squared() > 0.05:  # если есть Lock-On и игрок движется
		var to_t: Vector3 = locked_target.global_position - global_position  # вычисляем горизонтальный вектор от игрока к цели
		to_t.y = 0.0  # обнуляем высоту вектора
		if to_t.length_squared() > 0.01:  # проверяем, что цель не строго на одной вертикали с нами
			return move_dir.dot(to_t.normalized()) > 0.35  # считаем вперёд, если движение сонаправлено к цели (dot > 0.35)
	return false  # по умолчанию возвращаем false (High Time)


func _find_enemy_step_target() -> Node3D:  # ищет ближайшего живого врага для отпрыжки Enemy Step
	for e in get_tree().get_nodes_in_group("enemies"):  # перебираем всех врагов из группы enemies
		if e is Node3D and is_instance_valid(e) and not ("is_dead" in e and e.is_dead):  # фильтруем валидные живые узлы Node3D
			var d: float = global_position.distance_to(e.global_position)  # измеряем расстояние до врага
			if d < 2.8:  # если враг ближе 2.8 м — можно оттолкнуться
				return e  # возвращаем найденного врага для Enemy Step
	return null  # если врагов поблизости нет — возвращаем null


func _perform_enemy_step(enemy: Node3D) -> void:  # выполняет отпрыжку Enemy Step с полным сбросом воздушного комбо
	_set_sabre_active(false)  # выключаем хитбокс сабли
	combo_queued = false  # сбрасываем очередь атак
	buffer_action = ""  # очищаем буфер ввода
	air_rave_step = 0  # сбрасываем счётчик ударов Air Rave
	air_rave_used = false  # разрешаем повторно использовать Air Rave
	has_air_stepped = true  # отмечаем, что отпрыжка была выполнена
	state = State.LOCOMOTION  # возвращаем игрока в состояние полёта/движения
	velocity.y = jump_velocity * 0.96  # подбрасываем игрока вверх почти на полную высоту прыжка
	if enemy.has_method("juggle_bump"):  # если у врага есть метод подброса для жонглирования
		enemy.juggle_bump(4.2)  # слегка подбрасываем врага, удерживая его в воздухе
	impact_burst.emit(global_position + Vector3(0.0, 0.25, 0.0), Color(0.32, 1.0, 0.72), 8)  # пускаем изумрудную вспышку отталкивания под ногами
	_add_style_points(34.0, "enemy_step", "ENEMY STEP", false)  # начисляем очки стиля за техничный Enemy Step
	camera_shake.emit(0.10)  # добавляем лёгкую тряску камеры
	fov_kick.emit(3.5)  # добавляем короткий импульс FOV


func _lerp_v(a: Vector3, b: Vector3, w: float) -> Vector3:  # покомпонентная угловая интерполяция вектора углов Эйлера
	return Vector3(lerp_angle(a.x, b.x, w), lerp_angle(a.y, b.y, w), lerp_angle(a.z, b.z, w))  # используем lerp_angle по осям X, Y, Z во избежание скачков через 180°


func _ease_out_cubic(t: float) -> float:  # функция плавности ease-out cubic (быстрый старт, мягкий стоп)
	var inv: float = 1.0 - clampf(t, 0.0, 1.0)  # вычисляем остаток до единицы с ограничением [0..1]
	return 1.0 - inv * inv * inv  # возвращаем кубическое замедление 1 - (1 - t)^3


func _update_timers(delta: float) -> void:  # уменьшение всех вспомогательных боевых таймеров
	if state_timer > 0.0: state_timer -= delta  # тикаем таймер длительности текущего состояния
	if dash_cd_timer > 0.0: dash_cd_timer -= delta  # тикаем таймер перезарядки рывка
	if fire_cd_timer > 0.0: fire_cd_timer -= delta  # тикаем таймер скорострельности АК
	if buffer_timer > 0.0:  # если активен буфер ввода
		buffer_timer -= delta  # уменьшаем оставшееся время буфера
		if buffer_timer <= 0.0:  # когда буфер просрочен
			buffer_action = ""  # очищаем сохранённую команду
	if combo_reset_timer > 0.0:  # если активно окно сохранения шага комбо
		combo_reset_timer -= delta  # уменьшаем оставшееся время окна комбо
		if combo_reset_timer <= 0.0 and state == State.LOCOMOTION:  # при истечении окна в состоянии движения
			combo_step = 0  # сбрасываем комбо на первый удар


func _update_style_decay(delta: float) -> void:  # непрерывное убывание шкалы стиля и счётчика ударов
	if style_score <= 0.0:  # если очков стиля нет — делать нечего
		return  # выходим без обновлений
	var tier: int = clampi(int(style_score / 100.0), 0, STYLE_RANKS.size() - 1)  # определяем текущий индекс ранга (0..6)
	var drain_rate: float = 10.0 + float(tier) * 6.5  # скорость спада растёт с рангом (D=10 .. SSS=49 ед/с)
	style_score = maxf(style_score - drain_rate * delta, 0.0)  # уменьшаем очки стиля не ниже нуля
	if combo_decay_timer > 0.0:  # отсчитываем время до сброса счётчика попаданий комбо
		combo_decay_timer -= delta  # уменьшаем таймер жизни серии попаданий
		if combo_decay_timer <= 0.0:  # если серия давно не пополнялась
			combo_count = 0  # обнуляем счётчик ударов комбо
	if style_score <= 0.0:  # если стиль полностью упал до нуля
		last_style_tier = -1  # сбрасываем индекс предыдущего ранга
		combo_count = 0  # обнуляем счётчик комбо
		last_move_label = ""  # очищаем название последнего приёма
		combo_changed.emit(0, "")  # скрываем счётчик комбо в HUD
		style_changed.emit("", "", 0.0, "", 0, false)  # скрываем виджет ранга стиля в HUD
	else:  # пока стиль больше нуля
		_emit_style(false)  # обновляем прогресс шкалы стиля в HUD


func _add_style_points(base_pts: float, move_id: String, move_label: String, count_hit: bool = true) -> void:  # начисление очков стиля с учётом разнообразия (свежести) приёмов
	if count_hit:  # если действие считается попаданием в серию
		combo_count += 1  # увеличиваем счётчик ударов комбо
		combo_decay_timer = 4.2  # продлеваем жизнь серии ударов на 4.2 с
	# Множитель свежести и разнообразия приёмов в стиле DMC5
	var repeats: int = 0  # считаем, сколько раз приём повторялся в последних 5 действиях
	for m in recent_moves:  # перебираем кольцевую историю последних приёмов
		if m == move_id:  # если идентификатор приёма совпал
			repeats += 1  # увеличиваем счётчик повторов
	var mult: float = 1.25 if repeats == 0 else (0.58 if repeats == 1 else (0.28 if repeats == 2 else 0.14))  # множитель свежести: 1.25 за новый, затем 0.58, 0.28 и 0.14 за спам
	recent_moves.push_front(move_id)  # записываем новый приём в начало истории
	if recent_moves.size() > 5:  # ограничиваем глубину истории 5 последними действиями
		recent_moves.pop_back()  # удаляем самый старый приём из хвоста

	var old_tier: int = last_style_tier  # запоминаем предыдущий ранг для отслеживания повышения
	style_score = clampf(style_score + base_pts * mult, 0.0, 699.0)  # прибавляем очки с множителем свежести (потолок 699)
	var new_tier: int = clampi(int(style_score / 100.0), 0, STYLE_RANKS.size() - 1)  # вычисляем новый индекс ранга (0..6)
	var ranked_up: bool = (new_tier > old_tier and old_tier >= 0) or (old_tier < 0 and new_tier >= 0)  # определяем, произошёл ли рост ранга или появление первого D
	last_style_tier = new_tier  # обновляем текущий запомненный ранг
	if move_label != "":  # обновляем текстовую метку приёма, если передана непустая строка
		last_move_label = move_label  # запоминаем новое название приёма для HUD
	combo_changed.emit(combo_count, STYLE_RANKS[new_tier])  # обновляем счётчик попаданий и букву ранга
	_emit_style(ranked_up)  # отправляем обновлённые данные стиля и флаг повышения ранга


func _emit_style(is_rank_up: bool) -> void:  # отправка состояния шкалы стиля в интерфейс
	if style_score <= 0.0:  # не отправляем пустой стиль
		return  # выходим досрочно
	var tier: int = clampi(int(style_score / 100.0), 0, STYLE_RANKS.size() - 1)  # определяем индекс ранга по сотням очков
	var prog: float = fmod(style_score, 100.0) / 100.0  # вычисляем заполнение полоски внутри текущего ранга (0..1)
	if tier == STYLE_RANKS.size() - 1 and style_score >= 695.0:  # на максимуме SSS фиксируем полную полоску
		prog = 1.0  # задаём прогресс 100%
	style_changed.emit(STYLE_RANKS[tier], STYLE_TITLES[tier], prog, last_move_label, combo_count, is_rank_up)  # генерируем сигнал с рангом, титулом, прогрессом и меткой приёма


func _has_low_ceiling() -> bool:  # проверяет наличие низкого потолка над головой при приседе
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state  # получаем физический мир сцены
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 1.92, 0))  # луч вверх от пояса (0.9 м) до уровня головы стоя (1.92 м)
	q.collision_mask = 1  # проверяем столкновение только со слоем окружения (1)
	q.exclude = [get_rid()]  # исключаем коллайдер самого игрока
	return not space_state.intersect_ray(q).is_empty()  # возвращаем true, если над головой есть препятствие


func _update_crouch_collider(delta: float) -> void:  # плавное изменение высоты капсулы коллайдера при приседе
	crouch_blend = move_toward(crouch_blend, 1.0 if is_crouching else 0.0, 9.0 * delta)  # интерполируем долю приседа (0=стоя, 1=присед)
	if body_cap and body_col_node:  # если капсула и её узел найдены
		body_cap.height = lerpf(1.8, 1.12, crouch_blend)  # меняем высоту капсулы с 1.8 м стоя до 1.12 м в приседе
		body_col_node.position.y = body_cap.height * 0.5  # опускаем центр капсулы на половину высоты, чтобы ноги оставались на полу


func _get_camera_relative_dir(input_dir: Vector2) -> Vector3:  # переводит 2D-ввод движения в горизонтальный вектор относительно камеры
	if input_dir.length_squared() < 0.001:  # при почти нулевом вводе возвращаем нулевой вектор
		return Vector3.ZERO  # возвращаем Vector3.ZERO
	var basis_ref: Basis = camera_pivot.global_basis if camera_pivot else global_basis  # берём ориентацию камеры (или самого персонажа при отсутствии камеры)
	var forward: Vector3 = -basis_ref.z  # вектор вперёд камеры (-Z)
	var right: Vector3 = basis_ref.x  # вектор вправо камеры (+X)
	forward.y = 0.0  # проецируем вектор вперёд на плоскость земли
	right.y = 0.0  # проецируем вектор вправо на плоскость земли
	return (forward.normalized() * -input_dir.y + right.normalized() * input_dir.x).normalized()  # комбинируем оси ввода и нормализуем итоговое направление


func _get_best_attack_dir(move_dir: Vector3) -> Vector3:  # выбирает лучшее направление для старта атаки (Lock-On / ввод / доводка / камера)
	if locked_target and is_instance_valid(locked_target):  # высший приоритет у захваченной цели Lock-On
		var to_t: Vector3 = locked_target.global_position - global_position  # горизонтальный вектор на захваченного врага
		to_t.y = 0.0  # обнуляем вертикальную составляющую
		if to_t.length_squared() > 0.01:  # проверяем достаточную длину вектора
			return to_t.normalized()  # направляем удар строго на цель Lock-On
	if move_dir.length_squared() > 0.001:  # второй приоритет — явное направление клавиш движения
		return move_dir  # бьём туда, куда жмёт игрок
	# Мягкая доводка атаки на ближайшего врага в радиусе 4.5 м
	var best: Node3D = _find_finisher_target(4.5)  # третий приоритет — автонаведение на ближайшего врага до 4.5 м
	if best:  # если близкий враг найден
		var to_b: Vector3 = best.global_position - global_position  # вычисляем вектор к ближайшему врагу
		to_b.y = 0.0  # обнуляем разницу по высоте
		if to_b.length_squared() > 0.01:  # проверяем, что вектор не нулевой
			return to_b.normalized()  # слегка доворачиваем атаку к этому врагу
	return _get_camera_forward_flat()  # иначе атакуем строго по горизонтальному направлению камеры


func _process_locomotion(move_dir: Vector3, delta: float) -> void:  # расчёт скорости и поворота в состоянии LOCOMOTION
	var spd: float = 2.6 if is_crouching else (ak_move_speed if current_weapon == Weapon.AK else (run_speed if is_sprinting else walk_speed))  # выбираем скорость: присед (2.6), АК, спринт или обычная ходьба
	if move_dir.length_squared() > 0.001:  # если есть направление ввода — движемся с целевой скоростью
		velocity.x = move_dir.x * spd  # задаём целевую скорость по X
		velocity.z = move_dir.z * spd  # задаём целевую скорость по Z
	else:  # без ввода плавно останавливаемся
		velocity.x = move_toward(velocity.x, 0.0, spd * 10.0 * delta)  # тормозим скорость по X к нулю
		velocity.z = move_toward(velocity.z, 0.0, spd * 10.0 * delta)  # тормозим скорость по Z к нулю

	if current_weapon == Weapon.AK:  # с автоматом АК персонаж всегда смотрит по камере (стрейф)
		_rotate_mesh_toward(_get_camera_forward_flat(), delta)  # плавно поворачиваем модель по взгляду камеры
	elif locked_target and is_instance_valid(locked_target) and not is_sprinting:  # с Lock-On (вне спринта) стрейфимся лицом к цели
		var to_t: Vector3 = locked_target.global_position - global_position  # горизонтальный вектор до захваченной цели
		to_t.y = 0.0  # обнуляем вертикальную составляющую
		if to_t.length_squared() > 0.01:  # если дистанция по горизонтали не нулевая
			_rotate_mesh_toward(to_t.normalized(), delta)  # плавно разворачиваем персонажа лицом к цели
	elif move_dir.length_squared() > 0.001:  # в обычном режиме поворачиваемся по направлению движения
		_rotate_mesh_toward(move_dir, delta)  # плавно поворачиваем модель по ходу бега


func _rotate_mesh_toward(dir: Vector3, delta: float) -> void:  # плавный поворот корневого узла модели по оси Y
	if not mesh_root or dir.length_squared() < 0.001:  # выходим, если узла модели нет или вектор нулевой
		return  # прерываем поворот
	mesh_root.rotation.y = lerp_angle(mesh_root.rotation.y, atan2(dir.x, dir.z), rotation_speed * delta)  # интерполируем текущий угол Y к atan2(dir.x, dir.z)


func _face_dir_instant(dir: Vector3) -> void:  # мгновенный разворот модели в указанном направлении
	if mesh_root and dir.length_squared() > 0.001:  # проверяем наличие узла модели и длину направления
		mesh_root.rotation.y = atan2(dir.x, dir.z)  # задаём угол поворота Y напрямую без сглаживания


func _start_light_attack(move_dir: Vector3) -> void:  # запуск очередного удара наземного комбо A
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия вне боя
	can_branch_million_stab = false  # закрываем окно ответвления Million Stab
	_instant_unsheathe()  # мгновенно обнажаем саблю без ожидания ножен
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем лучшее направление удара с доводкой
	_face_dir_instant(dir)  # мгновенно разворачиваемся к цели удара
	combo_step = mini(combo_step + 1, light_damages.size())  # продвигаем шаг комбо (1..4)
	combo_queued = false  # снимаем флаг поставленной очереди
	combo_reset_timer = 0.0  # сбрасываем таймер потери комбо
	hit_targets.clear()  # очищаем список целей для нового удара

	state = State.ATTACK_LIGHT  # переключаем состояние в ATTACK_LIGHT
	state_duration = 0.36 if combo_step <= 2 else (0.44 if combo_step == 3 else 0.52)  # задаём длительность: удары 1-2 быстрые, 3 длиннее, 4 самый весомый
	state_timer = state_duration  # запускаем таймер состояния атаки
	var lunge: float = attack_lunge_speed * (1.35 if combo_step == 4 else (1.15 if combo_step == 3 else 0.95))  # рассчитываем силу шага-выпада для данного удара
	velocity.x = dir.x * lunge  # придаём стартовый импульс выпада по X
	velocity.z = dir.z * lunge  # придаём стартовый импульс выпада по Z
	slash_started.emit(combo_step, combo_step == 4)  # сигнализируем о начале взмаха (тяжёлый на 4-м ударе)
	slash_styled.emit("light_%d" % combo_step)  # отправляем идентификатор удара для шлейфов и звуков
	camera_shake.emit(0.07 if combo_step < 3 else 0.16)  # добавляем лёгкую тряску на ударах 1-2 и сильную на 3-4


func _start_stinger(move_dir: Vector3) -> void:  # запуск пронзающего выпада Stinger
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	can_branch_million_stab = false  # закрываем ветку Million Stab
	_instant_unsheathe()  # мгновенно достаём саблю
	stinger_dir = _get_best_attack_dir(move_dir)  # фиксируем направление скоростного выпада
	_face_dir_instant(stinger_dir)  # мгновенно разворачиваемся в сторону выпада
	combo_queued = false  # сбрасываем очередь атак
	hit_targets.clear()  # очищаем список поражённых врагов
	state = State.STINGER  # переключаем состояние в STINGER
	state_duration = 0.48  # задаём длительность выпада 0.48 с
	state_timer = state_duration  # запускаем таймер состояния
	slash_styled.emit("stinger")  # запускаем стилизованные эффекты Stinger
	fov_kick.emit(6.5)  # сильный импульс FOV (6.5) для ощущения скорости
	camera_shake.emit(0.18)  # добавляем заметную тряску камеры


func _start_high_time(move_dir: Vector3) -> void:  # запуск подбрасывающего удара High Time
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	can_branch_million_stab = false  # закрываем ветку Million Stab
	_instant_unsheathe()  # мгновенно достаём саблю
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем лучшее направление удара
	_face_dir_instant(dir)  # мгновенно разворачиваемся к цели
	combo_queued = false  # сбрасываем очередь атак
	hit_targets.clear()  # очищаем список поражённых врагов
	high_time_hit_done = false  # сбрасываем флаг выполненного подброса
	high_time_chasing = false  # сбрасываем флаг погони в воздухе
	state = State.HIGH_TIME  # переключаем состояние в HIGH_TIME
	state_duration = 0.48  # задаём длительность удара 0.48 с
	state_timer = state_duration  # запускаем таймер состояния
	velocity.x = dir.x * 4.2  # небольшой шаг вперёд по X
	velocity.z = dir.z * 4.2  # небольшой шаг вперёд по Z
	slash_styled.emit("high_time")  # запускаем эффекты High Time
	camera_shake.emit(0.22)  # добавляем сильную тряску камеры


func _start_million_stab(move_dir: Vector3) -> void:  # запуск пулемётной серии уколов Million Stab
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	can_branch_million_stab = false  # закрываем окно ветвления
	_instant_unsheathe()  # мгновенно достаём саблю
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем направление серии уколов
	_face_dir_instant(dir)  # мгновенно поворачиваемся к цели
	hit_targets.clear()  # очищаем список поражённых врагов
	stab_ticks = 0  # обнуляем счётчик выполненных уколов
	stab_max_ticks = 6  # задаём стартовый минимум 6 уколов (до 10 при спаме ЛКМ)
	stab_tick_timer = 0.0  # первый укол срабатывает немедленно
	state = State.MILLION_STAB  # переключаем состояние в MILLION_STAB
	state_duration = 0.72  # задаём базовую длительность серии 0.72 с
	state_timer = state_duration  # запускаем таймер состояния
	slash_styled.emit("million_stab")  # отправляем стиль-эффект Million Stab
	fov_kick.emit(3.0)  # лёгкий импульс FOV при старте серии


func _start_air_rave(move_dir: Vector3) -> void:  # запуск очередного шага воздушного комбо Air Rave
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	_instant_unsheathe()  # мгновенно достаём саблю
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем направление удара в воздухе
	_face_dir_instant(dir)  # мгновенно разворачиваемся к воздушной цели
	air_rave_step = mini(air_rave_step + 1, 3)  # продвигаем шаг Air Rave (1..3)
	air_rave_used = true  # помечаем, что Air Rave использован в этом прыжке
	hit_targets.clear()  # очищаем список поражённых целей
	state = State.AIR_RAVE  # переключаем состояние в AIR_RAVE
	state_duration = 0.30  # задаём короткую длительность удара 0.30 с
	state_timer = state_duration  # запускаем таймер состояния
	velocity.y = maxf(velocity.y, 3.6)  # поддерживаем минимальную высоту — зависание в воздухе как в DMC5
	velocity.x = dir.x * 2.8  # мягкое смещение к цели по X
	velocity.z = dir.z * 2.8  # мягкое смещение к цели по Z
	slash_styled.emit("air_rave_%d" % air_rave_step)  # отправляем эффект нужного шага Air Rave
	camera_shake.emit(0.10)  # добавляем лёгкую тряску камеры


func _start_helm_breaker(move_dir: Vector3) -> void:  # запуск пикирующего удара вниз Helm Breaker
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	_instant_unsheathe()  # мгновенно достаём саблю
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем направление падения
	_face_dir_instant(dir)  # мгновенно разворачиваемся к цели
	hit_targets.clear()  # очищаем список поражённых врагов
	helm_slam_landed = false  # сбрасываем флаг касания земли
	state = State.HELM_BREAKER  # переключаем состояние в HELM_BREAKER
	velocity.x = dir.x * 5.0  # небольшой горизонтальный довод по X
	velocity.z = dir.z * 5.0  # небольшой горизонтальный довод по Z
	velocity.y = -24.0  # резко бросаем персонажа вниз со скоростью -24 м/с
	slash_styled.emit("helm_breaker")  # запускаем эффект пикирующего следа Helm Breaker
	fov_kick.emit(5.0)  # импульс FOV (5.0) для чувства скорости падения


func _finish_helm_breaker() -> void:  # обработка ударного приземления Helm Breaker
	_set_sabre_active(false)  # выключаем хитбокс сабли
	state = State.LOCOMOTION  # возвращаем игрока в обычное движение
	combo_step = 0  # сбрасываем шаг наземного комбо
	impact_burst.emit(global_position + Vector3(0.0, 0.12, 0.0), Color(1.0, 0.48, 0.18), 16)  # создаём огненную ударную волну искр у ног
	slash_styled.emit("helm_breaker_impact")  # запускаем эффект удара о землю
	camera_shake.emit(0.45)  # мощная тряска камеры (0.45) от удара
	hitstop_timer = 0.07  # краткая заморозка кадра (0.07 с) для веса удара


func _start_taunt() -> void:  # запуск насмешки (провокации)
	combat_calm_timer = 0.0  # сбрасываем таймер спокойствия
	_instant_unsheathe()  # мгновенно достаём саблю для вращения
	taunt_reward_given = false  # сбрасываем флаг выданной награды
	state = State.TAUNT  # переключаем состояние в TAUNT
	state_duration = 0.78  # задаём длительность насмешки 0.78 с
	state_timer = state_duration  # запускаем таймер состояния
	velocity.x = 0.0  # полностью останавливаем движение по X
	velocity.z = 0.0  # полностью останавливаем движение по Z


func _find_finisher_target(max_dist: float = 7.0) -> Node3D:  # поиск ближайшего живого врага в заданной дистанции
	var best: Node3D = null  # лучший найденный кандидат
	var best_d: float = max_dist  # текущая минимальная найденная дистанция
	for e in get_tree().get_nodes_in_group("enemies"):  # перебираем всех врагов из группы enemies
		if e is Node3D and is_instance_valid(e) and not ("is_dead" in e and e.is_dead):  # фильтруем валидные живые узлы Node3D
			var d: float = global_position.distance_to(e.global_position)  # считаем дистанцию до врага
			if d < best_d:  # если этот враг ближе текущего лучшего
				best_d = d  # обновляем минимальную дистанцию
				best = e  # запоминаем нового ближайшего врага
	return best  # возвращаем найденного врага (или null)


func _execute_head_impale(enemy: Node3D) -> void:  # нанесение сокрушительного удара казни в голову
	if not enemy or not is_instance_valid(enemy):  # защищаемся от исчезнувшей или удалённой цели
		return  # выходим без действий
	var head_pos: Vector3 = enemy.global_position + Vector3(0.0, 1.72, 0.0)  # вычисляем мировую позицию головы врага (+1.72 м)
	head_impaled.emit(head_pos)  # отправляем сигнал эффекта пробития головы
	_apply_damage(enemy, 120.0, "sabre_finisher", "КАЗНЬ!", 75.0)  # наносим 120 урона с ранговой наградой 75 очков стиля
	hitstop_timer = 0.15  # продолжительный hitstop (0.15 с) для максимального импакта
	camera_shake.emit(0.50)  # мощная тряска камеры (0.50)
	fov_kick.emit(8.0)  # сильный импульс угла обзора FOV (8.0)


func _start_sabre_finisher(move_dir: Vector3) -> void:  # запуск кинематографического добивания на 5-м ударе комбо A
	finisher_target = _find_finisher_target(7.5)  # ищем цель для добивания в радиусе 7.5 м
	finisher_impale_done = false  # сбрасываем флаг выполненного пробития
	var dir: Vector3 = _get_best_attack_dir(move_dir)  # выбираем резервное направление, если цели нет
	if finisher_target:  # если цель найдена — ориентируемся прямо на неё
		var to_e: Vector3 = finisher_target.global_position - global_position  # вычисляем вектор к цели добивания
		to_e.y = 0.0  # обнуляем разницу по высоте
		if to_e.length_squared() > 0.001:  # проверяем, что цель не строго на одной линии
			dir = to_e.normalized()  # нормализуем вектор направления на цель
	_face_dir_instant(dir)  # мгновенно поворачиваем игрока к цели
	combo_queued = false  # сбрасываем очередь ударов комбо
	combo_reset_timer = 0.0  # сбрасываем таймер окна комбо
	hit_targets.clear()  # очищаем список поражённых врагов
	state = State.SABRE_FINISHER  # переключаем состояние в SABRE_FINISHER
	state_duration = 1.12  # длительность полной анимации добивания 1.12 с
	state_timer = state_duration  # запускаем таймер состояния
	slash_styled.emit("finisher")  # запускаем эффект добивания
	camera_shake.emit(0.18)  # добавляем стартовую тряску камеры


func _process_attack_motion(delta: float) -> void:  # плавное гашение инерции во время наземных атак
	velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)  # тормозим скорость по X к нулю с темпом 15
	velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)  # тормозим скорость по Z к нулю с темпом 15


func _start_dash(move_dir: Vector3) -> void:  # запуск уклоняющего рывка Trickster Dash
	_set_sabre_active(false)  # немедленно выключаем хитбокс сабли
	combo_queued = false  # сбрасываем очередь ударов комбо
	dash_direction = move_dir if move_dir.length_squared() > 0.001 else _get_mesh_forward()  # рывок идёт по направлению ввода или вперёд по взгляду модели
	if current_weapon == Weapon.SABRE:  # с саблей мгновенно поворачиваемся по вектору рывка
		_face_dir_instant(dash_direction)  # разворачиваем модель в сторону уклонения
	state = State.DASH  # переключаем состояние в DASH
	state_duration = dash_duration  # устанавливаем длительность рывка
	state_timer = dash_duration  # запускаем таймер рывка
	dash_cd_timer = dash_cooldown  # включаем перезарядку до следующего рывка
	impact_burst.emit(global_position + Vector3(0.0, 0.9, 0.0), Color(0.28, 1.0, 0.65), 6)  # создаём вспышку зелёных частиц в точке старта рывка
	camera_shake.emit(0.06)  # лёгкий толчок камеры при рывке
	if _has_nearby_enemy(4.8):  # если увернулись рядом с врагом в радиусе 4.8 м
		_add_style_points(18.0, "trick_dodge", "УКЛОНЕНИЕ", false)  # начисляем очки стиля за уклонение


func _fire_ak() -> void:  # выстрел лучом из автомата АК
	if ak_ammo_current <= 0:  # блокируем выстрел при пустом магазине
		return  # выходим без выстрела
	ak_ammo_current -= 1  # тратим один патрон из магазина
	fire_cd_timer = ak_fire_rate  # запускаем интервал до следующего выстрела
	recoil_amount = 1.0  # задаём полную силу отдачи для анимации
	_emit_stats()  # обновляем счётчик патронов в HUD

	var cam_origin: Vector3 = camera_3d.global_position if camera_3d else global_position + Vector3.UP * 1.5  # начало луча выстрела — позиция камеры
	var aim_dir: Vector3 = -camera_3d.global_basis.z if camera_3d else _get_mesh_forward()  # направление выстрела — центр экрана (ось -Z камеры)
	var end_pos: Vector3 = cam_origin + aim_dir.normalized() * ak_range  # конечная точка луча на максимальной дальности АК
	var hit_something: bool = false  # флаг факта попадания в препятствие или врага

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state  # получаем физический мир сцены
	var query := PhysicsRayQueryParameters3D.create(cam_origin, end_pos)  # формируем запрос трассировки пули
	query.collision_mask = 1 | 4  # проверяем попадание в окружение (1) и врагов (4)
	query.exclude = [get_rid()]  # исключаем попадание в самого игрока
	var hit: Dictionary = space_state.intersect_ray(query)  # выполняем мгновенную трассировку пули

	if not hit.is_empty():  # если пуля поразила цель
		hit_something = true  # отмечаем факт попадания
		end_pos = hit["position"]  # сокращаем трассер до точки контакта
		_apply_damage(hit["collider"], ak_damage, "ak", "АК-ЖОНГЛИРОВАНИЕ" if (hit["collider"] is CharacterBody3D and not hit["collider"].is_on_floor()) else "ОЧЕРЕДЬ АК", 16.0)  # наносим урон; помечаем жонглирование, если враг находится в воздухе

	var muzzle_origin: Vector3 = ak_muzzle.global_position if ak_muzzle else global_position + Vector3.UP * 1.3  # точка визуального старта трассера — дульный срез АК
	ak_fired.emit(muzzle_origin, end_pos, hit_something)  # отправляем сигнал эффекта вспышки и трассера пули
	camera_shake.emit(0.04)  # лёгкая тряска камеры от выстрела


func _set_sabre_active(active: bool) -> void:  # включение и выключение мониторинга хитбокса сабли
	if sabre_hitbox:  # проверяем, что узел хитбокса назначен
		sabre_hitbox.monitoring = active  # переключаем мониторинг коллизий области
		if active:  # при активации сразу проверяем уже находящиеся внутри тела
			for b in sabre_hitbox.get_overlapping_bodies():  # перебираем перекрывающиеся тела
				_handle_sabre_hit(b)  # регистрируем попадание по каждому телу


func _on_sabre_body_entered(body: Node) -> void:  # обработчик сигнала входа физического тела в хитбокс
	_handle_sabre_hit(body)  # перенаправляем обработку в единую функцию удара


func _on_sabre_area_entered(area: Area3D) -> void:  # обработчик сигнала входа зоны (Area3D) в хитбокс
	_handle_sabre_hit(area.get_parent() if area.get_parent() else area)  # передаём родителя зоны (или саму зону) в единую функцию удара


func _handle_sabre_hit(target: Node) -> void:  # единая логика расчёта урона, стиля и отклика удара саблей
	if target == self or target in hit_targets:  # игнорируем самого себя и уже поражённые этим взмахом цели
		return  # выходим без повторного урона
	hit_targets.append(target)  # запоминаем цель в списке поражённых текущим ударом

	var dmg: float = 20.0  # базовый урон по умолчанию
	var src: String = "sabre_light_1"  # идентификатор источника урона
	var label: String = "УДАР"  # отображаемое название приёма
	var pts: float = 24.0  # базовые очки стиля за удар
	var hs: float = 0.045  # базовая пауза hitstop
	var shk: float = 0.16  # базовая сила тряски камеры
	var col := Color(0.32, 1.0, 0.65)  # базовый изумрудный цвет искр попадания

	match state:  # подбираем параметры импакта под конкретный приём
		State.STINGER:  # параметры попадания Stinger
			dmg = stinger_damage; src = "sabre_stinger"; label = "STINGER!"  # урон, источник и подпись для выпада Stinger
			pts = 56.0; hs = 0.085; shk = 0.36; col = Color(0.28, 0.92, 1.0)  # очки стиля, hitstop, сильная тряска и голубые искры
		State.HIGH_TIME:  # параметры попадания High Time
			dmg = high_time_damage; src = "sabre_high_time"; label = "HIGH TIME!"  # урон, источник и подпись для High Time
			pts = 50.0; hs = 0.065; shk = 0.28; col = Color(0.45, 1.0, 0.42)  # очки стиля, hitstop, тряска и салатовые искры
		State.MILLION_STAB:  # параметры попадания одного укола Million Stab
			dmg = million_stab_damage; src = "sabre_million_stab"; label = "MILLION STAB!"  # урон, источник и подпись для Million Stab
			pts = 16.0; hs = 0.022; shk = 0.12; col = Color(0.35, 1.0, 0.85)  # очки, короткий hitstop, лёгкая тряска и бирюзовые искры
		State.AIR_RAVE:  # параметры попадания воздушного Air Rave
			var ai: int = clampi(air_rave_step - 1, 0, air_rave_damages.size() - 1)  # безопасный индекс шага внутри массива урона Air Rave
			dmg = air_rave_damages[ai]; src = "sabre_air_rave"; label = "AIR RAVE ×%d" % air_rave_step  # урон, источник и подпись с номером шага Air Rave
			pts = 42.0; hs = 0.045; shk = 0.18; col = Color(0.55, 1.0, 0.55)  # очки стиля, hitstop, тряска и светло-зелёные искры
		State.HELM_BREAKER:  # параметры попадания Helm Breaker
			dmg = helm_breaker_damage; src = "sabre_helm_breaker"; label = "HELM BREAKER!"  # урон, источник и подпись для Helm Breaker
			pts = 62.0; hs = 0.075; shk = 0.40; col = Color(1.0, 0.42, 0.18)  # высокие очки, сильный hitstop, мощная тряска и оранжевые искры
		State.SABRE_FINISHER:  # параметры попадания добивания SABRE_FINISHER
			dmg = 95.0; src = "sabre_finisher"; label = "КАЗНЬ!"  # критический урон, источник и подпись казни
			pts = 75.0; hs = 0.11; shk = 0.44; col = Color(1.0, 0.32, 0.22)  # максимальные очки, долгий hitstop, тряска и алые искры
		State.ATTACK_LIGHT:  # параметры обычного удара комбо A
			var idx: int = clampi(combo_step - 1, 0, light_damages.size() - 1)  # безопасный индекс шага внутри массива light_damages
			dmg = light_damages[idx]  # берём урон соответствующего удара комбо
			src = "sabre_light_%d" % combo_step  # формируем уникальный ID удара для учёта свежести
			label = "КОМБО %d" % combo_step if combo_step < 4 else "СРЕЗ ГОЛОВЫ!"  # подпись номера комбо или обезглавливания на 4-м ударе
			pts = 24.0 + float(combo_step) * 8.0  # чем глубже удар в комбо, тем больше очков стиля
			hs = 0.042 if combo_step < 4 else 0.072  # усиливаем hitstop на финальном 4-м ударе
			shk = 0.15 if combo_step < 3 else 0.28  # усиливаем тряску камеры на 3-м и 4-м ударах

	_apply_damage(target, dmg, src, label, pts)  # применяем итоговый урон и начисляем очки стиля
	if target is Node3D:  # если цель — 3D-объект, создаём вспышку искр
		impact_burst.emit(target.global_position + Vector3(0.0, 1.25, 0.0), col, 9 if state != State.MILLION_STAB else 4)  # генерируем частицы в центре цели (меньше искр на быстрых уколах)
	hitstop_timer = maxf(hitstop_timer, hs)  # выбираем максимальный hitstop, чтобы не укорачивать более сильный
	camera_shake.emit(shk)  # передаём силу тряски в систему камеры


func _apply_damage(target: Node, damage: float, source: String, move_label: String = "", style_pts: float = 20.0) -> void:  # применение урона к цели, учёт стиля и отправка сигнала
	if target and target.has_method("take_damage"):  # вызываем урон только если у цели есть метод take_damage
		target.take_damage(damage, source, self)  # наносим урон с указанием типа удара и ссылки на игрока
		_add_style_points(style_pts, source, move_label, true)  # начисляем очки стиля и увеличиваем счётчик комбо
		enemy_hit.emit(target, damage, source)  # уведомляем внешние системы о попадании по врагу


func install_bio_absorber_mk1() -> void:  # установка улучшения Био-поглотитель MK-1
	has_regen_core = true  # активируем постоянную регенерацию здоровья
	max_hp += 25.0  # увеличиваем максимальный запас здоровья на 25
	hp = max_hp  # полностью восстанавливаем здоровье
	energy_per_kill = 45.0  # увеличиваем приток биоэнергии за убийство до 45
	max_bio_energy = 150.0  # повышаем максимальную ёмкость биоэнергии до 150
	bio_energy = max_bio_energy  # полностью заряжаем биоэнергию
	dash_cooldown = 0.22  # ускоряем перезарядку рывка до 0.22 с
	_emit_stats()  # обновляем все шкалы в HUD


func absorb_bio_energy(amount: float = -1.0, ammo_gain: int = 3) -> void:  # поглощение биоэнергии и боеприпасов после добивания/убийства
	var gain: float = energy_per_kill if amount < 0.0 else amount  # если количество не задано — берём значение energy_per_kill
	bio_energy = minf(bio_energy + gain, max_bio_energy)  # добавляем биоэнергию без превышения максимума
	ak_ammo_current = mini(ak_ammo_current + ammo_gain, ak_ammo_max)  # пополняем магазин АК без превышения ёмкости
	_emit_stats()  # обновляем показатели в HUD


func _try_bio_heal() -> void:  # попытка лечения за счёт накопленной биоэнергии
	if bio_energy >= heal_cost and hp < max_hp:  # лечимся только если хватает энергии и здоровье не полное
		bio_energy -= heal_cost  # списываем стоимость лечения из биоэнергии
		hp = minf(hp + heal_amount, max_hp)  # восстанавливаем здоровье без превышения максимума
		_emit_stats()  # обновляем полоски здоровья и энергии в HUD


func take_damage(amount: float) -> void:  # обработка входящего урона по игроку
	if state in [State.DEAD, State.DASH, State.SABRE_FINISHER]:  # неуязвимость в состоянии смерти, рывка и добивания
		return  # игнорируем входящий урон
	hp = maxf(hp - amount, 0.0)  # уменьшаем здоровье не ниже нуля
	# Штраф стиля DMC5: получение удара сбрасывает 1–2 ранга
	if style_score > 0.0:  # если набран ранг стиля — применяем штраф за полученный удар
		style_score = maxf(style_score - 175.0, 0.0)  # списываем 175 очков стиля (потеря 1–2 рангов)
		last_style_tier = clampi(int(style_score / 100.0), 0, STYLE_RANKS.size() - 1) if style_score > 0.0 else -1  # пересчитываем новый индекс ранга (или -1 если упал до 0)
		if style_score <= 0.0:  # если шкала стиля полностью обнулилась
			combo_count = 0  # обнуляем счётчик комбо
			style_changed.emit("", "", 0.0, "", 0, false)  # скрываем виджет стиля в HUD
			combo_changed.emit(0, "")  # скрываем счётчик комбо в HUD
		else:  # если ранг всё ещё выше нуля
			_emit_style(false)  # обновляем упавший ранг в интерфейсе
	camera_shake.emit(0.26)  # сильная тряска камеры (0.26) от попадания по игроку
	_emit_stats()  # обновляем здоровье в HUD
	if hp <= 0.0:  # проверяем условие смерти
		state = State.DEAD  # переводим игрока в состояние DEAD
		_set_sabre_active(false)  # выключаем хитбокс сабли после гибели


func _get_camera_forward_flat() -> Vector3:  # возвращает горизонтальный вектор взгляда камеры
	if camera_pivot:  # если опорный узел камеры доступен
		var f: Vector3 = -camera_pivot.global_basis.z  # берём ось направления камеры (-Z)
		f.y = 0.0  # обнуляем вертикальную составляющую
		if f.length_squared() > 0.001:  # проверяем, что проекция не вырождена
			return f.normalized()  # возвращаем нормализованный вектор
	return _get_mesh_forward()  # при отсутствии камеры возвращаем направление модели


func _get_mesh_forward() -> Vector3:  # возвращает горизонтальное направление лица модели
	if mesh_root:  # если задан корневой узел модели
		return mesh_root.global_basis.z.normalized()  # используем нормализованную локальную ось +Z модели
	return -global_basis.z.normalized()  # иначе берём нормализованную ось -Z самого тела


func _emit_stats() -> void:  # отправка текущих характеристик игрока в интерфейс
	stats_changed.emit(hp, max_hp, bio_energy, max_bio_energy, ak_ammo_current, int(current_weapon))  # передаём здоровье, биоэнергию, патроны АК и ID оружия

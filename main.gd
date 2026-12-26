extends Node3D  # Наследуем корневой узел сцены от Node3D

## Собирает игровую промышленную туннельную арену в духе Half-Life 2 и запускает прототип

const PLAYER_SCRIPT = preload("res://azrail_player.gd")  # Предзагрузка скрипта игрока (Азраил)
const ENEMY_SCRIPT = preload("res://enemy.gd")  # Предзагрузка скрипта врагов и босса
const LEVEL_SCRIPT = preload("res://level_sector_01.gd")  # Предзагрузка скрипта геометрии уровня Sector-01
const RADIAL_HUD_SCRIPT = preload("res://radial_hud.gd")  # Предзагрузка скрипта радиального HUD
const AZRAIL_MODEL = preload("res://azrail_after.glb")  # Предзагрузка 3D-модели Азраила

@export var mouse_sensitivity: float = 0.003  # Чувствительность мыши, экспортируемая в инспектор

var player: CharacterBody3D  # Ссылка на тело игрока
var camera_pivot: Node3D  # Ссылка на шарнир камеры
var camera_3d: Camera3D  # Ссылка на 3D-камеру
var hud_label: Label  # Метка баннера смерти в HUD
var radial_hud: Control  # Ссылка на контрол радиального HUD
var combo_label: Label  # Метка счётчика комбо (устаревшая, скрыта)
var boss_label: Label  # Метка имени босса над полоской здоровья
var boss_bar_bg: ColorRect  # Фон полоски здоровья босса
var boss_bar_fill: ColorRect  # Заполнение полоски здоровья босса
var pickup_banner: Control  # Контейнер баннера подбора импланта / достижения
var pickup_title: Label  # Заголовок баннера достижения
var pickup_sub: Label  # Подзаголовок баннера достижения
var pickup_banner_timer: float = 0.0  # Таймер показа баннера достижения
var pickup_banner_progress: float = 0.0  # Прогресс анимации выезда баннера (0..1)
var implant_pickup: Node3D = null  # Ссылка на объект подбираемого био-импланта
var boss_ref: Node3D = null  # Ссылка на активного босса
var controls_label: Label  # Метка списка управления (скрыта)
var crosshair: ColorRect  # Стандартный прицел (заменён на динамический в RadialHUD)
var start_menu: Control  # Контрол стартового меню
var game_started: bool = false  # Флаг запуска игрового процесса

# Визуальные боевые эффекты
var slash_arc: MeshInstance3D  # Меш светящейся дуги взмаха сабли
var slash_mat: StandardMaterial3D  # Материал дуги взмаха сабли
var slash_timer: float = 0.0  # Оставшееся время анимации дуги взмаха
var slash_duration: float = 0.18  # Полная длительность анимации дуги взмаха
var thrust_spear: MeshInstance3D  # Меш колющего луча/копья выпада
var thrust_mat: StandardMaterial3D  # Материал колющего луча выпада
var thrust_timer: float = 0.0  # Оставшееся время анимации выпада
var thrust_duration: float = 0.18  # Полная длительность анимации выпада
var muzzle_flash: MeshInstance3D  # Меш дульной вспышки АК
var muzzle_timer: float = 0.0  # Таймер видимости дульной вспышки
var shake_amount: float = 0.0  # Текущая амплитуда тряски камеры
var base_fov: float = 68.0  # Базовый угол обзора камеры (FOV)
var fov_offset: float = 0.0  # Временное смещение FOV от ударов и рывков
var locked_enemy_ref: Node3D = null  # Ссылка на цель в захвате (Lock-On)
var tracers: Array[Dictionary] = []  # Список активных трассеров и искр с таймерами жизни

var wave: int = 1  # Номер текущей волны врагов
var enemies_alive: int = 0  # Счётчик живых врагов на уровне
var kills: int = 0  # Счётчик убитых врагов


func _ready() -> void:  # Инициализация сцены при старте
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # Показываем курсор мыши для стартового меню
	_build_environment()  # Настраиваем окружение, небо, туман и свет
	_build_arena()  # Строим геометрию арены Sector-01
	_build_player()  # Создаём игрока, модель, хитбоксы и камеру
	_build_hud()  # Создаём интерфейс HUD
	_build_start_menu()  # Создаём экран стартового меню
	_spawn_sector_enemies()  # Спавним врагов и босса по комнатам сектора
	# Держим игру на паузе за стартовым меню, пока игрок не нажмёт НАЧАТЬ
	get_tree().paused = true  # Ставим дерево сцены на паузу


func _unhandled_input(event: InputEvent) -> void:  # Обработка необработанного ввода (клавиатура и мышь)
	if not game_started:  # Если игра ещё не началась
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):  # Запуск игры по нажатию Enter или Numpad Enter
			_on_start_pressed()  # Вызываем обработчик старта игры
		return  # Дальнейший игровой ввод игнорируем
	if event.is_action_pressed("restart_game"):  # Проверка действия перезапуска уровня
		get_tree().paused = false  # Снимаем паузу перед перезагрузкой сцены
		get_tree().reload_current_scene()  # Перезагружаем текущую сцену
		return  # Выходим из обработчика после перезапуска
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:  # При клике ЛКМ захватываем курсор
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:  # Если курсор ещё не захвачен
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # Захватываем курсор мыши в окне игры
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:  # Вращаем камеру при движении захваченной мыши
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)  # Поворачиваем шарнир камеры по горизонтали (рысканье)
		camera_pivot.rotation.x = clampf(  # Ограничиваем вертикальный угол наклона камеры
			camera_pivot.rotation.x - event.relative.y * mouse_sensitivity,  # Вычисляем новый угол наклона по вертикали
			deg_to_rad(-38.0),  # Нижний предел наклона камеры (-38 градусов)
			deg_to_rad(22.0)  # Верхний предел наклона камеры (+22 градуса)
		)  # Закрываем вызов clampf
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:  # Переключение захвата мыши по клавише Escape
		Input.mouse_mode = (  # Выбираем режим курсора в зависимости от текущего
			Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED  # Если был захвачен — освобождаем курсор
			else Input.MOUSE_MODE_CAPTURED  # Иначе снова захватываем курсор
		)  # Закрываем тернарное выражение


func _process(delta: float) -> void:  # Покадровое обновление камеры, эффектов и HUD
	# Привязываем шарнир камеры к игроку и страхуем от падения под уровень
	if player:  # Если игрок существует
		if player.global_position.y < -5.0:  # Проверка падения ниже уровня пола
			player.global_position = Vector3(0.0, 0.2, 18.0)  # Возвращаем игрока на стартовую точку комнаты 1
			player.velocity = Vector3.ZERO  # Сбрасываем скорость игрока
		var shake_offset := Vector3.ZERO  # Вектор случайного смещения для тряски камеры
		if shake_amount > 0.001:  # Если активна тряска камеры
			shake_offset = Vector3(  # Генерируем случайное смещение по X и Y
				randf_range(-shake_amount, shake_amount),  # Случайный сдвиг по горизонтали
				randf_range(-shake_amount, shake_amount),  # Случайный сдвиг по вертикали
				0.0  # Без сдвига по глубине (Z)
			)  # Закрываем Vector3
			shake_amount = move_toward(shake_amount, 0.0, 2.5 * delta)  # Плавно затухаем амплитуду тряски
		camera_pivot.global_position = player.get_global_transform_interpolated().origin + Vector3(0.0, 1.58, 0.0) + shake_offset  # Ставим шарнир камеры на голову игрока с учётом интерполяции и тряски
		# Плавное слежение камеры по рысканью за целью Lock-On (держит подброшенных врагов в кадре)
		if locked_enemy_ref and is_instance_valid(locked_enemy_ref):  # Если цель захвата существует и валидна
			var to_l: Vector3 = locked_enemy_ref.global_position - player.global_position  # Вектор от игрока к захваченному врагу
			to_l.y = 0.0  # Обнуляем высоту, чтобы поворачивать только по горизонтали
			if to_l.length_squared() > 0.5:  # Игнорируем слишком близкое расстояние во избежание рывков
				var desired_yaw: float = atan2(-to_l.x, -to_l.z)  # Целевой угол поворота камеры на врага
				camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, desired_yaw, 5.5 * delta)  # Плавно доворачиваем камеру к цели

	# Анимация тонкой изогнутой светящейся дуги взмаха (толщина по Y около 0.06)
	if slash_timer > 0.0 and slash_arc:  # Если идёт анимация дуги взмаха
		slash_timer -= delta  # Уменьшаем оставшееся время дуги
		var p: float = 1.0 - (slash_timer / maxf(slash_duration, 0.01))  # Нормализованный прогресс анимации (0..1)
		slash_arc.scale = Vector3(lerpf(0.68, 1.18, p), 0.055, lerpf(0.68, 1.14, p))  # Расширяем дугу по X/Z, сохраняя её тонкой по Y
		slash_mat.albedo_color.a = clampf((1.0 - p) * 0.85, 0.0, 1.0)  # Плавно уменьшаем прозрачность дуги
		slash_mat.emission_energy_multiplier = lerpf(4.8, 0.4, p)  # Плавно снижаем яркость свечения дуги
		if slash_timer <= 0.0:  # По окончании таймера
			slash_arc.visible = false  # Скрываем дугу взмаха

	# Анимация острого колющего луча выпада (Stinger / Million Stab)
	if thrust_timer > 0.0 and thrust_spear:  # Если идёт анимация выпада
		thrust_timer -= delta  # Уменьшаем оставшееся время выпада
		var pt: float = 1.0 - (thrust_timer / maxf(thrust_duration, 0.01))  # Нормализованный прогресс анимации выпада (0..1)
		thrust_spear.scale = Vector3(lerpf(1.0, 0.25, pt), lerpf(0.85, 1.55, pt), lerpf(1.0, 0.25, pt))  # Вытягиваем и сужаем конус выпада
		thrust_mat.albedo_color.a = clampf(1.0 - pt, 0.0, 1.0)  # Плавно делаем конус прозрачным
		thrust_mat.emission_energy_multiplier = lerpf(6.5, 0.5, pt)  # Плавно гасим свечение выпада
		if thrust_timer <= 0.0:  # По окончании таймера
			thrust_spear.visible = false  # Скрываем конус выпада

	# Затухание дульной вспышки
	if muzzle_timer > 0.0 and muzzle_flash:  # Если активен таймер дульной вспышки
		muzzle_timer -= delta  # Уменьшаем таймер вспышки
		if muzzle_timer <= 0.0:  # Когда таймер истёк
			muzzle_flash.visible = false  # Скрываем дульную вспышку

	# Показываем полоску HP босса только когда Азраил приближается к двору босса (после 10 комнат)
	if boss_ref and is_instance_valid(boss_ref) and player:  # Если босс жив и игрок существует
		var near_boss: bool = player.global_position.distance_to(boss_ref.global_position) < 38.0  # Проверяем дистанцию до босса (< 38 м)
		if boss_label: boss_label.visible = near_boss  # Показываем/скрываем имя босса
		if boss_bar_bg: boss_bar_bg.visible = near_boss  # Показываем/скрываем фон полоски HP босса
		if boss_bar_fill: boss_bar_fill.visible = near_boss  # Показываем/скрываем заполнение полоски HP босса

	# Обновляем разброс динамического прицела АК и метку захвата цели Lock-On
	if radial_hud and player:  # Если готовы радиальный HUD и игрок
		radial_hud.set_recoil(player.recoil_amount)  # Передаём величину отдачи в прицел
		if locked_enemy_ref and is_instance_valid(locked_enemy_ref) and camera_3d:  # Если цель захвата активна и камера существует
			var chest_pos: Vector3 = locked_enemy_ref.global_position + Vector3(0.0, 1.35, 0.0)  # Мировая позиция груди захваченного врага
			if not camera_3d.is_position_behind(chest_pos):  # Если враг находится перед камерой
				radial_hud.update_lock_reticle(true, camera_3d.unproject_position(chest_pos))  # Проецируем позицию врага на экран и показываем метку захвата
			else:  # Иначе (враг за спиной)
				radial_hud.update_lock_reticle(false, Vector2(-1000, -1000))  # Скрываем метку захвата цели
		else:  # Если цели захвата нет
			radial_hud.update_lock_reticle(false, Vector2(-1000, -1000))  # Скрываем метку захвата цели

	# Плавное восстановление динамического FOV камеры
	if camera_3d:  # Если камера создана
		fov_offset = move_toward(fov_offset, 0.0, 22.0 * delta)  # Плавно возвращаем смещение FOV к нулю
		camera_3d.fov = base_fov + fov_offset  # Применяем итоговый угол обзора к камере

	# Плавная анимация выезда, показа и ухода карточки достижения
	if pickup_banner and pickup_banner_timer > 0.0:  # Если карточка существует и активен её таймер
		pickup_banner_timer -= delta  # Уменьшаем таймер показа карточки
		pickup_banner.visible = true  # Делаем карточку видимой
		var show_target: float = 1.0 if pickup_banner_timer > 0.55 else 0.0  # Держим цель 1.0, пока не останется 0.55 с до скрытия
		pickup_banner_progress = move_toward(pickup_banner_progress, show_target, 4.5 * delta)  # Плавно двигаем прогресс к целевому значению
		var ease_p: float = 1.0 - pow(1.0 - pickup_banner_progress, 3.0)  # Кубическое замедление (ease-out) для плавности
		pickup_banner.position.y = lerpf(-130.0, 74.0, ease_p)  # Интерполируем вертикальную позицию карточки
		if pickup_banner_timer <= 0.0:  # Когда время показа вышло
			pickup_banner.visible = false  # Скрываем карточку достижения

	# Анимация пульсирующего биомеханического сердца (двойной удар пульса)
	if implant_pickup and is_instance_valid(implant_pickup):  # Если объект био-импланта существует в сцене
		implant_pickup.rotate_y(1.8 * delta)  # Плавно вращаем имплант вокруг оси Y
		var t_s: float = float(Time.get_ticks_msec()) * 0.0045  # Вычисляем фазу времени пульсации
		var beat: float = 1.0 + maxf(0.0, sin(t_s * 2.0)) * 0.14 + maxf(0.0, sin(t_s * 2.0 - 0.85)) * 0.09  # Считаем двойной коэффициент масштаба (тук-тук)
		implant_pickup.scale = Vector3(beat, beat, beat)  # Применяем пульсацию масштаба к сердцу
		implant_pickup.position.y = 1.15 + sin(t_s * 0.8) * 0.12  # Слегка покачиваем имплант вверх-вниз
		if player and player.global_position.distance_to(implant_pickup.global_position) < 2.4:  # Если игрок подошёл ближе 2.4 м к импланту
			player.install_bio_absorber_mk1()  # Устанавливаем био-поглотитель MK-I на игрока
			implant_pickup.queue_free()  # Удаляем объект подбираемого сердца со сцены
			implant_pickup = null  # Очищаем ссылку на имплант
			_show_achievement(  # Показываем карточку достижения об установке
				"ДОСТИЖЕНИЕ: БИО-ЯДРО РЕГЕНЕРАЦИИ MK-I",  # Заголовок достижения
				"Имплант установлен  ·  Пассивный реген HP  ·  +25 макс. HP  ·  Быстрый рывок"  # Описание бонусов импланта
			)  # Закрываем вызов _show_achievement

	# Удаление трассеров пуль и искр по истечении времени жизни
	for i in range(tracers.size() - 1, -1, -1):  # Идём по массиву с конца, чтобы безопасно удалять элементы
		tracers[i]["time"] -= delta  # Уменьшаем оставшееся время жизни эффекта
		if tracers[i]["time"] <= 0.0:  # Если время жизни истекло
			var node: Node = tracers[i]["node"]  # Получаем узел эффекта
			if is_instance_valid(node):  # Если узел ещё валиден
				node.queue_free()  # Удаляем узел эффекта со сцены
			tracers.remove_at(i)  # Удаляем запись из массива трассеров


func _build_environment() -> void:  # Создание окружения, процедурного неба, постобработки, тумана и солнца
	var env := Environment.new()  # Создаём ресурс окружения Environment
	var sky := Sky.new()  # Создаём ресурс неба Sky
	var smat := ProceduralSkyMaterial.new()  # Создаём материал процедурного неба
	smat.sky_top_color = Color(0.06, 0.09, 0.14)  # Цвет зенита неба (тёмно-синий)
	smat.sky_horizon_color = Color(0.18, 0.24, 0.28)  # Цвет горизонта неба (сумеречный сине-серый)
	smat.ground_bottom_color = Color(0.05, 0.06, 0.07)  # Цвет нижней части полусферы земли
	smat.ground_horizon_color = Color(0.14, 0.18, 0.20)  # Цвет горизонта со стороны земли
	sky.sky_material = smat  # Назначаем материал небу
	env.background_mode = Environment.BG_SKY  # Используем небо как фон сцены
	env.sky = sky  # Привязываем ресурс неба к окружению
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY  # Берём рассеянное освещение от неба
	env.ambient_light_energy = 1.05  # Яркость рассеянного освещения
	env.tonemap_mode = Environment.TONE_MAPPER_ACES  # Включаем тональную компрессию ACES
	env.tonemap_exposure = 1.08  # Экспозиция тональной компрессии
	env.ssao_enabled = true  # Включаем SSAO (локальное затенение)
	env.ssao_radius = 1.2  # Радиус выборки SSAO
	env.ssao_intensity = 1.8  # Интенсивность затенения SSAO
	env.ssil_enabled = true  # Включаем SSIL (непрямое локальное освещение)
	env.ssil_radius = 3.5  # Радиус SSIL
	env.ssil_intensity = 0.85  # Интенсивность SSIL
	env.glow_enabled = true  # Включаем эффект свечения (Glow)
	env.glow_intensity = 0.42  # Интенсивность свечения
	env.glow_bloom = 0.14  # Сила размытия Bloom
	env.glow_hdr_threshold = 1.15  # Порог яркости HDR для свечения
	env.fog_enabled = true  # Включаем атмосферный туман
	env.fog_light_color = Color(0.22, 0.27, 0.32)  # Цвет подсветки тумана
	env.fog_density = 0.0065  # Плотность тумана

	var we := WorldEnvironment.new()  # Создаём узел WorldEnvironment
	we.environment = env  # Назначаем созданный ресурс окружения
	add_child(we)  # Добавляем окружение на сцену

	var sun := DirectionalLight3D.new()  # Создаём направленный солнечный/лунный свет
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)  # Задаём углы падения света
	sun.light_color = Color(0.84, 0.90, 1.0)  # Холодный оттенок света
	sun.light_energy = 1.25  # Яркость направленного света
	sun.shadow_enabled = true  # Включаем отбрасывание теней
	add_child(sun)  # Добавляем свет на сцену


func _make_static_box(pos: Vector3, size: Vector3, color: Color, metallic: float = 0.15) -> void:  # Вспомогательный метод создания статичной коробки с коллизией
	var sb := StaticBody3D.new()  # Создаём статическое тело
	sb.position = pos  # Устанавливаем позицию коробки
	var col := CollisionShape3D.new()  # Создаём узел формы коллизии
	var bs := BoxShape3D.new()  # Создаём параллелепипедную форму
	bs.size = size  # Задаём размеры формы коллизии
	col.shape = bs  # Привязываем форму к узлу коллизии
	sb.add_child(col)  # Добавляем коллизию к телу

	var mi := MeshInstance3D.new()  # Создаём визуальный меш
	var bm := BoxMesh.new()  # Создаём геометрию коробки
	bm.size = size  # Задаём размеры меша
	mi.mesh = bm  # Привязываем геометрию к MeshInstance3D
	var mat := StandardMaterial3D.new()  # Создаём стандартный материал
	mat.albedo_color = color  # Задаём основной цвет материала
	mat.metallic = metallic  # Задаём металличность
	mat.roughness = 0.72  # Задаём шероховатость
	mi.material_override = mat  # Переопределяем материал меша
	sb.add_child(mi)  # Добавляем меш к статическому телу
	add_child(sb)  # Добавляем тело на сцену


func _build_arena() -> void:  # Построение арены Sector-01
	var lvl: Node3D = LEVEL_SCRIPT.new()  # Создаём экземпляр генератора уровня
	add_child(lvl)  # Добавляем узел уровня на сцену
	lvl.build()  # Запускаем генерацию геометрии уровня


func _build_player() -> void:  # Создание игрока, 3D-модели, хитбоксов, визуальных FX и камеры
	player = PLAYER_SCRIPT.new()  # Создаём экземпляр персонажа игрока
	# Спавн в комнате 1 (лицом вдоль -Z к восточному крылу)
	player.position = Vector3(0.0, 0.1, 18.0)  # Устанавливаем стартовую позицию игрока

	var col := CollisionShape3D.new()  # Создаём узел коллизии игрока
	var cap := CapsuleShape3D.new()  # Создаём форму капсулы
	cap.radius = 0.42  # Радиус капсулы игрока
	cap.height = 1.8  # Высота капсулы игрока
	col.shape = cap  # Назначаем форму узлу коллизии
	col.position.y = 0.9  # Поднимаем центр капсулы на половину высоты
	player.add_child(col)  # Добавляем коллизию к игроку

	var mesh_root := Node3D.new()  # Создаём корневой узел визуальной модели
	mesh_root.name = "MeshRoot"  # Задаём имя узла для поиска из скриптов
	mesh_root.rotation.y = PI # Поворачиваем модель лицом вдоль туннеля Sector-01 (-Z) к врагам и боссу
	player.add_child(mesh_root)  # Добавляем MeshRoot к игроку

	# Ось -Y из Blender экспортируется в Godot как +Z, поэтому rotation.y = 0 смотрит вперёд
	var model: Node3D = AZRAIL_MODEL.instantiate()  # Инстанцируем 3D-модель Азраила
	model.rotation.y = 0.0  # Сбрасываем локальный поворот модели
	mesh_root.add_child(model)  # Добавляем модель в MeshRoot

	# Хитбокс удара сабли (впереди по +Z), маска 4 соответствует слою врагов и покрывает торс с головой
	var hb := Area3D.new()  # Создаём область проверки попаданий саблей
	hb.position = Vector3(0.0, 1.25, 1.45)  # Смещаем область перед игроком
	hb.collision_layer = 0  # Хитбокс сам не является целью коллизий
	hb.collision_mask = 4  # Ловим только слой врагов (маска 4)
	var hcol := CollisionShape3D.new()  # Создаём узел формы хитбокса
	var hbs := BoxShape3D.new()  # Создаём форму коробки для хитбокса
	hbs.size = Vector3(2.8, 2.0, 2.6)  # Задаём широкий размер области удара
	hcol.shape = hbs  # Назначаем форму узлу хитбокса
	hb.add_child(hcol)  # Добавляем форму к области
	mesh_root.add_child(hb)  # Добавляем хитбокс в MeshRoot

	# Тонкая светящаяся дуга взмаха сабли (не перекрывает модель Азраила)
	slash_arc = MeshInstance3D.new()  # Создаём меш дуги взмаха
	var tor := TorusMesh.new()  # Создаём геометрию тора
	tor.inner_radius = 0.92  # Внутренний радиус тора
	tor.outer_radius = 1.06  # Внешний радиус тора
	tor.rings = 28  # Количество сегментов по окружности
	tor.ring_segments = 8  # Количество сегментов сечения кольца
	slash_arc.mesh = tor  # Назначаем тор как меш дуги
	slash_arc.position = Vector3(0.0, 1.15, 0.95)  # Позиционируем дугу перед игроком
	slash_arc.scale = Vector3(1.0, 0.055, 1.0)  # Сплющиваем тор по Y, превращая в тонкое лезвие света
	slash_arc.visible = false  # Скрываем дугу до начала удара
	slash_mat = StandardMaterial3D.new()  # Создаём материал дуги взмаха
	slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # Включаем альфа-прозрачность
	slash_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.72)  # Задаём изумрудно-зелёный цвет с прозрачностью
	slash_mat.emission_enabled = true  # Включаем собственное свечение
	slash_mat.emission = Color(0.25, 1.0, 0.58)  # Задаём цвет свечения дуги
	slash_mat.emission_energy_multiplier = 3.8  # Задаём множитель яркости свечения
	slash_arc.material_override = slash_mat  # Применяем материал к дуге
	mesh_root.add_child(slash_arc)  # Добавляем дугу в MeshRoot

	# Острый передний луч выпада (для Stinger и Million Stab, без лишнего ореола)
	thrust_spear = MeshInstance3D.new()  # Создаём меш колющего луча
	var spm := CylinderMesh.new()  # Создаём геометрию конусного цилиндра
	spm.top_radius = 0.015  # Острый верхний радиус наконечника
	spm.bottom_radius = 0.19  # Более широкий радиус основания луча
	spm.height = 2.4  # Длина колющего луча
	thrust_spear.mesh = spm  # Назначаем цилиндр мешу выпада
	thrust_spear.position = Vector3(0.18, 1.22, 1.85)  # Смещаем луч вперёд и вправо к клинку
	thrust_spear.rotation = Vector3(PI * 0.5, 0.0, 0.0)  # Кладем цилиндр горизонтально вдоль оси +Z
	thrust_spear.visible = false  # Скрываем луч до начала выпада
	thrust_mat = StandardMaterial3D.new()  # Создаём материал колющего луча
	thrust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # Включаем альфа-прозрачность
	thrust_mat.albedo_color = Color(0.26, 0.94, 1.0, 0.88)  # Задаём голубой цвет с прозрачностью
	thrust_mat.emission_enabled = true  # Включаем собственное свечение
	thrust_mat.emission = Color(0.20, 0.88, 1.0)  # Задаём бирюзовый цвет свечения
	thrust_mat.emission_energy_multiplier = 5.5  # Задаём высокую яркость свечения
	thrust_spear.material_override = thrust_mat  # Применяем материал к лучу выпада
	mesh_root.add_child(thrust_spear)  # Добавляем луч выпада в MeshRoot

	# Ставим маркер дула АК точно перед стволом автомата
	var muzzle := Marker3D.new()  # Создаём маркер позиции дульного среза
	muzzle.position = Vector3(0.30, 1.28, 1.15)  # Задаём координаты конца ствола
	mesh_root.add_child(muzzle)  # Добавляем маркер в MeshRoot

	muzzle_flash = MeshInstance3D.new()  # Создаём меш дульной вспышки
	var ms := SphereMesh.new()  # Создаём сферу для вспышки
	ms.radius = 0.16  # Радиус сферы вспышки
	ms.height = 0.32  # Высота сферы вспышки
	muzzle_flash.mesh = ms  # Назначаем сферу мешу вспышки
	muzzle_flash.position = muzzle.position  # Ставим вспышку в позицию маркера дула
	muzzle_flash.visible = false  # Скрываем вспышку до выстрела
	var mf_mat := StandardMaterial3D.new()  # Создаём материал дульной вспышки
	mf_mat.albedo_color = Color(1.0, 0.85, 0.35)  # Жёлто-оранжевый цвет вспышки
	mf_mat.emission_enabled = true  # Включаем свечение вспышки
	mf_mat.emission = Color(1.0, 0.72, 0.2)  # Оранжевый оттенок свечения
	mf_mat.emission_energy_multiplier = 8.0  # Высокий множитель яркости вспышки
	muzzle_flash.material_override = mf_mat  # Применяем материал к вспышке
	mesh_root.add_child(muzzle_flash)  # Добавляем вспышку в MeshRoot

	# Отключаем интерполяцию физики на шарнире камеры, чтобы убрать задержку и смазывание
	camera_pivot = Node3D.new()  # Создаём шарнирный узел камеры
	camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # Отключаем физическую интерполяцию на шарнире
	camera_pivot.position = player.position + Vector3(0.0, 1.55, 0.0)  # Устанавливаем начальную позицию камеры над игроком
	add_child(camera_pivot)  # Добавляем шарнир камеры на сцену

	var spring := SpringArm3D.new()  # Создаём пружинный держатель камеры (SpringArm3D)
	spring.spring_length = 4.8  # Дистанция камеры от шарнира
	spring.margin = 0.35  # Отступ от стен при столкновении
	spring.collision_mask = 1 # Коллизия только со статичными стенами арены, игнорируя врагов и игрока
	spring.add_excluded_object(player.get_rid())  # Исключаем самого игрока из проверок пружины
	camera_pivot.add_child(spring)  # Добавляем пружину к шарниру камеры

	camera_3d = Camera3D.new()  # Создаём узел 3D-камеры
	camera_3d.fov = 68.0  # Устанавливаем базовый угол обзора (68 градусов)
	camera_3d.near = 0.20  # Ближняя плоскость отсечения
	camera_3d.far = 420.0  # Дальняя плоскость отсечения
	spring.add_child(camera_3d)  # Добавляем камеру на конец пружины

	# Связываем ссылки и сигналы игрока с main.gd
	player.camera_pivot = camera_pivot  # Передаём ссылку на шарнир камеры
	player.camera_3d = camera_3d  # Передаём ссылку на 3D-камеру
	player.mesh_root = mesh_root  # Передаём ссылку на корневой узел меша
	player.visual_model = model  # Передаём ссылку на 3D-модель
	player.sabre_hitbox = hb  # Передаём ссылку на хитбокс сабли
	player.ak_muzzle = muzzle  # Передаём ссылку на маркер дула АК
	player.stats_changed.connect(_on_stats_changed)  # Подписываемся на обновление HP, энергии и патронов
	player.combo_changed.connect(_on_combo_changed)  # Подписываемся на изменение комбо
	player.style_changed.connect(_on_style_changed)  # Подписываемся на изменение ранга стиля
	player.lock_on_changed.connect(_on_lock_on_changed)  # Подписываемся на смену цели Lock-On
	player.enemy_hit.connect(_on_enemy_hit)  # Подписываемся на попадания по врагам
	player.slash_started.connect(_on_slash_started)  # Подписываемся на начало обычного взмаха
	player.slash_styled.connect(_on_slash_styled)  # Подписываемся на стилизованный взмах/выпад
	player.head_impaled.connect(_on_head_impaled)  # Подписываемся на пробитие головы врага
	player.impact_burst.connect(_on_impact_burst)  # Подписываемся на взрыв искр при ударе
	player.ak_fired.connect(_on_ak_fired)  # Подписываемся на выстрел из АК
	player.camera_shake.connect(_on_camera_shake)  # Подписываемся на запрос тряски камеры
	player.fov_kick.connect(_on_fov_kick)  # Подписываемся на динамический пинок FOV

	add_child(player)  # Добавляем игрока в дерево сцены


func _build_hud() -> void:  # Построение пользовательского интерфейса HUD
	var canvas := CanvasLayer.new()  # Создаём слой отрисовки интерфейса
	add_child(canvas)  # Добавляем слой HUD на сцену

	radial_hud = RADIAL_HUD_SCRIPT.new()  # Создаём радиальный HUD
	canvas.add_child(radial_hud)  # Добавляем радиальный HUD на слой

	# Показывается только как баннер смерти при HP = 0
	hud_label = Label.new()  # Создаём метку сообщения о смерти
	hud_label.position = Vector2(360, 300)  # Позиция баннера смерти на экране
	hud_label.add_theme_font_size_override("font_size", 32)  # Размер шрифта сообщения о смерти
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.30))  # Красный цвет текста смерти
	hud_label.visible = false  # Скрываем баннер до гибели игрока
	canvas.add_child(hud_label)  # Добавляем метку на слой HUD

	controls_label = Label.new()  # Создаём метку списка управления
	controls_label.visible = false # Скрыта для чистоты экрана
	canvas.add_child(controls_label)  # Добавляем метку управления на слой

	combo_label = Label.new()  # Создаём метку старого счётчика комбо
	combo_label.visible = false # Скрыта — заменена 7-уровневой эмблемой ранга стиля в RadialHUD
	canvas.add_child(combo_label)  # Добавляем метку комбо на слой

	# Полоска здоровья босса (вверху по центру, видна во время боя с боссом)
	boss_label = Label.new()  # Создаём метку имени босса
	boss_label.position = Vector2(500, 18)  # Позиция имени босса
	boss_label.add_theme_font_size_override("font_size", 18)  # Размер шрифта имени босса
	boss_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.30))  # Красно-оранжевый цвет имени босса
	boss_label.visible = false  # Скрываем до входа на арену босса
	canvas.add_child(boss_label)  # Добавляем метку босса на слой

	boss_bar_bg = ColorRect.new()  # Создаём фон полоски HP босса
	boss_bar_bg.position = Vector2(490, 44)  # Позиция фона полоски HP
	boss_bar_bg.size = Vector2(480, 14)  # Размеры фона полоски HP
	boss_bar_bg.color = Color(0.12, 0.06, 0.06, 0.85)  # Тёмный полупрозрачный цвет фона
	boss_bar_bg.visible = false  # Скрываем до боя с боссом
	canvas.add_child(boss_bar_bg)  # Добавляем фон на слой HUD

	boss_bar_fill = ColorRect.new()  # Создаём заполнение полоски HP босса
	boss_bar_fill.position = Vector2(492, 46)  # Позиция заполнения внутри рамки
	boss_bar_fill.size = Vector2(476, 10)  # Размеры заполнения (полное HP)
	boss_bar_fill.color = Color(0.95, 0.22, 0.16)  # Ярко-красный цвет полоски HP
	boss_bar_fill.visible = false  # Скрываем до боя с боссом
	canvas.add_child(boss_bar_fill)  # Добавляем заполнение на слой HUD

	# Анимированная карточка достижения / открытия био-импланта (выезжает сверху)
	pickup_banner = PanelContainer.new()  # Создаём контейнер-панель для карточки
	pickup_banner.position = Vector2(360, -130)  # Стартовая позиция за верхним краем экрана
	pickup_banner.size = Vector2(560, 86)  # Фиксированный размер карточки
	pickup_banner.visible = false  # Скрываем карточку до активации
	var sb := StyleBoxFlat.new()  # Создаём стиль панели
	sb.bg_color = Color(0.05, 0.09, 0.10, 0.94)  # Тёмный полупрозрачный фон карточки
	sb.border_color = Color(0.28, 0.98, 0.62)  # Ярко-бирюзовый цвет рамки
	sb.set_border_width_all(2)  # Толщина рамки со всех сторон
	sb.set_corner_radius_all(10)  # Скругление углов панели
	sb.content_margin_left = 20; sb.content_margin_right = 20  # Горизонтальные внутренние отступы
	sb.content_margin_top = 12; sb.content_margin_bottom = 12  # Вертикальные внутренние отступы
	pickup_banner.add_theme_stylebox_override("panel", sb)  # Применяем стиль к панели карточки

	var hbox := HBoxContainer.new()  # Горизонтальный контейнер для иконки и текста
	hbox.add_theme_constant_override("separation", 16)  # Отступ между иконкой и текстом
	var badge := ColorRect.new()  # Цветной квадратный бейдж достижения
	badge.custom_minimum_size = Vector2(46, 46)  # Минимальный размер бейджа
	badge.color = Color(0.92, 0.18, 0.24)  # Малиново-красный цвет бейджа
	hbox.add_child(badge)  # Добавляем бейдж в строку

	var vbox := VBoxContainer.new()  # Вертикальный контейнер для заголовка и подзаголовка
	pickup_title = Label.new()  # Создаём метку заголовка достижения
	pickup_title.add_theme_font_size_override("font_size", 20)  # Размер шрифта заголовка
	pickup_title.add_theme_color_override("font_color", Color(0.38, 1.0, 0.68))  # Ярко-зелёный цвет заголовка
	pickup_sub = Label.new()  # Создаём метку описания достижения
	pickup_sub.add_theme_font_size_override("font_size", 14)  # Размер шрифта описания
	pickup_sub.add_theme_color_override("font_color", Color(0.84, 0.92, 0.88))  # Светлый цвет описания
	vbox.add_child(pickup_title)  # Добавляем заголовок в столбец
	vbox.add_child(pickup_sub)  # Добавляем описание в столбец
	hbox.add_child(vbox)  # Добавляем текстовый столбец в строку
	pickup_banner.add_child(hbox)  # Добавляем строку в панель карточки
	canvas.add_child(pickup_banner)  # Добавляем карточку на слой HUD

	crosshair = ColorRect.new()  # Создаём простой точечный прицел
	crosshair.size = Vector2(6, 6)  # Размер точки прицела
	crosshair.position = Vector2(637, 357)  # Позиция по центру экрана (1280×720)
	crosshair.color = Color(0.95, 1.0, 0.90, 0.85)  # Светло-зелёный цвет точки прицела
	crosshair.visible = (int(player.current_weapon) == 2)  # Показываем только если выбран АК (оружие 2)
	canvas.add_child(crosshair)  # Добавляем точку прицела на слой

	_on_stats_changed(player.hp, player.max_hp, player.bio_energy, player.max_bio_energy, player.ak_ammo_current, int(player.current_weapon))  # Первичная синхронизация всех значений HUD со стартовыми статами игрока


func _build_start_menu() -> void:  # Построение стартового меню с таблицей управления и кнопкой НАЧАТЬ
	var layer := CanvasLayer.new()  # Создаём отдельный слой интерфейса для меню
	layer.layer = 10  # Ставим слой меню поверх игрового HUD
	layer.process_mode = Node.PROCESS_MODE_ALWAYS  # Меню работает даже когда игра на паузе
	add_child(layer)  # Добавляем слой меню на сцену

	start_menu = ColorRect.new()  # Создаём затемнённый фон на весь экран
	start_menu.set_anchors_preset(Control.PRESET_FULL_RECT)  # Растягиваем фон на весь экран
	start_menu.color = Color(0.03, 0.05, 0.07, 0.78)  # Тёмный полупрозрачный цвет затемнения
	layer.add_child(start_menu)  # Добавляем фон на слой меню

	var center := CenterContainer.new()  # Центрирующий контейнер для карточки меню
	center.set_anchors_preset(Control.PRESET_FULL_RECT)  # Растягиваем контейнер на весь экран
	start_menu.add_child(center)  # Добавляем контейнер внутрь фона

	var card := PanelContainer.new()  # Создаём карточку стартового меню
	card.custom_minimum_size = Vector2(640, 0)  # Минимальная ширина карточки
	var csb := StyleBoxFlat.new()  # Создаём стиль карточки меню
	csb.bg_color = Color(0.06, 0.09, 0.12, 0.96)  # Тёмный фон карточки меню
	csb.border_color = Color(0.26, 0.95, 0.60)  # Изумрудная рамка карточки
	csb.set_border_width_all(2)  # Толщина рамки
	csb.set_corner_radius_all(12)  # Радиус скругления углов
	csb.content_margin_left = 36; csb.content_margin_right = 36  # Горизонтальные отступы внутри карточки
	csb.content_margin_top = 28; csb.content_margin_bottom = 28  # Вертикальные отступы внутри карточки
	card.add_theme_stylebox_override("panel", csb)  # Применяем стиль к карточке меню
	center.add_child(card)  # Добавляем карточку в центр

	var vb := VBoxContainer.new()  # Вертикальный контейнер для содержимого меню
	vb.add_theme_constant_override("separation", 14)  # Расстояние между блоками меню
	card.add_child(vb)  # Добавляем контейнер в карточку

	var title := Label.new()  # Создаём заголовок игры
	title.text = "AZRAIL"  # Текст заголовка
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER  # Выравниваем заголовок по центру
	title.add_theme_font_size_override("font_size", 50)  # Крупный размер шрифта заголовка
	title.add_theme_color_override("font_color", Color(0.92, 0.98, 0.95))  # Светлый цвет заголовка
	vb.add_child(title)  # Добавляем заголовок в меню

	var sub := Label.new()  # Создаём подзаголовок сектора
	sub.text = "SECTOR-01  ·  KRIOS BIOTICS"  # Текст подзаголовка
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER  # Выравниваем подзаголовок по центру
	sub.add_theme_font_size_override("font_size", 15)  # Размер шрифта подзаголовка
	sub.add_theme_color_override("font_color", Color(0.32, 0.95, 0.62))  # Зелёно-бирюзовый цвет подзаголовка
	vb.add_child(sub)  # Добавляем подзаголовок в меню

	var sep := ColorRect.new()  # Создаём тонкую линию-разделитель
	sep.custom_minimum_size = Vector2(0, 2)  # Высота линии-разделителя
	sep.color = Color(0.22, 0.34, 0.32, 0.85)  # Полупрозрачный цвет разделителя
	vb.add_child(sep)  # Добавляем разделитель в меню

	var hdr := Label.new()  # Создаём заголовок блока управления
	hdr.text = "УПРАВЛЕНИЕ"  # Текст заголовка блока
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER  # Выравниваем по центру
	hdr.add_theme_font_size_override("font_size", 18)  # Размер шрифта заголовка управления
	hdr.add_theme_color_override("font_color", Color(0.84, 0.92, 0.90))  # Светлый цвет заголовка управления
	vb.add_child(hdr)  # Добавляем заголовок управления в меню

	var keys_box := GridContainer.new()  # Создаём сетку для пар клавиша — действие
	keys_box.columns = 2  # Две колонки в сетке
	keys_box.add_theme_constant_override("h_separation", 28)  # Горизонтальный отступ между колонками
	keys_box.add_theme_constant_override("v_separation", 7)  # Вертикальный отступ между строками
	vb.add_child(keys_box)  # Добавляем сетку в меню

	var bindings: Array = [  # Таблица подсказок по управлению
		["WASD / Shift", "Ходьба / Бег"],  # Клавиши передвижения и бега
		["Space", "Прыжок (в воздухе у врага — Enemy Step!)"],  # Клавиша прыжка и Enemy Step
		["Ctrl / C / Alt", "Присед / Рывок-уклонение (отмена комбо)"],  # Клавиши приседа и рывка-уклонения
		["Q / СКМ", "Захват цели (Lock-On)"],  # Клавиши захвата цели (Lock-On)
		["1 / ЛКМ ×5", "Сабля: комбо ×5 (5-й удар — казнь в голову)"],  # Базовое комбо саблей и казнь
		["ЛКМ, ЛКМ, пауза, ЛКМ", "Million Stab (шквал уколов!)"],  # Спецприём Million Stab
		["W + ПКМ", "Stinger (молниеносный выпад-таран)"],  # Спецприём Stinger
		["ПКМ (удерж.)", "High Time (подброс врага + прыжок следом)"],  # Подброс High Time
		["В воздухе: ЛКМ / ПКМ", "Air Rave ×3 / Helm Breaker (удар вниз)"],  # Воздушные атаки Air Rave и Helm Breaker
		["2 (в любой момент)", "Мгновенный свич на Калаш (жонглирование!)"],  # Мгновенное переключение на АК
		["V / F / R", "Насмешка / Био-лечение / Начать заново"],  # Насмешка, био-лечение и перезапуск
	]  # Закрываем массив привязок клавиш
	for pair in bindings:  # Заполняем сетку парами меток
		var kl := Label.new()  # Создаём метку с клавишами
		kl.text = pair[0]  # Записываем текст клавиш
		kl.add_theme_font_size_override("font_size", 15)  # Размер шрифта клавиш
		kl.add_theme_color_override("font_color", Color(0.35, 0.98, 0.66))  # Ярко-зелёный цвет клавиш
		kl.custom_minimum_size = Vector2(140, 0)  # Минимальная ширина колонки клавиш
		keys_box.add_child(kl)  # Добавляем метку клавиш в сетку

		var dl := Label.new()  # Создаём метку с описанием действия
		dl.text = pair[1]  # Записываем текст описания
		dl.add_theme_font_size_override("font_size", 15)  # Размер шрифта описания
		dl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.92))  # Светло-серый цвет описания
		keys_box.add_child(dl)  # Добавляем метку описания в сетку

	var spacer := Control.new()  # Создаём небольшой вертикальный отступ перед кнопкой
	spacer.custom_minimum_size = Vector2(0, 6)  # Высота отступа
	vb.add_child(spacer)  # Добавляем отступ в меню

	var btn := Button.new()  # Создаём кнопку старта игры
	btn.text = "НАЧАТЬ"  # Текст на кнопке
	btn.custom_minimum_size = Vector2(280, 54)  # Минимальный размер кнопки
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # Центрируем кнопку по горизонтали
	btn.add_theme_font_size_override("font_size", 24)  # Размер шрифта кнопки
	var bsb := StyleBoxFlat.new()  # Создаём обычный стиль кнопки
	bsb.bg_color = Color(0.16, 0.68, 0.42)  # Зелёный цвет фона кнопки
	bsb.set_corner_radius_all(8)  # Скругление углов кнопки
	var bsb_h := StyleBoxFlat.new()  # Создаём стиль кнопки при наведении/нажатии
	bsb_h.bg_color = Color(0.24, 0.85, 0.54)  # Более яркий зелёный цвет при наведении
	bsb_h.set_corner_radius_all(8)  # Скругление углов кнопки при наведении
	btn.add_theme_stylebox_override("normal", bsb)  # Назначаем стиль обычного состояния
	btn.add_theme_stylebox_override("hover", bsb_h)  # Назначаем стиль при наведении
	btn.add_theme_stylebox_override("pressed", bsb_h)  # Назначаем стиль при нажатии
	btn.add_theme_color_override("font_color", Color(0.03, 0.06, 0.05))  # Тёмный контрастный цвет текста на кнопке
	btn.pressed.connect(_on_start_pressed)  # Подключаем обработчик нажатия кнопки
	vb.add_child(btn)  # Добавляем кнопку в меню
	btn.grab_focus()  # Передаём фокус кнопке для запуска с Enter


func _on_start_pressed() -> void:  # Обработчик запуска игры из стартового меню
	if game_started:  # Защита от повторного запуска
		return  # Выходим, если игра уже запущена
	game_started = true  # Помечаем игру как начатую
	if start_menu:  # Если объект стартового меню существует
		start_menu.visible = false  # Скрываем стартовое меню
	get_tree().paused = false  # Снимаем паузу с дерева сцены
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # Захватываем курсор мыши для управления камерой


func _spawn_sector_enemies() -> void:  # Спавн врагов и босса по всему сектору
	# Расставляем врагов по многоуровневому комплексу (R2..R10, верхний ярус и двор босса)
	# Классы: 0=BRAWLER, 1=LEAPER (прыгун с ножом), 2=GUNNER (АК/дробовик), 3=ELITE (редкая плазма)
	var spawns: Array = [  # Массив точек спавна [позиция, класс]
		[Vector3( 1.5, 0.2,  -4.0), 0],   # R2: Техническая развилка (боец)
		[Vector3(16.0, 0.2,  -4.0), 1],   # R3: Био-лаборатория, восток перед ставнями (прыгун)
		[Vector3(28.0, 0.2,  -4.0), 2],   # R3: Стрелок за ставнями
		[Vector3(44.0, 0.2,   0.0), 1],   # R4: Основание атриума реактора (прыгун)
		[Vector3(44.0, 3.2, -26.0), 2],   # R5: Верхний переходной мостик (стрелок)
		[Vector3(41.0, 3.2, -46.0), 3],   # R6: Верхний узел — редкий элитный враг с плазмой
		[Vector3(48.0, 3.2, -50.0), 1],   # R6: Прыгун
		[Vector3(16.5, 0.2, -48.0), 2],   # R7: Основание крио-лестницы (стрелок)
		[Vector3( 3.0, 0.2, -48.0), 0],   # R8: Ядро био-печи (боец)
		[Vector3(-3.0, 0.2, -70.0), 1],   # R9: Исследовательский отсек (прыгун)
		[Vector3( 3.5, 0.2, -72.0), 2],  # R9: Исследовательский отсек (стрелок)
		[Vector3(-4.0, 0.2, -92.0), 1],   # R10: Предбоссный вестибюль (прыгун)
		[Vector3( 4.0, 0.2, -92.0), 2],  # R10: Предбоссный вестибюль (стрелок)
		[Vector3( 0.0, 0.2, -96.0), 3],   # R10: Редкий элитный страж перед боссом
	]  # Закрываем массив точек спавна
	for item in spawns:  # Проходим по каждой точке спавна
		var e: CharacterBody3D = ENEMY_SCRIPT.new()  # Создаём экземпляр врага
		e.bot_class = item[1]  # Назначаем класс робота
		e.position = item[0]  # Ставим врага на заданные координаты
		e.target = player  # Указываем игрока как цель
		e.died.connect(_on_enemy_died)  # Подписываемся на сигнал смерти врага
		e.robot_shot.connect(_on_robot_shot)  # Подписываемся на выстрелы врага для отрисовки трассеров
		add_child(e)  # Добавляем врага на сцену
		enemies_alive += 1  # Увеличиваем счётчик живых врагов

	# Первый босс ждёт в открытом сумеречном дворе
	var boss: CharacterBody3D = ENEMY_SCRIPT.new()  # Создаём экземпляр босса
	boss.is_boss = true  # Помечаем врага как босса
	boss.boss_name = "БОСС: ОХРАННИК-ПЕРЕРЫВЩИК KB-04"  # Задаём отображаемое имя босса
	boss.position = Vector3(0.0, 0.2, -134.0)  # Позиция босса во дворе
	boss.target = player  # Указываем игрока как цель босса
	boss.died.connect(_on_enemy_died)  # Подписываемся на смерть босса
	boss.boss_hp_changed.connect(_on_boss_hp_changed)  # Подписываемся на изменение HP босса
	boss.robot_shot.connect(_on_robot_shot)  # Подписываемся на выстрелы босса
	add_child(boss)  # Добавляем босса на сцену
	boss_ref = boss  # Сохраняем ссылку на босса
	enemies_alive += 1  # Учитываем босса в счётчике живых врагов
	_on_boss_hp_changed(boss.max_hp, boss.max_hp, boss.boss_name)  # Инициализируем полоску здоровья босса


func _spawn_wave(count: int) -> void:  # Спавн дополнительной волны врагов
	for i in count:  # Создаём указанное количество врагов
		var e: CharacterBody3D = ENEMY_SCRIPT.new()  # Создаём экземпляр врага
		var x: float = -5.5 + (i % 4) * 3.6  # Вычисляем X-координату в ряду по 4 врага
		var z: float = -22.0 - (i / 4) * 4.5  # Вычисляем Z-координату по глубине рядов
		e.position = Vector3(x, 0.2, z)  # Устанавливаем позицию врага
		e.target = player  # Указываем игрока как цель
		e.died.connect(_on_enemy_died)  # Подписываемся на смерть врага
		add_child(e)  # Добавляем врага на сцену
		enemies_alive += 1  # Увеличиваем счётчик живых врагов


func _on_enemy_died(e: Node3D) -> void:  # Обработка гибели врага или босса
	enemies_alive -= 1  # Уменьшаем число живых врагов
	kills += 1  # Увеличиваем счётчик убийств
	if "is_boss" in e and e.is_boss:  # Если погиб именно босс
		boss_ref = null  # Сбрасываем ссылку на босса
		if boss_label: boss_label.visible = false  # Скрываем имя босса
		if boss_bar_bg: boss_bar_bg.visible = false  # Скрываем фон полоски HP босса
		if boss_bar_fill: boss_bar_fill.visible = false  # Скрываем заполнение полоски HP босса
		_spawn_bio_implant_drop(e.global_position + Vector3(0.0, 1.0, 0.0))  # Создаём выпадение био-импланта на месте гибели босса
	elif enemies_alive <= 0:  # Иначе если все обычные враги уничтожены
		wave += 1  # Переходим к следующей волне
		_spawn_wave(min(3 + wave, 7))  # Спавним новую волну (от 4 до 7 врагов)
	_on_stats_changed(player.hp, player.max_hp, player.bio_energy, player.max_bio_energy, player.ak_ammo_current, int(player.current_weapon))  # Обновляем счётчики волн и убийств в HUD


func _on_boss_hp_changed(hp: float, max_hp: float, bname: String) -> void:  # Обновление полоски здоровья и имени босса
	if boss_label:  # Если метка имени босса существует
		boss_label.text = bname  # Обновляем текст имени босса
		boss_label.visible = hp > 0.0  # Показываем метку, пока HP больше 0
	if boss_bar_bg:  # Если существует фон полоски
		boss_bar_bg.visible = hp > 0.0  # Показываем фон, пока босс жив
	if boss_bar_fill:  # Если существует заполнение полоски
		boss_bar_fill.visible = hp > 0.0  # Показываем заполнение, пока босс жив
		boss_bar_fill.size.x = 476.0 * clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)  # Масштабируем ширину полоски пропорционально доле оставшегося HP


func _show_achievement(title: String, subtitle: String) -> void:  # Запуск показа карточки достижения
	if pickup_title: pickup_title.text = title  # Устанавливаем текст заголовка карточки
	if pickup_sub: pickup_sub.text = subtitle  # Устанавливаем текст подзаголовка карточки
	pickup_banner_timer = 5.2  # Ставим длительность показа (5.2 с)
	pickup_banner_progress = 0.0  # Сбрасываем прогресс анимации выезда
	if pickup_banner:  # Если панель карточки существует
		pickup_banner.visible = true  # Делаем карточку видимой


func _spawn_bio_implant_drop(pos: Vector3) -> void:  # Создание выпадающего пульсирующего биомеханического сердца босса
	# Детализированное био-сердце: две алые доли, нижняя верхушка, стальной клапан аорты и био-вены
	implant_pickup = Node3D.new()  # Создаём корневой узел пикапа
	implant_pickup.position = pos  # Помещаем сердце в указанную точку

	var m_flesh := StandardMaterial3D.new()  # Создаём материал органической ткани
	m_flesh.albedo_color = Color(0.88, 0.14, 0.18)  # Тёмно-красный цвет ткани
	m_flesh.roughness = 0.32  # Гладкая влажная шероховатость
	m_flesh.emission_enabled = true  # Включаем свечение ткани
	m_flesh.emission = Color(0.85, 0.12, 0.16)  # Алый цвет свечения
	m_flesh.emission_energy_multiplier = 2.4  # Интенсивность свечения сердца

	var m_steel := StandardMaterial3D.new()  # Создаём материал стали для клапана
	m_steel.albedo_color = Color(0.28, 0.32, 0.36)  # Тёмно-стальной цвет
	m_steel.metallic = 0.90; m_steel.roughness = 0.25  # Высокая металличность и низкая шероховатость

	var m_vein := StandardMaterial3D.new()  # Создаём светящийся материал био-вен
	m_vein.albedo_color = Color(0.25, 1.0, 0.62)  # Ярко-зелёный био-цвет
	m_vein.emission_enabled = true; m_vein.emission = Color(0.22, 0.98, 0.56); m_vein.emission_energy_multiplier = 5.0  # Включаем яркое изумрудное свечение вен

	# Левая и правая верхние доли сердца
	for sx in [-0.15, 0.15]:  # Создаём обе симметричные доли
		var lobe := MeshInstance3D.new(); var sm := SphereMesh.new()  # Создаём меш и сферу доли
		sm.radius = 0.21; sm.height = 0.42  # Задаём радиус и высоту сферы
		lobe.mesh = sm; lobe.position = Vector3(sx, 0.12, 0.0); lobe.material_override = m_flesh  # Назначаем меш, позицию и материал доли
		implant_pickup.add_child(lobe)  # Добавляем долю к корню сердца
	# Нижняя сужающаяся верхушка сердца (перевёрнутый конус)
	var apex := MeshInstance3D.new(); var am := CylinderMesh.new()  # Создаём меш и конус верхушки
	am.top_radius = 0.29; am.bottom_radius = 0.04; am.height = 0.42  # Задаём верхний/нижний радиусы и высоту конуса
	apex.mesh = am; apex.position = Vector3(0.0, -0.14, 0.0); apex.material_override = m_flesh  # Назначаем меш, смещаем вниз и применяем материал ткани
	implant_pickup.add_child(apex)  # Добавляем верхушку к сердцу
	# Металлические клапаны аорты и био-кольцо
	var aorta := MeshInstance3D.new(); var cm := CylinderMesh.new()  # Создаём меш и цилиндр аорты
	cm.top_radius = 0.075; cm.bottom_radius = 0.085; cm.height = 0.24  # Задаём размеры цилиндра аорты
	aorta.mesh = cm; aorta.position = Vector3(0.02, 0.36, 0.0); aorta.material_override = m_steel  # Ставим аорту сверху и применяем материал стали
	implant_pickup.add_child(aorta)  # Добавляем аорту к сердцу
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new()  # Создаём меш и тор светящегося био-кольца
	tm.inner_radius = 0.27; tm.outer_radius = 0.32  # Внутренний и внешний радиусы кольца
	ring.mesh = tm; ring.position = Vector3(0.0, 0.02, 0.0); ring.material_override = m_vein  # Помещаем кольцо вокруг середины сердца с материалом вен
	implant_pickup.add_child(ring)  # Добавляем кольцо к сердцу

	var l := OmniLight3D.new()  # Создаём точечный источник света внутри сердца
	l.light_color = Color(1.0, 0.22, 0.28)  # Красный цвет подсветки вокруг дропа
	l.light_energy = 3.8  # Яркость источника света
	l.omni_range = 8.5  # Дальность освещения
	implant_pickup.add_child(l)  # Добавляем свет к сердцу
	add_child(implant_pickup)  # Добавляем готовое сердце на сцену

	_show_achievement(  # Показываем уведомление о победе над боссом
		"БОСС ПОВЕРЖЕН: ОХРАННИК KB-04",  # Заголовок уведомления о победе
		"Подойди к пульсирующему био-сердцу, чтобы забрать имплант!"  # Подсказка подойти к био-сердцу
	)  # Закрываем вызов _show_achievement


func _on_slash_started(step: int, is_heavy: bool) -> void:  # Обработка простого взмаха саблей (цвет и наклон дуги)
	if not slash_arc:  # Если меш дуги ещё не создан — выходим
		return  # Ранний выход
	slash_arc.visible = true  # Делаем дугу взмаха видимой
	slash_duration = 0.26 if is_heavy else 0.16  # Увеличиваем длительность для тяжёлого удара
	slash_timer = slash_duration  # Запускаем таймер анимации дуги
	if is_heavy:  # Стиль дуги для тяжёлого удара
		slash_mat.albedo_color = Color(1.0, 0.42, 0.25, 0.95)  # Огненно-оранжевый цвет дуги
		slash_mat.emission = Color(1.0, 0.32, 0.15)  # Цвет свечения тяжёлого удара
		slash_arc.rotation = Vector3(0.18, 0.0, 0.35)  # Наклон дуги для тяжёлого удара
	elif step == 1:  # Стиль для 1-го шага комбо
		slash_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.9)  # Изумрудно-зелёный цвет
		slash_mat.emission = Color(0.25, 1.0, 0.58)  # Цвет свечения 1-го шага
		slash_arc.rotation = Vector3(0.08, 0.0, -0.22)  # Диагональный наклон справа налево
	elif step == 2:  # Стиль для 2-го шага комбо
		slash_mat.albedo_color = Color(0.32, 1.0, 0.72, 0.9)  # Бирюзово-зелёный цвет
		slash_mat.emission = Color(0.28, 1.0, 0.65)  # Цвет свечения 2-го шага
		slash_arc.rotation = Vector3(-0.08, 0.0, 0.28)  # Обратный диагональный наклон
	else:  # Стиль для остальных/финальных шагов
		slash_mat.albedo_color = Color(0.55, 1.0, 0.45, 0.95)  # Ярко-салатовый цвет
		slash_mat.emission = Color(0.45, 1.0, 0.35)  # Цвет свечения финального удара
		slash_arc.rotation = Vector3(0.32, 0.0, 0.0)  # Почти горизонтальный срез с лёгким наклоном


func _on_head_impaled(world_pos: Vector3) -> void:  # Эффект пробития головы био-робота
	# Взрыв искр прямо в черепе био-робота
	for i in 14:  # Создаём 14 искр разного цвета
		var spark := MeshInstance3D.new()  # Создаём меш искры
		var bm := BoxMesh.new()  # Создаём вытянутую коробку для искры
		bm.size = Vector3(0.08, 0.08, 0.28)  # Тонкие вытянутые размеры искры
		spark.mesh = bm  # Назначаем геометрию искры
		var mat := StandardMaterial3D.new()  # Создаём светящийся материал искры
		var is_bio: bool = (i % 2 == 0)  # Чередуем зелёные био-искры и оранжевые
		mat.albedo_color = Color(0.35, 1.0, 0.65) if is_bio else Color(1.0, 0.35, 0.12)  # Задаём цвет искры
		mat.emission_enabled = true  # Включаем свечение искры
		mat.emission = mat.albedo_color  # Цвет свечения совпадает с основным
		mat.emission_energy_multiplier = 7.0  # Высокая яркость свечения
		spark.material_override = mat  # Применяем материал к искре
		add_child(spark)  # Добавляем искру на сцену
		spark.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), randf_range(-0.18, 0.24), randf_range(-0.22, 0.22))  # Разбрасываем искры вокруг точки попадания
		spark.rotation = Vector3(randf_range(-1.5, 1.5), randf_range(-3.1, 3.1), 0.0)  # Случайная ориентация искр
		tracers.append({"node": spark, "time": 0.26})  # Регистрируем искру в массиве автоудаления


func _on_robot_shot(origin: Vector3, end_pos: Vector3, col: Color) -> void:  # Отрисовка луча/трассера выстрела вражеского робота
	var dist: float = origin.distance_to(end_pos)  # Вычисляем длину луча между точками
	if dist < 0.2:  # Пропускаем слишком короткие выстрелы
		return  # Ранний выход
	var beam := MeshInstance3D.new()  # Создаём меш луча
	var cyl := CylinderMesh.new()  # Создаём тонкий цилиндр
	cyl.top_radius = 0.036  # Верхний радиус луча
	cyl.bottom_radius = 0.036  # Нижний радиус луча
	cyl.height = dist  # Длина цилиндра равна дистанции выстрела
	beam.mesh = cyl  # Назначаем геометрию лучу
	var tmat := StandardMaterial3D.new()  # Создаём светящийся материал луча
	tmat.albedo_color = col  # Цвет трассера задаётся врагом
	tmat.emission_enabled = true  # Включаем свечение луча
	tmat.emission = col  # Цвет свечения трассера
	tmat.emission_energy_multiplier = 6.5  # Яркость свечения трассера
	beam.material_override = tmat  # Применяем материал к лучу
	add_child(beam)  # Добавляем луч на сцену
	beam.global_position = (origin + end_pos) * 0.5  # Ставим центр луча посередине отрезка
	beam.look_at(end_pos, Vector3.UP)  # Ориентируем луч к конечной точке
	beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)  # Поворачиваем ось Y цилиндра вдоль направления выстрела
	tracers.append({"node": beam, "time": 0.11})  # Регистрируем трассер с коротким временем жизни (0.11 с)


func _on_ak_fired(origin: Vector3, end_pos: Vector3, hit: bool) -> void:  # Обработка визуальных эффектов выстрела из АК игрока
	muzzle_flash.global_position = origin  # Переносим дульную вспышку к текущему положению ствола
	muzzle_flash.visible = true  # Показываем дульную вспышку
	muzzle_timer = 0.055  # Длительность видимости вспышки (0.055 с)

	# Искры физического попадания пули в стену или робота
	if hit:  # Если пуля попала в препятствие или врага
		for i in 4:  # Создаём 4 искры попадания
			var sp := MeshInstance3D.new()  # Создаём меш искры
			var bm := BoxMesh.new(); bm.size = Vector3(0.035, 0.035, 0.14)  # Создаём маленькую вытянутую коробку искры
			sp.mesh = bm  # Назначаем геометрию искры
			var sm := StandardMaterial3D.new()  # Создаём светящийся материал искры
			sm.albedo_color = Color(1.0, 0.82, 0.32)  # Золотисто-жёлтый цвет искры
			sm.emission_enabled = true; sm.emission = Color(1.0, 0.68, 0.18); sm.emission_energy_multiplier = 7.0  # Включаем яркое свечение искры
			sp.material_override = sm  # Применяем материал к искре
			add_child(sp)  # Добавляем искру на сцену
			sp.global_position = end_pos + Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))  # Небольшой разброс вокруг точки попадания
			sp.rotation = Vector3(randf_range(-1.5, 1.5), randf_range(-3.1, 3.1), 0.0)  # Случайный поворот искры
			tracers.append({"node": sp, "time": 0.12})  # Регистрируем искру на удаление через 0.12 с

	# Быстрый жёлтый светящийся луч-трассер
	var dist: float = origin.distance_to(end_pos)  # Вычисляем длину трассера
	if dist < 0.2:  # Пропускаем слишком короткую дистанцию
		return  # Ранний выход
	var tracer := MeshInstance3D.new()  # Создаём меш трассера
	var cyl := CylinderMesh.new()  # Создаём тонкий цилиндр
	cyl.top_radius = 0.025  # Верхний радиус трассера
	cyl.bottom_radius = 0.025  # Нижний радиус трассера
	cyl.height = dist  # Высота цилиндра равна длине полёта пули
	tracer.mesh = cyl  # Назначаем цилиндр мешу трассера
	var tmat := StandardMaterial3D.new()  # Создаём материал трассера
	tmat.albedo_color = Color(1.0, 0.9, 0.45)  # Ярко-жёлтый цвет трассера
	tmat.emission_enabled = true  # Включаем свечение трассера
	tmat.emission = Color(1.0, 0.78, 0.25)  # Тёплый оранжево-жёлтый цвет свечения
	tmat.emission_energy_multiplier = 6.0  # Яркость свечения трассера
	tracer.material_override = tmat  # Применяем материал к трассеру
	add_child(tracer)  # Добавляем трассер на сцену
	var mid: Vector3 = (origin + end_pos) * 0.5  # Вычисляем середину отрезка выстрела
	tracer.global_position = mid  # Ставим трассер в середину отрезка
	tracer.look_at(end_pos, Vector3.UP)  # Направляем трассер к цели
	tracer.rotate_object_local(Vector3.RIGHT, PI * 0.5)  # Поворачиваем ось Y цилиндра по линии выстрела
	tracers.append({"node": tracer, "time": 0.06})  # Регистрируем трассер на удаление через 0.06 с


func _on_slash_styled(move_id: String) -> void:  # Стилизованные визуальные эффекты конкретных приёмов сабли
	if not slash_arc:  # Если меш дуги ещё не создан — выходим
		return  # Ранний выход
	slash_arc.visible = true  # Включаем отображение дуги взмаха
	match move_id:  # Выбираем параметры эффекта по ID приёма
		"light_1":  # Первый лёгкий удар
			slash_duration = 0.16  # Длительность дуги (0.16 с)
			slash_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.92)  # Зелёный полупрозрачный цвет
			slash_mat.emission = Color(0.25, 1.0, 0.58)  # Зелёное свечение
			slash_arc.rotation = Vector3(0.08, 0.0, -0.38)  # Наклон дуги первого удара
		"light_2":  # Второй лёгкий удар
			slash_duration = 0.16  # Длительность дуги (0.16 с)
			slash_mat.albedo_color = Color(0.32, 1.0, 0.78, 0.92)  # Бирюзово-зелёный цвет
			slash_mat.emission = Color(0.28, 1.0, 0.72)  # Бирюзовое свечение
			slash_arc.rotation = Vector3(-0.08, 0.0, 0.42)  # Обратный наклон дуги
		"light_3":  # Третий лёгкий удар
			slash_duration = 0.24  # Длительность дуги (0.24 с)
			slash_mat.albedo_color = Color(0.55, 1.0, 0.45, 0.95)  # Ярко-салатовый цвет
			slash_mat.emission = Color(0.45, 1.0, 0.35)  # Салатовое свечение
			slash_arc.rotation = Vector3(0.0, 0.0, 0.0)  # Строго горизонтальный взмах
		"light_4":  # Четвёртый лёгкий удар
			slash_duration = 0.24  # Длительность дуги (0.24 с)
			slash_mat.albedo_color = Color(1.0, 0.52, 0.22, 0.96)  # Оранжевый цвет предфинального удара
			slash_mat.emission = Color(1.0, 0.40, 0.16)  # Оранжевое свечение
			slash_arc.rotation = Vector3(0.04, 0.0, 0.06)  # Лёгкий наклон дуги
		"stinger":  # Выпад-таран Stinger
			if slash_arc: slash_arc.visible = false  # Скрываем дугу взмаха
			if thrust_spear:  # Если создан колющий луч выпада
				thrust_spear.visible = true  # Показываем колющий луч
				thrust_spear.position = Vector3(0.16, 1.24, 2.05)  # Выдвигаем луч далеко вперёд
				thrust_spear.rotation = Vector3(PI * 0.5, 0.0, 0.0)  # Выравниваем луч горизонтально вдоль +Z
				thrust_mat.albedo_color = Color(0.24, 0.92, 1.0, 0.92)  # Ярко-голубой цвет луча
				thrust_mat.emission = Color(0.18, 0.85, 1.0)  # Голубое свечение луча
				thrust_duration = 0.28  # Длительность эффекта Stinger
				thrust_timer = thrust_duration  # Запускаем таймер луча выпада
			return  # Завершаем ветку Stinger без запуска дуги
		"high_time":  # Подбрасывающий удар High Time
			slash_duration = 0.22  # Длительность дуги (0.22 с)
			slash_mat.albedo_color = Color(0.48, 1.0, 0.36, 0.85)  # Ярко-зелёный цвет подброса
			slash_mat.emission = Color(0.38, 1.0, 0.28)  # Свечение подброса
			slash_arc.position = Vector3(0.0, 1.28, 1.05)  # Поднимаем дугу немного выше
			slash_arc.rotation = Vector3(0.0, 0.0, PI * 0.48)  # Ставим дугу почти вертикально
		"million_stab":  # Серия быстрых уколов Million Stab
			if slash_arc: slash_arc.visible = false  # Скрываем дугу взмаха
			if thrust_spear:  # Если создан колющий луч
				thrust_spear.visible = true  # Показываем колющий луч
				thrust_spear.position = Vector3(0.16 + randf_range(-0.22, 0.22), 1.22 + randf_range(-0.18, 0.18), 1.80)  # Случайный небольшой разброс позиции каждого укола
				thrust_spear.rotation = Vector3(PI * 0.5 + randf_range(-0.08, 0.08), randf_range(-0.14, 0.14), 0.0)  # Случайный угол каждого быстрого укола
				thrust_mat.albedo_color = Color(0.36, 1.0, 0.90, 0.86)  # Светло-бирюзовый цвет укола
				thrust_mat.emission = Color(0.26, 1.0, 0.84)  # Яркое бирюзовое свечение
				thrust_duration = 0.09  # Короткая длительность вспышки укола
				thrust_timer = thrust_duration  # Запускаем таймер луча выпада
			return  # Завершаем ветку Million Stab
		"air_rave_1", "air_rave_2", "air_rave_3":  # Воздушные удары Air Rave (1..3)
			slash_duration = 0.16  # Длительность воздушной дуги
			slash_mat.albedo_color = Color(0.55, 1.0, 0.62, 0.94)  # Светло-зелёный цвет
			slash_mat.emission = Color(0.42, 1.0, 0.52)  # Свечение воздушного удара
			slash_arc.rotation = Vector3(0.22, 0.0, -0.62 if move_id == "air_rave_1" else (0.62 if move_id == "air_rave_2" else 0.0))  # Угол дуги зависит от номера шага Air Rave
		"helm_breaker", "helm_breaker_impact":  # Падающий удар Helm Breaker и его приземление
			slash_duration = 0.28  # Длительность дуги удара (0.28 с)
			slash_mat.albedo_color = Color(1.0, 0.38, 0.16, 0.98)  # Огненно-красный цвет
			slash_mat.emission = Color(1.0, 0.32, 0.12)  # Огненное свечение
			slash_arc.rotation = Vector3(0.0, 0.0, PI * 0.5 if move_id == "helm_breaker" else 0.0)  # Вертикальная дуга в полёте, горизонтальная при ударе о землю
		"finisher":  # Финальный добивающий удар (казнь)
			slash_duration = 0.30  # Увеличенная длительность дуги (0.30 с)
			slash_mat.albedo_color = Color(1.0, 0.28, 0.24, 0.96)  # Ярко-алый цвет финишера
			slash_mat.emission = Color(1.0, 0.24, 0.18)  # Алое свечение
			slash_arc.rotation = Vector3(0.12, 0.0, 0.0)  # Слегка наклонённый мощный срез
	slash_timer = slash_duration  # Запускаем таймер анимации дуги взмаха


func _on_impact_burst(world_pos: Vector3, col: Color, count: int) -> void:  # Универсальный взрыв искр в точке попадания
	for i in count:  # Создаём заданное количество искр
		var spark := MeshInstance3D.new()  # Создаём меш искры
		var bm := BoxMesh.new()  # Создаём коробку искры
		bm.size = Vector3(0.055, 0.055, randf_range(0.16, 0.32))  # Случайная длина искры
		spark.mesh = bm  # Назначаем геометрию искре
		var mat := StandardMaterial3D.new()  # Создаём светящийся материал искры
		mat.albedo_color = col  # Задаём переданный цвет
		mat.emission_enabled = true  # Включаем свечение искры
		mat.emission = col  # Цвет свечения совпадает с цветом искры
		mat.emission_energy_multiplier = 7.5  # Высокая яркость свечения
		spark.material_override = mat  # Применяем материал к искре
		add_child(spark)  # Добавляем искру на сцену
		spark.global_position = world_pos + Vector3(randf_range(-0.24, 0.24), randf_range(-0.18, 0.24), randf_range(-0.24, 0.24))  # Случайное смещение вокруг точки удара
		spark.rotation = Vector3(randf_range(-1.5, 1.5), randf_range(-3.1, 3.1), 0.0)  # Случайное вращение искры
		tracers.append({"node": spark, "time": randf_range(0.12, 0.24)})  # Регистрируем искру со случайным временем жизни


func _on_style_changed(rank: String, title: String, tier_progress: float, move_name: String, count: int, is_rank_up: bool) -> void:  # Передача данных ранга стиля в RadialHUD
	if radial_hud:  # Если радиальный HUD создан
		radial_hud.update_style(rank, title, tier_progress, move_name, count, is_rank_up)  # Обновляем эмблему и шкалу стиля


func _on_lock_on_changed(tgt: Node3D) -> void:  # Обработка смены цели захвата Lock-On
	locked_enemy_ref = tgt  # Сохраняем ссылку на захваченного врага


func _on_fov_kick(amount: float) -> void:  # Обработка динамического пинка FOV
	fov_offset = maxf(fov_offset, amount)  # Усиливаем смещение FOV, выбирая максимум


func _on_camera_shake(intensity: float) -> void:  # Обработка запроса тряски камеры
	shake_amount = maxf(shake_amount, intensity)  # Усиливаем тряску камеры, выбирая максимум


func _on_enemy_hit(_target: Node, _dmg: float, _source: String) -> void:  # Обработчик попадания по врагу (заглушка для расширения)
	pass  # Действия пока не требуются


func _on_combo_changed(count: int, rank: String) -> void:  # Обновление устаревшей текстовой метки комбо
	if not combo_label:  # Выходим, если метки комбо нет
		return  # Ранний выход
	if count <= 1:  # Прячем текст для серии из 0–1 удара
		combo_label.text = ""  # Очищаем текст
	else:  # Для серии от 2 ударов
		combo_label.text = "%s  x%d" % [rank, count]  # Форматируем ранг и множитель комбо
		var col := Color(0.45, 1.0, 0.68)  # Базовый цвет ранга
		if rank == "S": col = Color(1.0, 0.35, 0.28)  # Красный цвет для ранга S
		elif rank == "A": col = Color(1.0, 0.72, 0.25)  # Оранжевый цвет для ранга A
		elif rank == "B": col = Color(0.95, 0.95, 0.40)  # Жёлтый цвет для ранга B
		combo_label.add_theme_color_override("font_color", col)  # Применяем цвет шрифта к метке комбо


func _on_stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, ammo: int, weapon_id: int) -> void:  # Обновление показателей игрока в HUD и баннера смерти
	if crosshair:  # Если старый прицел существует
		crosshair.visible = false # Скрыт — заменён динамическим 4-штриховым тактическим прицелом в RadialHUD
	if radial_hud:  # Если радиальный HUD существует
		radial_hud.update_values(hp, max_hp, energy, max_energy, ammo, weapon_id, wave, kills)  # Передаём HP, энергию, патроны, оружие, волну и убийства
	if hud_label:  # Если метка баннера смерти существует
		if hp <= 0.0:  # Если здоровье упало до 0
			hud_label.text = "АЗРАИЛ ПОГИБ   |   НАЖМИ [R] ЧТОБЫ НАЧАТЬ ЗАНОВО"  # Показываем сообщение о смерти и подсказку перезапуска
			hud_label.visible = true  # Делаем баннер смерти видимым
		else:  # Если игрок жив
			hud_label.visible = false  # Скрываем баннер смерти

# weapon_manager.gd
extends Node3D
class_name WeaponManager

# ==============================================================================
# 💡 1. ЭКСПОРТЫ
# ==============================================================================
@export var anim_tree: AnimationTree
@export var hitbox_sync: WeaponHitboxSync
@export var camera_shaker: Node3D
@export var weapon_slot: BoneAttachment3D 
@export var sword1_data: WeaponData
@export var sword2_data: WeaponData

# ==============================================================================
# 💡 2. ВНУТРЕННИЕ ПЕРЕМЕННЫЕ
# ==============================================================================
var root_playback: AnimationNodeStateMachinePlayback
var armed_playback: AnimationNodeStateMachinePlayback

const INPUT_ATTACK = "attack"
const INPUT_WEAPON_1 = "weapon_1"
const INPUT_WEAPON_2 = "weapon_2"
const INPUT_WEAPON_3 = "weapon_3"

# 💡 ИЗМЕНЕНО: Новая система отслеживания
var current_weapon_data: WeaponData = null # Что СЕЙЧАС в руках
var current_weapon_node = null            # 3D-модель в руках
var queued_weapon_data: WeaponData = null  # Что мы ХОТИМ экипировать

var can_combo: bool = false
var attack_buffered: bool = false
var current_combo_step: int = 0 

# ==============================================================================
# 💡 3. ОСНОВНЫЕ ФУНКЦИИ GODOT
# ==============================================================================

func _ready() -> void:
	await get_tree().process_frame
	root_playback = anim_tree.get("parameters/playback")
	armed_playback = anim_tree.get("parameters/Armed_Stance/playback")

func _process(_delta: float) -> void:
	if armed_playback == null:
		if root_playback.get_current_node() == "Armed_Stance":
			armed_playback = anim_tree.get("parameters/Armed_Stance/playback")
		else:
			_read_input()
			return
	if root_playback.get_current_node() != "Armed_Stance":
		armed_playback = null
		return
	var current_state = armed_playback.get_current_node()
	if current_state == "Sword_Idle":
		if current_combo_step != 0:
			_reset_combo_state()
		if attack_buffered:
			try_attack()
	_read_input()

func _read_input() -> void:
	if Input.is_action_just_pressed(INPUT_ATTACK):
		try_attack()
	if Input.is_action_just_pressed(INPUT_WEAPON_2):
		try_equip_weapon(sword1_data) 
	if Input.is_action_just_pressed(INPUT_WEAPON_3):
		try_equip_weapon(sword2_data)
	if Input.is_action_just_pressed(INPUT_WEAPON_1):
		try_unequip_weapon()

func try_attack() -> void:
	if armed_playback == null:
		print("DEBUG: try_attack() -> Игнор (не в боевой стойке)")
		return
	var current_state = armed_playback.get_current_node()
	if current_state == "Sword_Idle":
		print("DEBUG: try_attack() -> Начинаем 'Light_Attack' (из Idle)")
		armed_playback.travel("Light_Attack")
		current_combo_step = 1
		can_combo = false
		attack_buffered = false
	elif can_combo:
		print("DEBUG: try_attack() -> Продолжаем комбо (Шаг %d)" % current_combo_step)
		can_combo = false
		attack_buffered = false
		if current_combo_step == 1:
			armed_playback.travel("Medium_Attack")
			current_combo_step = 2
		elif current_combo_step == 2:
			armed_playback.travel("Heavy_Attack")
			current_combo_step = 3
		elif current_combo_step == 3:
			armed_playback.travel("Light_Attack")
			current_combo_step = 1
	elif current_state.begins_with("Light") or current_state.begins_with("Medium") or current_state.begins_with("Heavy"):
		attack_buffered = true
		print("DEBUG: try_attack() -> Атака 'забуферена'")

# ==============================================================================
# 💡 4. ЛОГИКА ЭКИПИРОВКИ (ПОЛНОСТЬЮ ПЕРЕПИСАНА)
# ==============================================================================

func try_equip_weapon(weapon_to_equip: WeaponData) -> void:
	var current_root_state = root_playback.get_current_node()

	# 1. Проверка: Мы уже держим это оружие И не в процессе смены?
	if current_weapon_data == weapon_to_equip and current_root_state == "Armed_Stance":
		print("DEBUG: Оружие '%s' уже экипировано." % weapon_to_equip.weapon_name)
		return
		
	# 2. Проверка: Мы уже в процессе экипировки ЭТОГО оружия?
	if queued_weapon_data == weapon_to_equip and current_root_state == "Equipping":
		return # Не прерывать экипировку саму себя

	# 3. 💡 ГЛАВНЫЙ ФИКС: Устанавливаем "очередь"
	print("DEBUG: Ставлю в очередь '%s'." % weapon_to_equip.weapon_name)
	queued_weapon_data = weapon_to_equip
	
	# 4. Сразу передаем данные в хитбокс
	if hitbox_sync:
		hitbox_sync.set_weapon_data(queued_weapon_data)
	else:
		print("DEBUG: ОШИБКА! Не могу передать WeaponData!")

	# 5. Если мы были с оружием (атаковали, стояли),
	# нам нужно запустить Unequipping, чтобы он запустил Equipping.
	# НО, если ты хочешь МГНОВЕННОЙ отмены, мы делаем так:
	if current_root_state == "Armed_Stance":
		print("DEBUG: Смена оружия. Уничтожаю старый меш.")
		_destroy_weapon_mesh() # Руками уничтожаем старый меш
		current_weapon_data = null # Руками говорим, что в руках пусто
		root_playback.travel("Equipping") # Сразу запускаем Equipping
	
	# 6. Если мы были без рук, просто запускаем Equipping
	elif current_root_state != "Equipping":
		root_playback.travel("Equipping")
	
	# 7. Если мы уже в "Equipping" (прерываем доставание меча 1 мечом 2)
	elif current_root_state == "Equipping":
		root_playback.travel("Equipping") # Просто "перезапускаем" анимацию


func try_unequip_weapon() -> void:
	var current_root_state = root_playback.get_current_node()

	# 1. Проверка: Мы уже с пустыми руками?
	if current_weapon_data == null and current_root_state != "Equipping":
		print("DEBUG: Уже с пустыми руками.")
		return
		
	# 2. Проверка: Мы уже в процессе убирания?
	if queued_weapon_data == null and current_root_state == "Unequipping":
		return 

	# 3. 💡 ГЛАВНЫЙ ФИКС: Устанавливаем "очередь"
	print("DEBUG: Убираем оружие (переход в 'Руки').")
	queued_weapon_data = null
	
	# 4. Обнуляем хитбокс
	if hitbox_sync:
		hitbox_sync.set_weapon_data(null)
	
	# 5. Принудительно запускаем "Unequipping"
	root_playback.travel("Unequipping")

# ==============================================================================
# 💡 5. ФУНКЦИИ ДЛЯ ВЫЗОВА ИЗ АНИМАЦИИ (ПОЛНОСТЬЮ ПЕРЕПИСАНЫ)
# ==============================================================================

func _on_equip_animation_finished() -> void:
	"""
	Вызывается в КОНЦЕ 'Equipping'. "Узаконивает" оружие.
	"""
	_destroy_weapon_mesh() # Чистим слот на всякий случай

	if not queued_weapon_data:
		# Это может случиться, если мы прервали Equipping кнопкой "1"
		print("DEBUG: Equipping завершен, но очередь пуста (прервано).")
		current_weapon_data = null
		return
	
	# 1. Создаем 3D-модель из "очереди"
	print("DEBUG: Создаю 3D-модель для: %s" % queued_weapon_data.weapon_name)
	current_weapon_node = queued_weapon_data.weapon_scene.instantiate()
	weapon_slot.add_child(current_weapon_node)
	
	# 2. 💡 ГЛАВНЫЙ ФИКС: "Коммит" - оружие из очереди теперь "текущее"
	current_weapon_data = queued_weapon_data
	queued_weapon_data = null # Чистим очередь

func _on_unequip_animation_started() -> void:
	"""
	Вызывается в НАЧАЛЕ 'Unequipping'.
	"""
	print("DEBUG: Call Method -> _on_unequip_animation_started")
	
	# 1. СРАЗУ уничтожаем 3D-модель
	_destroy_weapon_mesh()
	
	# 2. 💡 ГЛАВНЫЙ ФИКС: "Коммит" - в руках теперь пусто
	current_weapon_data = null 
	
	# 3. Проверяем, была ли это смена оружия
	if queued_weapon_data != null and root_playback.get_current_node() == "Unequipping":
		# Мы убрали оружие, но в "очереди" уже лежит новое.
		print("DEBUG: Смена оружия. Запускаю 'Equipping'...")
		root_playback.travel("Equipping")
	
	# Если queued_weapon_data == null (нажали "1"),
	# то мы ничего не делаем, и анимация "Unequipping" дойдет до конца.

# ... (Остальные функции _on_combo..., _on_hitbox... БЕЗ ИЗМЕНЕНИЙ) ...
# (Скопируй их из своего скрипта)
func _on_combo_window_open() -> void:
	print("DEBUG: Call Method -> _on_combo_window_open (Шаг: %d)" % current_combo_step)
	can_combo = true
	if attack_buffered:
		try_attack()

func _on_combo_window_close() -> void:
	print("DEBUG: Call Method -> _on_combo_window_close")
	can_combo = false

func _on_hitbox_activate(damage_mult: float, hit_stop: float, shake: float, knockback: float) -> void:
	print("==========================================")
	print("DEBUG: Call Method -> _on_hitbox_activate (Шаг %d)" % current_combo_step)
	if hitbox_sync:
		hitbox_sync.activate_hitbox(current_combo_step, damage_mult, hit_stop, shake, knockback)
	else:
		print("DEBUG: ОШИБКА! hitbox_sync == null!")

func _on_hitbox_deactivate() -> void:
	print("DEBUG: Call Method -> _on_hitbox_deactivate")
	if hitbox_sync:
		hitbox_sync.deactivate_hitbox()

# ==============================================================================
# 💡 6. ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ
# ==============================================================================

func _destroy_weapon_mesh() -> void:
	if current_weapon_node and is_instance_valid(current_weapon_node):
		print("DEBUG: Уничтожаю 3D-модель")
		current_weapon_node.queue_free()
		current_weapon_node = null
	for child in weapon_slot.get_children():
		child.queue_free()

func _reset_combo_state() -> void:
	can_combo = false
	attack_buffered = false 
	current_combo_step = 0
	print("🔄 Combo RESET (Back to Idle)")
	
var camera_tween: Tween
func _play_camera_animation(animation_name: StringName) -> void:
	if not camera_shaker:
		return
	if camera_tween and camera_tween.is_valid():
		camera_tween.kill()
	camera_tween = get_tree().create_tween()
	match animation_name:
		&"light_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.15, -0.35, 0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.008, 0.008, -0.015), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		&"light_strike":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.15, 0.35, -0.35), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.008, -0.004, 0.012), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		&"medium_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.25, -0.6, 0), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.012, 0.012, -0.022), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		&"medium_strike":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.25, 0.6, -0.6), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.012, -0.006, 0.015), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		&"heavy_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.35, -0.9, 0), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.015, 0.015, -0.035), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		&"heavy_strike":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.4, 1.0, -1.0), 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.015, -0.008, 0.022), 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		&"recover":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

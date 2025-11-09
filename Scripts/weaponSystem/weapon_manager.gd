extends Node3D
class_name WeaponManager

# ==============================================================================
# 💡 1. ЭКСПОРТЫ
# ==============================================================================
@export var anim_tree: AnimationTree
@export var hitbox_sync: WeaponHitboxSync
@export var camera_shaker: Node3D
@export var weapon_slot: BoneAttachment3D

@export var starting_weapon_1: WeaponData
@export var starting_weapon_2: WeaponData

const WEAPON_PICKUP_SCENE = preload("res://scenes/weapon_pickup.tscn")

# ==============================================================================
# 💡 2. ВНУТРЕННИЕ ПЕРЕМЕННЫЕ
# ==============================================================================
var root_playback: AnimationNodeStateMachinePlayback
var armed_playback: AnimationNodeStateMachinePlayback

const INPUT_ATTACK = "attack"
const INPUT_WEAPON_1 = "weapon_1"
const INPUT_WEAPON_2 = "weapon_2"
const INPUT_WEAPON_3 = "weapon_3" # (Слот для "Рук")
const INPUT_DROP = "drop"

const INVENTORY_SIZE: int = 3
var weapon_slots: Array[WeaponData] = []
var current_slot_index: int = 0

# 💡 ИСПРАВЛЕНО: 'current_weapon_data' теперь простая переменная,
# а не getter. Она отслеживает, что ФАКТИЧЕСКИ в руках.
var current_weapon_data: WeaponData = null

var current_weapon_node = null
var queued_weapon_data: WeaponData = null # Что мы ХОТИМ экипировать

var can_combo: bool = false
var attack_buffered: bool = false
var current_combo_step: int = 0

@onready var buffer_timer: Timer = $BufferTimer

signal inventory_changed(slots: Array, active_index: int)

# ==============================================================================
# 💡 3. ОСНОВНЫЕ ФУНКЦИИ GODOT
# ==============================================================================

func _ready() -> void:
	weapon_slots.resize(INVENTORY_SIZE)
	weapon_slots[0] = starting_weapon_1
	weapon_slots[1] = starting_weapon_2
	weapon_slots[2] = null # Руки
	
	current_slot_index = 0
	
	await get_tree().process_frame
	root_playback = anim_tree.get("parameters/playback")
	
	# 💡 ИСПРАВЛЕНО: Устанавливаем начальное оружие
	if weapon_slots[0]:
		# Так как _on_equip_animation_finished не вызовется,
		# нам нужно вручную "притвориться", что мы его экипировали
		current_weapon_data = weapon_slots[0]
		try_equip_weapon(current_weapon_data)
	
	inventory_changed.emit(weapon_slots, current_slot_index)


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
	
	if Input.is_action_just_pressed(INPUT_WEAPON_1):
		switch_to_slot(0)
	if Input.is_action_just_pressed(INPUT_WEAPON_2):
		switch_to_slot(1)
	if Input.is_action_just_pressed(INPUT_WEAPON_3):
		switch_to_slot(2)
		
	if Input.is_action_just_pressed(INPUT_DROP):
		drop_current_weapon()


# ==============================================================================
# 💡 4. ЛОГИКА ЭКИПИРОВКИ И АТАКИ
# ==============================================================================

# 💡 ИСПРАВЛЕНО: Логика проверок перенесена сюда
func switch_to_slot(index: int) -> void:
	var target_data = weapon_slots[index]
	
	# 1. Проверка: Мы уже держим это оружие?
	if current_weapon_data == target_data:
		# (Если мы в "Armed_Stance", то точно ничего не делаем)
		if root_playback.get_current_node() == "Armed_Stance":
			print("DEBUG: Оружие '%s' уже экипировано." % target_data.weapon_name if target_data else "Руки")
			return
		# (Если мы в "Equipping", и нажали на то же оружие - тоже игнор)
		elif root_playback.get_current_node() == "Equipping" and queued_weapon_data == target_data:
			return

	# 2. Проверка: Мы уже убираем оружие / с пустыми руками?
	if target_data == null and current_weapon_data == null:
		# (Если мы в "Unequipping" или "Unarmed" - игнор)
		if root_playback.get_current_node() != "Equipping": # Позволяем прервать Equipping
			print("DEBUG: Уже с пустыми руками.")
			return
			
	print("DEBUG: Переключение на слот %d" % index)
	current_slot_index = index # Теперь можно безопасно обновить индекс
	
	if target_data == null:
		try_unequip_weapon()
	else:
		try_equip_weapon(target_data)
	
	inventory_changed.emit(weapon_slots, current_slot_index)


func try_attack() -> void:
	if armed_playback == null:
		print("DEBUG: try_attack() -> Игнор (не в боевой стойке)")
		return
	var current_state = armed_playback.get_current_node()
	
	if current_state == "Sword_Idle":
		print("DEBUG: try_attack() -> Начинаем 'Light_Attack' (из Idle)")
		buffer_timer.stop()
		armed_playback.travel("Light_Attack")
		current_combo_step = 1
		can_combo = false
		attack_buffered = false
	elif can_combo:
		print("DEBUG: try_attack() -> Продолжаем комбо (Шаг %d)" % current_combo_step)
		buffer_timer.stop()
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
		buffer_timer.start()
		print("DEBUG: try_attack() -> Атака 'забуферена'")


# 💡 ИСПРАВЛЕНО: Убраны лишние проверки (переехали в switch_to_slot)
func try_equip_weapon(weapon_to_equip: WeaponData) -> void:
	var current_root_state = root_playback.get_current_node()
		
	# Проверка, не прерываем ли мы экипировку этим же оружием
	if queued_weapon_data == weapon_to_equip and current_root_state == "Equipping":
		return

	print("DEBUG: Ставлю в очередь '%s'." % weapon_to_equip.weapon_name)
	queued_weapon_data = weapon_to_equip
	
	if hitbox_sync:
		hitbox_sync.set_weapon_data(queued_weapon_data)
	else:
		print("DEBUG: ОШИБКА! Не могу передать WeaponData!")

	# Если мы уже держим оружие (в бою), нужно его убрать
	if current_root_state == "Armed_Stance":
		print("DEBUG: Смена оружия. Уничтожаю старый меш.")
		_destroy_weapon_mesh()
		current_weapon_data = null # 💡 В руках теперь ПУСТО
		root_playback.travel("Equipping") # Сразу запускаем Equipping
	
	# Если мы без оружия, просто запускаем Equipping
	elif current_root_state != "Equipping":
		root_playback.travel("Equipping")
	
	# Если мы уже в "Equipping" (прерываем доставание меча 1 мечом 2)
	elif current_root_state == "Equipping":
		root_playback.travel("Equipping") # "Перезапускаем" анимацию


# 💡 ИСПРАВЛЕНО: Убраны лишние проверки (переехали в switch_to_slot)
func try_unequip_weapon() -> void:
	var current_root_state = root_playback.get_current_node()
	
	# Проверка, не убираем ли мы оружие, которое и так убирается
	if queued_weapon_data == null and current_root_state == "Unequipping":
		return 

	print("DEBUG: Убираем оружие (переход в 'Руки').")
	queued_weapon_data = null
	
	if hitbox_sync:
		hitbox_sync.set_weapon_data(null)
	
	root_playback.travel("Unequipping")


# ==============================================================================
# 💡 5. ФУНКЦИИ ДЛЯ ВЫЗОВА ИЗ АНИМАЦИИ
# ==============================================================================

# 💡 ИСПРАВЛЕНО: Обновляем 'current_weapon_data'
func _on_equip_animation_finished() -> void:
	_destroy_weapon_mesh()

	if not queued_weapon_data:
		print("DEBUG: Equipping завершен, но очередь пуста (прервано).")
		current_weapon_data = null # 💡 Факт: в руках пусто
		weapon_slots[current_slot_index] = null
		inventory_changed.emit(weapon_slots, current_slot_index)
		return
	
	print("DEBUG: Создаю 3D-модель для: %s" % queued_weapon_data.weapon_name)
	current_weapon_node = queued_weapon_data.weapon_scene.instantiate()
	weapon_slot.add_child(current_weapon_node)
	
	current_weapon_data = queued_weapon_data # 💡 Факт: оружие в руках
	weapon_slots[current_slot_index] = queued_weapon_data
	queued_weapon_data = null
	inventory_changed.emit(weapon_slots, current_slot_index)

# 💡 ИСПРАВЛЕНО: Обновляем 'current_weapon_data'
func _on_unequip_animation_started() -> void:
	print("DEBUG: Call Method -> _on_unequip_animation_started")
	
	_destroy_weapon_mesh()
	
	current_weapon_data = null # 💡 Факт: в руках пусто
	weapon_slots[current_slot_index] = null
	inventory_changed.emit(weapon_slots, current_slot_index)
	
	# Проверяем, была ли это смена оружия
	if queued_weapon_data != null and root_playback.get_current_node() == "Unequipping":
		print("DEBUG: Смена оружия. Запускаю 'Equipping'...")
		root_playback.travel("Equipping")
	
	# Если queued_weapon_data == null (нажали "Руки"),
	# то мы ничего не делаем, и анимация "Unequipping" дойдет до конца.


func _on_combo_window_open() -> void:
	print("DEBUG: Call Method -> _on_combo_window_open (Шаг: %d)" % current_combo_step)
	can_combo = true
	if attack_buffered:
		buffer_timer.stop()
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
# 💡 6. ЛОГИКА ИНВЕНТАРЯ (НОВЫЕ ФУНКЦИИ)
# ==============================================================================

func drop_current_weapon() -> void:
	var data_to_drop = current_weapon_data # Что сейчас в руках
	
	if data_to_drop == null:
		print("DEBUG: Нельзя 'дропнуть' руки.")
		return
		
	print("DEBUG: Дропаю ", data_to_drop.weapon_name)
	
	var pickup = WEAPON_PICKUP_SCENE.instantiate() as WeaponPickup
	pickup.weapon_data = data_to_drop
	
	# ----------------------------------------------------------------------
	# 💡 ИСПРАВЛЕННАЯ ЛОГИКА ПОИСКА ПОЗИЦИИ (v8)
	# ----------------------------------------------------------------------
	
	var player_body = get_tree().get_first_node_in_group("player")
	var player_node = player_body as PlayerMovement # Сразу делаем каст
	var final_drop_position: Vector3
	
	# 💡 ИСПРАВЛЕНО: Проверяем именно player_node (ПОСЛЕ каста)
	# Это ловит и null (если группа не та), и !is_inside_tree()
	if not is_instance_valid(player_node) or not player_node.is_inside_tree():
		push_error("WeaponManager: 'PlayerMovement' node not found or not in tree! Использую аварийный спавн.")
		
		# Аварийный спавн.
		# Используем 'self.global_position' (позицию самого WeaponManager).
		final_drop_position = self.global_position + (self.global_transform.basis.z * -2.0)
	else:
		# Теперь мы ЗНАЕМ, что player_node - это валидный PlayerMovement в сцене
		
		var fwd_dir = player_node.global_transform.basis.z
		fwd_dir.y = 0
		fwd_dir = fwd_dir.normalized()
		
		# Точка старта луча (1.5м вперед, 2м вверх от ног)
		var ray_start = player_node.global_position + (fwd_dir * -1.5) + (Vector3.UP * 2.0)
		
		# Бросаем луч на 100 метров вниз
		var ray_end = ray_start + (Vector3.DOWN * 100.0)
		
		var space = get_world_3d().direct_space_state
		var query = PhysicsRayQueryParameters3D.create(ray_start, ray_end)
		query.exclude = [player_node]
		
		# 💡 Напоминание: 4 = твой 3-й слой ("мир")
		query.collision_mask = 4 
		
		var result = space.intersect_ray(query)
		
		if result:
			# Мы нашли землю, спавним на ней
			final_drop_position = result.position
		else:
			# Земли нет (обрыв)
			# Спавним просто перед ногами игрока (в 1.5м от ног).
			final_drop_position = player_node.global_position + (fwd_dir * -1.5)
	
	# ----------------------------------------------------------------------
	# 💡 КОНЕЦ ИСПРАВЛЕННОЙ ЛОГИКИ (v8)
	# ----------------------------------------------------------------------
	
	# 💡 ИСПРАВЛЕНО: СНАЧАЛА добавляем в сцену
	get_tree().current_scene.add_child(pickup)
	# 💡 ИСПРАВЛЕНО: ПОТОМ устанавливаем global_position
	pickup.global_position = final_drop_position
	
	weapon_slots[current_slot_index] = null
	try_unequip_weapon() 
	inventory_changed.emit(weapon_slots, current_slot_index)


func try_pickup_weapon(pickup: WeaponPickup) -> void:
	if not pickup or not pickup.weapon_data: return
	
	var data_to_pickup = pickup.weapon_data
	
	# 1. Берем данные о том, что сейчас в руках
	var data_to_drop = weapon_slots[current_slot_index] 
	
	# 2. Помещаем новое оружие в текущий слот
	weapon_slots[current_slot_index] = data_to_pickup
	
	# 3. Экипируем новое оружие
	# (Этот вызов сам обновит 3D-модель)
	try_equip_weapon(data_to_pickup)
	
	# 4. Если в руках было другое оружие (не руки) - "дропаем" его на место
	if data_to_drop:
		var new_pickup = WEAPON_PICKUP_SCENE.instantiate() as WeaponPickup
		new_pickup.weapon_data = data_to_drop
		get_tree().current_scene.add_child(new_pickup)
		new_pickup.global_position = pickup.global_position
	
	# 5. Удаляем предмет (который подобрали) из мира
	pickup.queue_free()
	
	# 6. Обновляем UI
	inventory_changed.emit(weapon_slots, current_slot_index)


# ==============================================================================
# 💡 7. ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ
# ==============================================================================

func _destroy_weapon_mesh() -> void:
	if current_weapon_node and is_instance_valid(current_weapon_node):
		print("DEBUG: Уничтожаю 3D-модель")
		current_weapon_node.queue_free()
		current_weapon_node = null
	# Доп. очистка на всякий случай
	for child in weapon_slot.get_children():
		child.queue_free()

func _reset_combo_state() -> void:
	can_combo = false
	attack_buffered = false 
	current_combo_step = 0
	buffer_timer.stop()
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


func _on_buffer_timer_timeout() -> void:
	attack_buffered = false
	print("DEBUG: Буфер атаки сброшен по таймауту.")

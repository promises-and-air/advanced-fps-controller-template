extends Node
class_name MeleeCombat

# ========== EXPORT SETTINGS ==========
@export_group("Combat Settings")
@export var light_damage: float = 25.0
@export var medium_damage: float = 40.0
@export var heavy_damage: float = 60.0
@export var combo_window: float = 0.6

@export_group("Detection")
@export var attack_range: float = 2.0
@export var attack_radius: float = 0.8
@export var enemy_layer: int = 2

# ========== INTERNAL VARIABLES ==========
var current_combo: int = 0
var combo_timer: float = 0.0
var attack_timer: float = 0.0
var can_attack: bool = true
var is_attacking: bool = false
var current_damage: float = 0.0
var attack_queued: bool = false

# ========== REFERENCES ==========
var player: CharacterBody3D
var animation_tree: AnimationTree
var state_machine_anim: AnimationNodeStateMachinePlayback
var current_weapon: WeaponData
var hands_node: Node3D

# ========== READY ==========
func _ready() -> void:
	await get_tree().process_frame
	
	print("========== MELEE COMBAT ИНИЦИАЛИЗАЦИЯ ==========")
	
	player = get_parent() as CharacterBody3D
	if not player:
		push_error("MeleeCombat: должен быть дочерним узлом CharacterBody3D")
		return
	print("✓ Player найден: ", player.name)
	
	# Получить ссылки
	var viewport_path = "Head/CameraHolder/CameraShaker/Camera/SubViewportContainer/SubViewport"
	var anim_tree_path = viewport_path + "/viewmodel_camera/PLA/AnimationTree"
	var anim_player_path = viewport_path + "/viewmodel_camera/PLA/AnimationPlayer"
	var hands_path = viewport_path + "/viewmodel_camera/PLA/Hands"
	
	animation_tree = player.get_node_or_null(anim_tree_path)
	var anim_player = player.get_node_or_null(anim_player_path)
	hands_node = player.get_node_or_null(hands_path)
	
	if not animation_tree:
		push_error("MeleeCombat: AnimationTree не найден")
		return
	print("✓ AnimationTree найден")
	
	if not anim_player:
		push_error("MeleeCombat: AnimationPlayer не найден")
		return
	print("✓ AnimationPlayer найден: ", anim_player.name)
	
	if not hands_node:
		push_error("MeleeCombat: Hands node не найден")
		return
	print("✓ Hands найден: ", hands_node.name)
	
	# Активировать AnimationTree
	if not animation_tree.active:
		animation_tree.active = true
	print("✓ AnimationTree активен: ", animation_tree.active)
	
	# Получить state machine
	state_machine_anim = animation_tree.get("parameters/playback")
	if not state_machine_anim:
		push_error("MeleeCombat: StateMachine playback не найден!")
		return
	print("✓ State Machine получен")
	
	# ========== ПОДКЛЮЧИТЬ СИГНАЛЫ ==========
	
	# AnimationTree signals
	animation_tree.animation_finished.connect(_on_animation_tree_finished)
	animation_tree.animation_started.connect(_on_animation_tree_started)
	print("✓ AnimationTree сигналы подключены")
	
	# Hands signals
	if hands_node.has_signal("attack_hit"):
		hands_node.attack_hit.connect(_on_attack_hit)
		print("✓ Сигнал attack_hit подключён к Hands")
	
	print("========== MELEE COMBAT ГОТОВ ==========\n")

# ========== PROCESS ==========
func _process(delta: float) -> void:
	update_timers(delta)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		print("\n[INPUT] Нажата кнопка атаки")
		
		# ========== ЕСЛИ УЖЕ АТАКУЕМ - ПОСТАВЬ В ОЧЕРЕДЬ ==========
		if is_attacking:
			if can_queue_next_attack():
				print("[INPUT] ⏱ Атака поставлена в очередь")
				attack_queued = true
			else:
				print("[INPUT] ❌ Комбо недоступно (таймаут)")
			return
		
		# Иначе атакуй сразу
		if can_perform_attack():
			perform_attack()
		else:
			print("[INPUT] Атака невозможна")

# ========== TIMERS ==========
func update_timers(delta: float) -> void:
	if combo_timer > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			reset_combo()
	
	if attack_timer > 0:
		attack_timer -= delta
		if attack_timer <= 0:
			can_attack = true

# ========== ATTACK LOGIC ==========
func can_perform_attack() -> bool:
	if not player or not state_machine_anim:
		print("[CHECK] Player или state_machine отсутствует")
		return false
	
	# Проверки блокирующих состояний
	var blocking_states := ["MantleState", "WallRunState", "DashState"]
	if player.state_machine_node and player.state_machine_node.current_state:
		if player.state_machine_node.current_state.name in blocking_states:
			print("[CHECK] Блокирующее состояние: ", player.state_machine_node.current_state.name)
			return false
	
	# Получить текущее оружие
	current_weapon = player.current_weapon
	if not current_weapon:
		print("[CHECK] Нет текущего оружия")
		return false
	
	# Проверить что это меч
	var idle_anim = current_weapon.get("idle_anim")
	if not idle_anim or not idle_anim.contains("sword"):
		print("[CHECK] Не меч. Idle анимация: ", idle_anim)
		return false
	
	# Не переключаем оружие
	if player.is_switching_weapon:
		print("[CHECK] Переключение оружия")
		return false
	
	# ========== УДАЛЕНО: if not can_attack ==========
	# Проверка кулдауна больше не нужна
	
	print("[CHECK] ✓ Атака разрешена")
	return true

func can_queue_next_attack() -> bool:
	"""Проверка: можно ли поставить следующую атаку в очередь"""
	if combo_timer <= 0:
		return false
	
	if current_combo >= 3:
		return false
	
	return true

func perform_attack() -> void:
	if not can_perform_attack():
		return
	
	# ========== СНАЧАЛА БЛОКИРУЙ update_animation ==========
	is_attacking = true
	player.is_attacking = true
	attack_queued = false
	
	# Увеличить комбо
	current_combo += 1
	if current_combo > 3:
		current_combo = 1
	
	# Определить анимацию и урон
	var attack_anim: String
	match current_combo:
		1:
			attack_anim = "sword_attack_light"
			current_damage = light_damage
		2:
			attack_anim = "sword_attack_medium"
			current_damage = medium_damage
		3:
			attack_anim = "sword_attack_heavy"
			current_damage = heavy_damage
		_:
			attack_anim = "sword_attack_light"
			current_damage = light_damage
	
	print("\n========== НАЧАЛО АТАКИ ==========")
	print("⚔ Атака: ", attack_anim)
	print("  - Комбо: ", current_combo, "/3")
	print("  - Урон: ", current_damage)
	print("  - Текущая анимация ДО: ", state_machine_anim.get_current_node())
	
	# ========== ПРОСТО TRAVEL БЕЗ next() ==========
	state_machine_anim.travel(attack_anim)
	
	print("  - Текущая анимация ПОСЛЕ travel: ", state_machine_anim.get_current_node())
	print("  - Путь перехода: ", state_machine_anim.get_travel_path())
	
	# Обновить таймеры
	can_attack = false
	combo_timer = combo_window
	
	print("================================\n")

# ========== SIGNAL CALLBACKS ==========
func _on_animation_tree_started(anim_name: StringName) -> void:
	print("🌳 [AnimationTree] STARTED: ", anim_name)

func _on_animation_tree_finished(anim_name: StringName) -> void:
	print("🌳 [AnimationTree] FINISHED: ", anim_name)
	_handle_animation_finished(String(anim_name))

func _handle_animation_finished(anim_name: String) -> void:
	"""Общая логика для обработки завершения анимации"""
	print("\n🎬 ОБРАБОТКА ЗАВЕРШЕНИЯ: ", anim_name)
	print("  - is_attacking: ", is_attacking)
	print("  - current_combo: ", current_combo)
	print("  - attack_queued: ", attack_queued)
	
	# Список transition анимаций
	var transition_anims := ["sword_light_to_idle", "sword_medium_to_idle"]
	
	# Список анимаций атак
	var attack_anims := ["sword_attack_light", "sword_attack_medium", "sword_attack_heavy"]
	
	# ========== ЕСЛИ ЗАКОНЧИЛАСЬ АНИМАЦИЯ АТАКИ ==========
	if anim_name in attack_anims:
		print("  ℹ Анимация атаки завершилась")
		
		# Heavy attack завершается сразу
		if anim_name == "sword_attack_heavy":
			print("  ✓ Heavy attack завершён, сброс флагов")
			attack_finished()
			return
		
		# ========== ПРОВЕРЬ ОЧЕРЕДЬ: ЕСТЬ ЛИ СЛЕДУЮЩАЯ АТАКА? ==========
		if attack_queued and combo_timer > 0 and current_combo < 3:
			print("  ⏩ ПРОДОЛЖАЮ КОМБО: запуск следующей атаки из очереди")
			is_attacking = false
			player.is_attacking = false
			perform_attack()
		else:
			# ========== НЕТ ОЧЕРЕДИ - ПЕРЕХОД В TRANSITION ВРУЧНУЮ ==========
			print("  🔄 Очереди нет, переход в transition анимацию")
			var transition_anim: String
			match anim_name:
				"sword_attack_light":
					transition_anim = "sword_light_to_idle"
				"sword_attack_medium":
					transition_anim = "sword_medium_to_idle"
				_:
					transition_anim = "sword_light_to_idle"
			
			print("  - Переход в: ", transition_anim)
			state_machine_anim.travel(transition_anim)
		return
	
	# ========== ЕСЛИ ЗАКОНЧИЛАСЬ TRANSITION АНИМАЦИЯ ==========
	if anim_name in transition_anims:
		print("  ✓ Transition завершён, сброс флагов")
		attack_finished()
		return
	
	# ========== ЕСЛИ ВЕРНУЛИСЬ В IDLE ==========
	if anim_name == "arm_sword_idle" and is_attacking:
		print("  ✓ Возврат в idle, сброс флагов")
		attack_finished()



func _on_attack_hit() -> void:
	"""Вызывается когда срабатывает сигнал attack_hit из Hands"""
	print("\n💥 [СИГНАЛ] attack_hit получен в MeleeCombat!")
	print("  - Урон: ", current_damage)
	deal_damage()

func attack_finished() -> void:
	"""Логика завершения атаки"""
	print("\n========== ЗАВЕРШЕНИЕ АТАКИ ==========")
	print("  - is_attacking: ", is_attacking)
	
	if not is_attacking:
		print("  - Уже не атакуем, выход")
		return
	
	print("  - Текущее комбо: ", current_combo)
	print("  - Combo timer: ", combo_timer)
	
	# ========== СБРОС ФЛАГОВ АТАКИ ==========
	is_attacking = false
	player.is_attacking = false
	attack_queued = false
	
	# ========== ТЕПЕРЬ МОЖНО БЕЗОПАСНО СБРОСИТЬ КОМБО ==========
	if combo_timer <= 0:
		print("  - Комбо истекло, сброс счётчика")
		current_combo = 0  # Сброс здесь, когда is_attacking уже false
	else:
		print("  - Комбо активно (осталось ", combo_timer, "с)")
	
	print("=====================================\n")


# ========== DAMAGE SYSTEM ==========
func deal_damage() -> void:
	var space_state := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 1.0
	var forward := -player.global_transform.basis.z
	var to := from + forward * attack_range
	
	# SphereCast
	var shape := SphereShape3D.new()
	shape.radius = attack_radius
	
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), to)
	query.collision_mask = 1 << (enemy_layer - 1)
	query.exclude = [player]
	
	var results: Array[Dictionary] = space_state.intersect_shape(query, 5)
	
	if results.is_empty():
		print("  🎯 Промах (нет целей в радиусе)")
		return
	
	for result: Dictionary in results:
		var target: Node = result.collider
		print("  🎯 ПОПАДАНИЕ по: ", target.name, " | Урон: ", current_damage)
		
		if target.has_method("take_damage"):
			target.take_damage(current_damage)
		elif target.has_method("hit"):
			target.hit(current_damage)
		elif target.has_method("damage"):
			target.damage(current_damage)
		else:
			print("    ⚠ У цели нет метода для получения урона")

# ========== HELPERS ==========
func reset_combo() -> void:
	"""Сброс комбо счётчика"""
	print("\n🔄 ПОПЫТКА СБРОСА КОМБО")
	print("  - is_attacking: ", is_attacking)
	print("  - current_combo: ", current_combo)
	
	# ========== НЕ СБРАСЫВАЙ КОМБО ЕСЛИ АТАКА ЕЩЁ АКТИВНА ==========
	if is_attacking:
		print("  ⚠ Атака ещё активна, откладываю сброс комбо")
		return
	
	print("  ✓ Комбо сброшено")
	current_combo = 0
	attack_queued = false


func cancel_attack() -> void:
	"""Принудительно прервать атаку"""
	print("\n❌ Атака отменена принудительно")
	is_attacking = false
	can_attack = true
	player.is_attacking = false
	combo_timer = 0.0
	attack_timer = 0.0
	attack_queued = false
	reset_combo()

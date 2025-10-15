extends Node
class_name MeleeCombat

# ========== EXPORT SETTINGS ==========
@export_group("Combat Settings")
@export var light_damage: float = 25.0
@export var medium_damage: float = 40.0
@export var heavy_damage: float = 60.0
@export var combo_window: float = 1.2
@export var attack_cooldown: float = 0.5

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
	var hands_path = viewport_path + "/viewmodel_camera/PLA/Hands"
	
	print("Путь к AnimationTree: ", anim_tree_path)
	print("Путь к Hands: ", hands_path)
	
	animation_tree = player.get_node_or_null(anim_tree_path)
	hands_node = player.get_node_or_null(hands_path)
	
	if not animation_tree:
		push_error("MeleeCombat: AnimationTree не найден по пути: ", anim_tree_path)
		return
	print("✓ AnimationTree найден")
	
	if not hands_node:
		push_error("MeleeCombat: Hands node не найден по пути: ", hands_path)
		return
	print("✓ Hands найден: ", hands_node.name)
	
	# Активировать AnimationTree
	if not animation_tree.active:
		push_warning("MeleeCombat: AnimationTree не активен! Активирую.")
		animation_tree.active = true
	print("✓ AnimationTree активен: ", animation_tree.active)
	
	# Получить state machine
	state_machine_anim = animation_tree.get("parameters/playback")
	if not state_machine_anim:
		push_error("MeleeCombat: StateMachine playback не найден!")
		return
	print("✓ State Machine получен")
	
	# ПОДКЛЮЧИТЬ СИГНАЛЫ от Hands
	if hands_node.has_signal("attack_hit"):
		hands_node.attack_hit.connect(_on_attack_hit)
		print("✓ Сигнал attack_hit подключён к Hands")
	else:
		push_error("MeleeCombat: Сигнал attack_hit не найден на ноде Hands")
		return
	
	if hands_node.has_signal("attack_finished"):
		hands_node.attack_finished.connect(_on_attack_finished)
		print("✓ Сигнал attack_finished подключён к Hands")
	else:
		push_warning("MeleeCombat: Сигнал attack_finished не найден на ноде Hands")
	
	print("========== MELEE COMBAT ГОТОВ ==========\n")

# ========== PROCESS ==========
func _process(delta: float) -> void:
	update_timers(delta)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		print("\n[INPUT] Нажата кнопка атаки")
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
	
	# Проверить что это меч по idle анимации
	var idle_anim = current_weapon.get("idle_anim")
	if not idle_anim or not idle_anim.contains("sword"):
		print("[CHECK] Не меч. Idle анимация: ", idle_anim)
		return false
	
	# Не переключаем и не атакуем
	if player.is_switching_weapon:
		print("[CHECK] Переключение оружия")
		return false
	
	if is_attacking:
		print("[CHECK] Уже атакуем")
		return false
	
	if not can_attack:
		print("[CHECK] Кулдаун атаки")
		return false
	
	print("[CHECK] ✓ Атака разрешена")
	return true

func perform_attack() -> void:
	if not can_perform_attack():
		return
	
	# Увеличить комбо
	current_combo += 1
	if current_combo > 3:
		current_combo = 1
	
	# Определить анимацию и урон по комбо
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
	
	# Переключить анимацию
	state_machine_anim.travel(attack_anim)
	
	print("  - Текущая анимация ПОСЛЕ travel: ", state_machine_anim.get_current_node())
	print("  - Путь перехода: ", state_machine_anim.get_travel_path())
	
	# Обновить флаги
	is_attacking = true
	can_attack = false
	attack_timer = attack_cooldown
	combo_timer = combo_window
	player.is_attacking = true
	
	print("================================\n")

# ========== SIGNAL CALLBACKS ==========
func _on_attack_hit() -> void:
	"""Вызывается когда срабатывает сигнал attack_hit из Hands"""
	print("\n💥 [СИГНАЛ] attack_hit получен в MeleeCombat!")
	print("  - Урон: ", current_damage)
	deal_damage()

func _on_attack_finished() -> void:
	"""Вызывается когда срабатывает сигнал attack_finished из Hands"""
	print("\n✓ [СИГНАЛ] attack_finished получен в MeleeCombat!")
	attack_finished()

func attack_finished() -> void:
	"""Логика завершения атаки"""
	print("\n========== ЗАВЕРШЕНИЕ АТАКИ ==========")
	print("  - is_attacking: ", is_attacking)
	
	if not is_attacking:
		print("  - Уже не атакуем, выход")
		return
	
	print("  - Текущее комбо: ", current_combo)
	print("  - Combo timer: ", combo_timer)
	print("  - Текущая анимация: ", state_machine_anim.get_current_node())
	
	is_attacking = false
	player.is_attacking = false
	
	if combo_timer <= 0:
		print("  - Таймер истёк, возврат в idle")
		return_to_idle()
	else:
		print("  - Комбо активно (осталось ", combo_timer, "с), ожидание следующей атаки")
	
	print("=====================================\n")

# Возврат в idle
func return_to_idle() -> void:
	if not state_machine_anim:
		print("!!! return_to_idle: state_machine_anim = null")
		return
	
	var transition_anim: String
	
	match current_combo:
		1:
			transition_anim = "sword_light_to_idle"
		2:
			transition_anim = "sword_medium_to_idle"
		3:
			transition_anim = "arm_sword_idle"
		_:
			transition_anim = "arm_sword_idle"
	
	print("\n🔄 ВОЗВРАТ В IDLE")
	print("  - Целевая анимация: ", transition_anim)
	print("  - Текущее состояние ДО travel: ", state_machine_anim.get_current_node())
	
	state_machine_anim.travel(transition_anim)
	
	# Проверка через кадр
	await get_tree().process_frame
	if is_instance_valid(state_machine_anim):
		print("  - Текущее состояние ПОСЛЕ travel: ", state_machine_anim.get_current_node())
		print("  - Путь перехода: ", state_machine_anim.get_travel_path())

# ========== DAMAGE SYSTEM ==========
func deal_damage() -> void:
	var space_state := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 1.0
	var forward := -player.global_transform.basis.z
	var to := from + forward * attack_range
	
	# SphereCast для обнаружения врагов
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
	
	# Нанести урон всем попавшим в радиус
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
	current_combo = 0
	print("\n🔄 Комбо сброшено (таймаут)\n")

func cancel_attack() -> void:
	"""Принудительно прервать атаку"""
	print("\n❌ Атака отменена принудительно")
	is_attacking = false
	can_attack = true
	player.is_attacking = false
	combo_timer = 0.0
	attack_timer = 0.0
	reset_combo()

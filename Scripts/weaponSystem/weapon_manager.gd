# weapon_manager.gd
extends Node3D
class_name WeaponManager

# ==============================================================================
# ⬇️ Свойства и Константы
# ==============================================================================
const SWORD_SCENE = preload("res://scenes/weapons/sword.tscn")
# 💡 УЛУЧШЕНИЕ: Хэши для InputMap для лучшей производительности
const INPUT_ATTACK = "attack" 
const INPUT_WEAPON_1 = "weapon_1"
const INPUT_WEAPON_2 = "weapon_2"

var current_weapon: BaseWeapon = null
# 💡 УЛУЧШЕНИЕ: Типизируем для безопасности и автодополнения
var weapon_hitbox_sync: WeaponHitboxSync = null 

@onready var hands_mesh: Node3D = get_node_or_null("../Hands")

var is_attacking: bool = false
var attack_queued: bool = false
var can_queue_combo: bool = false # Флаг: Можно ли сейчас нажать для продолжения комбо

# 💡 ОПТИМИЗАЦИЯ: Убираем дублирующие флаги _attack_held, _weapon1_held и т.д.
# Для кнопок ввода Godot лучше использовать события или Input.is_action_just_pressed.
# Это упростит _physics_process.

# ==============================================================================
# ⬇️ Godot Lifecycle Methods
# ==============================================================================

func _ready() -> void:
	add_to_group("weapon_manager")
	
	print("✅ WeaponManager READY at: ", get_path())
	
	# 💡 УЛУЧШЕНИЕ: Выносим поиск хитбокса в @onready или кэшируем его
	weapon_hitbox_sync = _find_weapon_hitbox()
	
	if weapon_hitbox_sync:
		print("✅ Found WeaponHitbox syncer at: ", weapon_hitbox_sync.get_path())
	else:
		push_warning("⚠️ WeaponHitbox not found - attacks won't deal damage!")

func _process(_delta: float) -> void:
	# 💡 КРИТИЧЕСКОЕ ИЗМЕНЕНИЕ: Читаем состояние Input Map напрямую.
	# Это работает, даже если события были потреблены, но ЛКМ не является 
	# физической клавишей, поэтому мы используем _process.
	
	# 1. Атака (читаем нажатие в этом кадре)
	if Input.is_action_just_pressed(INPUT_ATTACK):
		try_attack()
	
	# 2. Смена оружия (также читаем нажатие в этом кадре)
	if Input.is_action_just_pressed(INPUT_WEAPON_1):
		try_set_weapon_slot(1)
	
	if Input.is_action_just_pressed(INPUT_WEAPON_2):
		try_set_weapon_slot(2)

# 💡 ОПТИМИЗАЦИЯ: _physics_process теперь пуст (поскольку _process обрабатывает ввод)
func _physics_process(_delta: float) -> void:
	pass

# 💡 УЛУЧШЕНИЕ: Более чистый способ поиска, не зависящий от конкретного узла "player"
func _find_weapon_hitbox() -> WeaponHitboxSync:
	# Ищем узел, который сам является WeaponHitboxSync
	var hitbox_sync = get_tree().root.find_child("WeaponHitbox", true, false) 
	
	if hitbox_sync is WeaponHitboxSync:
		return hitbox_sync
	else:
		# Пытаемся найти через группу "player" как резервный вариант
		var player = get_tree().get_first_node_in_group("player")
		if player:
			var hitbox = player.find_child("WeaponHitbox", true, false)
			if hitbox is WeaponHitboxSync:
				return hitbox
	
	push_error("WeaponManager: WeaponHitbox (WeaponHitboxSync class) not found!")
	return null

# ==============================================================================
# ⬇️ Weapon Equipping Logic
# ==============================================================================

func try_set_weapon_slot(slot_index: int) -> void:
	match slot_index:
		1: # Слот 1: Убрать оружие (голые руки)
			unequip_weapon()
		2: # Слот 2: Меч
			equip_weapon(SWORD_SCENE)
		_:
			push_warning("Invalid weapon slot index: " + str(slot_index))

func equip_weapon(weapon_scene: PackedScene) -> void:
	# 💡 ЛОГИКА: Сначала всегда снимаем предыдущее оружие, если оно есть
	if current_weapon:
		# Если пытаемся экипировать то же самое, просто выходим
		if current_weapon.get_script().resource_path == weapon_scene.resource_path:
			return
		unequip_weapon(false) # Снимаем без сброса флагов атаки

	current_weapon = weapon_scene.instantiate() as BaseWeapon
	add_child(current_weapon)
	
	# 💡 ЛУЧШАЯ ПРАКТИКА: Используем `Callable` для подключения сигналов
	current_weapon.attack_hit_window_started.connect(Callable(self, "_on_weapon_hit_window"))
	current_weapon.attack_finished.connect(Callable(self, "_on_weapon_attack_finished"))
	
	if hands_mesh:
		hands_mesh.visible = false
	
	if weapon_hitbox_sync:
		weapon_hitbox_sync.set_weapon(current_weapon)
	
	var weapon_name = current_weapon.weapon_data.weapon_name if current_weapon.weapon_data else "Unknown"
	print("⚔️ Equipped: ", weapon_name)

# 💡 ИСПРАВЛЕНИЕ: Добавляем аргумент, чтобы избежать сброса комбо, если мы просто меняем оружие
func unequip_weapon(reset_state: bool = true) -> void:
	if current_weapon and is_instance_valid(current_weapon):
		current_weapon.queue_free()
		current_weapon = null
	
	if hands_mesh:
		hands_mesh.visible = true
	
	if weapon_hitbox_sync:
		weapon_hitbox_sync.set_weapon(null)
	
	if reset_state:
		is_attacking = false
		attack_queued = false
		can_queue_combo = false
	
	print("👊 Weapon unequipped")

# ==============================================================================
# ⬇️ Attack and Combo Logic
# ==============================================================================

func try_attack() -> bool:
	if not current_weapon:
		return false
	
	if is_attacking:
		# Уже атакуем: проверяем, можем ли поставить в очередь
		if can_queue_combo and current_weapon.can_continue_combo():
			if not attack_queued:
				attack_queued = true
				print("⏳ Attack queued for combo")
			return true
		else:
			return false
	
	# Не атакуем: начинаем новую атаку
	_perform_attack()
	return true

func _perform_attack() -> void:
	if not current_weapon:
		return
	
	# Устанавливаем флаги СРАЗУ
	is_attacking = true
	attack_queued = false
	# can_queue_combo будет установлен в _on_weapon_hit_window
	
	var combo_index = current_weapon.get_current_combo_index()
	print("⚔️ Attack started: Combo ", combo_index + 1)
	
	current_weapon.attack()

# ==============================================================================
# ⬇️ Signal Handlers
# ==============================================================================

func _on_weapon_hit_window(combo_index: int, step_data: ComboStepData) -> void:
	# 💡 БЕЗОПАСНОСТЬ: Проверяем наличие узла
	if not weapon_hitbox_sync:
		return
	
	# 1. Активируем хитбокс.
	weapon_hitbox_sync.activate_hitbox(combo_index, step_data)
	
	# 2. ОТКРЫВАЕМ ОКНО ВВОДА КОМБО
	can_queue_combo = true
	if current_weapon and current_weapon.can_continue_combo():
		print("✅ Can queue next combo (Hit Window Open)")

func _on_weapon_attack_finished() -> void:
	print("✅ Weapon animation finished")
	
	# 1. Сбрасываем возможность ввода комбо, так как анимация завершилась
	can_queue_combo = false
	
	# 2. Проверяем, стоял ли в очереди следующий удар
	var should_continue = attack_queued and is_instance_valid(current_weapon) and current_weapon.can_continue_combo()
	attack_queued = false
	
	if should_continue:
		# Продолжаем комбо
		_perform_attack()
	else:
		# Завершаем атаку: сбрасываем состояние
		is_attacking = false
		current_weapon.reset_combo() # 💡 УЛУЧШЕНИЕ: Сброс комбо, когда цепочка действительно окончена
		print("💤 Attack sequence ended")

# ==============================================================================
# ⬇️ Utility
# ==============================================================================

func reset() -> void:
	is_attacking = false
	attack_queued = false
	can_queue_combo = false
	
	if current_weapon:
		current_weapon.reset_combo()

func is_weapon_attacking() -> bool:
	return is_attacking

func _exit_tree() -> void:
	# 💡 ЧИСТОТА КОДА: Удаляем дочерний узел при удалении менеджера
	if current_weapon and is_instance_valid(current_weapon):
		current_weapon.queue_free()

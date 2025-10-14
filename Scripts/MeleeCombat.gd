extends Node
class_name MeleeCombat

@export var visual_feedback: ComboVisualFeedback
@export var weapon_animator: ProceduralWeaponAnimator

# Настройки урона для каждой атаки комбо
@export var attack1_damage: float = 20.0
@export var attack2_damage: float = 35.0
@export var attack3_damage: float = 60.0
@export var attack_range: float = 1.5
@export var melee_raycast: RayCast3D

# Тайминги
@export var attack1_duration: float = 0.35
@export var attack2_duration: float = 0.5
@export var attack3_duration: float = 0.7

@export var combo_window: float = 0.6  # Увеличил для надежности
@export var input_buffer_time: float = 0.15

# Состояние комбо
var current_combo_index: int = 0
var can_attack: bool = true
var combo_timer: float = 0.0
var is_attacking: bool = false
var is_in_attack_animation: bool = false  # НОВОЕ - флаг для анимации
var buffered_input: bool = false
var buffer_timer: float = 0.0
var current_attack_damage: float = 0.0

var player: PlayerMovement = null

func _ready() -> void:
	if not melee_raycast:
		push_error("❌ MeleeCombat: MeleeRayCast not assigned!")
		return
	
	player = get_node("/root/TemplateMap/PlayerCharacter") as PlayerMovement
	if not player:
		player = get_tree().get_first_node_in_group("player") as PlayerMovement
	
	if not player:
		push_warning("⚠️ MeleeCombat: PlayerMovement not found")
	
	print("✅ MeleeCombat initialized with combo system!")

func _process(delta: float) -> void:
	if not melee_raycast:
		return
	
	var can_perform_attack = true
	if player:
		can_perform_attack = not player.is_switching_weapon
	
	# Обновляем таймер комбо-окна ТОЛЬКО если НЕ в процессе атаки
	if is_attacking and combo_timer > 0.0 and not is_in_attack_animation:
		combo_timer -= delta
		if combo_timer <= 0.0:
			print("⏰ Combo window expired!")
			reset_combo()
	
	# Обновляем input buffer
	if buffered_input:
		buffer_timer -= delta
		if buffer_timer <= 0.0:
			buffered_input = false
			print("⏰ Input buffer expired")
	
	# Обрабатываем input
	if Input.is_action_just_pressed("attack") and can_perform_attack:
		if can_attack and not is_in_attack_animation:
			perform_attack()
		elif is_attacking or is_in_attack_animation:
			buffered_input = true
			buffer_timer = input_buffer_time
			print("🎮 Input buffered! (combo_timer: %.2f)" % combo_timer)
	
	# Если атака закончилась и есть buffered input - делаем следующую
	if buffered_input and can_attack and combo_timer > 0.0 and not is_in_attack_animation:
		print("▶️ Executing buffered input (combo_index: %d → %d)" % [current_combo_index, current_combo_index + 1])
		buffered_input = false
		perform_attack()

func perform_attack() -> void:
	can_attack = false
	is_attacking = true
	is_in_attack_animation = true
	current_combo_index += 1
	
	print("🎯 DEBUG: current_combo_index = %d" % current_combo_index)
	
	if player:
		player.is_attacking = true
	
	if current_combo_index > 3:
		print("⚠️ DEBUG: Limiting combo to 3")
		current_combo_index = 3
	
	var damage: float
	var attack_name: String
	var attack_duration: float
	var is_finisher: bool = (current_combo_index >= 3)
	
	match current_combo_index:
		1:
			damage = attack1_damage
			attack_name = "Light Attack"
			attack_duration = attack1_duration
		2:
			damage = attack2_damage
			attack_name = "Medium Attack"
			attack_duration = attack2_duration
		3:
			damage = attack3_damage
			attack_name = "Heavy Attack (Finisher)"
			attack_duration = attack3_duration
		_:
			print("❌ ERROR: Unknown combo index!")
			damage = attack1_damage
			attack_name = "Unknown"
			attack_duration = attack1_duration
	
	current_attack_damage = damage
	
	print("⚔️ Combo %d: %s (%.0f damage, %.2fs duration)" % [current_combo_index, attack_name, damage, attack_duration])
	
	if visual_feedback:
		visual_feedback.show_attack_feedback(current_combo_index)
	
	# Процедурная анимация
	if weapon_animator:
		weapon_animator.play_attack(current_combo_index, attack_duration)
	else:
		print("⚠️ weapon_animator is null!")
	
	# ЕСЛИ ФИНИШЕР - НЕ обновляем combo_timer
	if not is_finisher:
		combo_timer = combo_window
		print("   ⏱️ combo_timer = %.2f (window for next attack)" % combo_timer)
	else:
		combo_timer = 0.0
		print("   🔒 Finisher - combo window closed")
	
	# RayCast проверка в середине анимации
	var strike_delay = attack_duration * 0.35
	await get_tree().create_timer(strike_delay, false).timeout
	
	if not is_instance_valid(self):
		return
	
	perform_raycast_check()
	
	# Ждем окончания анимации
	var remaining_time = attack_duration - strike_delay
	await get_tree().create_timer(remaining_time, false).timeout
	
	if not is_instance_valid(self):
		return
	
	# ЕСЛИ ФИНИШЕР - СРАЗУ начинаем сброс, НЕ разрешаем атаковать
	if is_finisher:
		print("🎯 COMBO FINISHED! Resetting...")
		# НЕ ставим can_attack = true!
		# НЕ разблокируем is_in_attack_animation!ч
		
		if player:
			player.is_attacking = false
		
		await get_tree().create_timer(0.3, false).timeout
		
		if not is_instance_valid(self):
			return
		
		# ТОЛЬКО ПОСЛЕ паузы - сбрасываем и разрешаем атаковать
		reset_combo()
		can_attack = true
		is_in_attack_animation = false
		print("   ✅ Combo reset complete, ready for new combo")
	else:
		# Обычная атака - разрешаем сразу
		can_attack = true
		is_in_attack_animation = false
		print("   ✅ can_attack = true, is_in_attack_animation = false")
		
		if player:
			player.is_attacking = false


func perform_raycast_check() -> void:
	melee_raycast.enabled = true
	melee_raycast.force_raycast_update()
	
	if melee_raycast.is_colliding():
		var hit_object = melee_raycast.get_collider()
		if hit_object.has_method("take_damage"):
			hit_object.take_damage(current_attack_damage)
			print("💥 HIT!")
	
	melee_raycast.enabled = false

func reset_combo() -> void:
	current_combo_index = 0
	is_attacking = false
	is_in_attack_animation = false
	combo_timer = 0.0
	buffered_input = false
	if player:
		player.is_attacking = false
	print("🔄 Combo reset")

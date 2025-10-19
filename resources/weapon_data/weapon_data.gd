# weapon_data.gd
class_name WeaponData extends Resource

@export_group("Basic Info")
@export var weapon_name: String = "Weapon"
@export var weapon_type: String = "Sword"
@export var description: String = ""

@export_group("Combat Stats")
@export var damage: int = 10
@export var attack_speed: float = 1.0
@export var attack_range: float = 1.5

@export_group("Base Animation")
@export var swing_duration: float = 0.5

@export_group("Combo System")
@export var combo_window: float = 1.0
@export var combo_steps: Array[ComboStepData] = []

func get_combo_count() -> int:
	return combo_steps.size()

func get_combo_step(index: int) -> ComboStepData:
	if index < 0 or index >= combo_steps.size():
		push_error("WeaponData: Invalid combo index ", index)
		return null
	return combo_steps[index]

# Функция для создания шагов комбо — теперь использует новые поля ComboStepData
func create_default_combo_steps() -> void:
	combo_steps.clear()
	
	var step1 = ComboStepData.new()
	step1.damage_multiplier = 1.0
	step1.speed_multiplier = 1.0
	step1.hit_timing = 0.4
	
	# Замах 1
	step1.windup_rotation = Vector3(-25, 60, -15)
	step1.windup_position = Vector3(0.05, 0.0, 0.05)
	# Удар 1
	step1.strike_rotation = Vector3(-15, -70, 30)
	step1.strike_position = Vector3(-0.08, -0.05, -0.15)
	
	step1.hit_stop_duration = 0.05
	step1.camera_shake_strength = 1.0
	step1.knockback_multiplier = 1.0
	
	var step2 = ComboStepData.new()
	step2.damage_multiplier = 1.2
	step2.speed_multiplier = 1.1
	step2.hit_timing = 0.45
	
	# Замах 2
	step2.windup_rotation = Vector3(-80, 15, -10)
	step2.windup_position = Vector3(0.0, 0.12, -0.08)
	# Удар 2
	step2.strike_rotation = Vector3(65, -10, 20)
	step2.strike_position = Vector3(0.0, -0.15, 0.15)
	
	step2.hit_stop_duration = 0.06
	step2.camera_shake_strength = 1.3
	step2.knockback_multiplier = 1.2
	
	var step3 = ComboStepData.new()
	step3.damage_multiplier = 1.5
	step3.speed_multiplier = 0.9
	step3.hit_timing = 0.5
	
	# Замах 3
	step3.windup_rotation = Vector3(15, 80, -25)
	step3.windup_position = Vector3(0.1, 0.05, -0.2)
	# Удар 3
	step3.strike_rotation = Vector3(-5, 0, 0)
	step3.strike_position = Vector3(-0.05, -0.05, 0.3)
	
	step3.hit_stop_duration = 0.08
	step3.camera_shake_strength = 1.8
	step3.knockback_multiplier = 1.5
	
	combo_steps = [step1, step2, step3]
	print("✅ Created 3 default combo steps")

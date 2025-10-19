# combo_step_data.gd
@tool  # ✅ Для кастомных property hints
class_name ComboStepData extends Resource

@export_group("Damage")
## Множитель урона для этого шага комбо (1.0 = базовый урон оружия)
@export_range(0.1, 5.0, 0.05, "or_greater") var damage_multiplier: float = 1.0

@export_group("Timing")
## Скорость анимации атаки (1.0 = нормальная, <1.0 = медленнее, >1.0 = быстрее)
@export_range(0.1, 3.0, 0.05) var speed_multiplier: float = 1.0

## Доля длительности свинга до начала окна попадания (0.0-1.0)
## Например: 0.4 = хитбокс активируется на 40% анимации
@export_range(0.0, 1.0, 0.05) var hit_timing: float = 0.4

@export_group("Animation - Windup")
## Позиция оружия во время замаха (смещение относительно idle)
@export var windup_position: Vector3 = Vector3(0.05, 0.0, 0.05)

## Вращение оружия во время замаха (градусы по осям X, Y, Z)
@export var windup_rotation: Vector3 = Vector3(-25, 60, -15)

@export_group("Animation - Strike")
## Позиция оружия во время удара (смещение относительно idle)
@export var strike_position: Vector3 = Vector3(-0.08, -0.05, -0.15)

## Вращение оружия во время удара (градусы по осям X, Y, Z)
@export var strike_rotation: Vector3 = Vector3(-15, -70, 30)

@export_group("Effects")
## Длительность остановки времени при попадании (Hit Stop) в секундах
@export_range(0.0, 0.3, 0.01) var hit_stop_duration: float = 0.05

## Сила тряски камеры при попадании (0.0 = нет тряски)
@export_range(0.0, 5.0, 0.1, "or_greater") var camera_shake_strength: float = 1.0

## Множитель отбрасывания врага при попадании
@export_range(0.0, 5.0, 0.1, "or_greater") var knockback_multiplier: float = 1.0

# ✅ Helper функции для удобства использования

## Возвращает общую длительность этого шага в секундах
func get_total_duration(base_duration: float) -> float:
	return base_duration * speed_multiplier

## Возвращает время до начала окна попадания в секундах
func get_hit_window_time(base_duration: float) -> float:
	return get_total_duration(base_duration) * hit_timing

## Проверяет, является ли атака "финишером" (мощная атака)
func is_finisher() -> bool:
	return damage_multiplier >= 1.5

## Возвращает относительную силу атаки (для ИИ/приоритетов)
func get_attack_power() -> float:
	return damage_multiplier * camera_shake_strength * knockback_multiplier

## Возвращает время восстановления после атаки в секундах
func get_recovery_time(base_duration: float) -> float:
	return get_total_duration(base_duration) * (1.0 - hit_timing)

## Копирует все параметры из другого ComboStepData
func copy_from(other: ComboStepData) -> void:
	if not other:
		return
	
	damage_multiplier = other.damage_multiplier
	speed_multiplier = other.speed_multiplier
	hit_timing = other.hit_timing
	
	windup_position = other.windup_position
	windup_rotation = other.windup_rotation
	strike_position = other.strike_position
	strike_rotation = other.strike_rotation
	
	hit_stop_duration = other.hit_stop_duration
	camera_shake_strength = other.camera_shake_strength
	knockback_multiplier = other.knockback_multiplier

## Для отладки - выводит все параметры атаки
func debug_print() -> void:
	print("=== ComboStepData Debug ===")
	print("  Damage: x", damage_multiplier)
	print("  Speed: x", speed_multiplier)
	print("  Hit Timing: ", hit_timing * 100, "%")
	print("  Windup Pos: ", windup_position)
	print("  Windup Rot: ", windup_rotation)
	print("  Strike Pos: ", strike_position)
	print("  Strike Rot: ", strike_rotation)
	print("  Shake: ", camera_shake_strength)
	print("=========================")

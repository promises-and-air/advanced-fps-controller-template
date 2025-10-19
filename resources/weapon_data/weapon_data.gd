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

@export_group("Animation")
@export var swing_arc: Vector3 = Vector3(50, -15, 25)
@export var swing_duration: float = 0.5
@export_range(0.0, 1.0) var hit_timing: float = 0.4

@export_group("Combo System")
@export var combo_count: int = 3
@export var combo_window: float = 1.0

# ✅ НОВОЕ: Параметры для каждого удара комбо
@export var combo_1_damage_multiplier: float = 1.0     # 100% урона
@export var combo_1_speed_multiplier: float = 1.0      # Обычная скорость

@export var combo_2_damage_multiplier: float = 1.2     # 120% урона
@export var combo_2_speed_multiplier: float = 1.1      # Чуть быстрее

@export var combo_3_damage_multiplier: float = 1.5     # 150% урона (финишер!)
@export var combo_3_speed_multiplier: float = 0.9      # Чуть медленнее, но мощнее

extends Resource
class_name WeaponData

@export var name: String = ""
@export var idle_anim: String = ""
@export var walk_anim: String = ""
@export var attack_anim: String = ""  # Оставляем для совместимости

# НОВОЕ - комбо атаки
@export var attack1_anim: String = ""  # Light attack
@export var attack2_anim: String = ""  # Medium attack  
@export var attack3_anim: String = ""  # Heavy attack

@export var equip_anim: String = ""
@export var unequip_anim: String = ""
@export var equip_time: float = 1.0
@export var unequip_time: float = 0.5

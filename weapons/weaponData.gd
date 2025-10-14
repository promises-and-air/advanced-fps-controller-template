extends Resource
class_name WeaponData

# Группируем все основные параметры оружия
@export var name: String = "Unnamed"
@export var idle_anim: String = "idle"
@export var walk_anim: String = "walk"
@export var attack_anim: String = ""
@export var equip_anim: String = ""
@export var unequip_anim: String = ""
@export var equip_time: float = 0.4
@export var unequip_time: float = 0.4

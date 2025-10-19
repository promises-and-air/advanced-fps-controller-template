# weapon_manager.gd
extends Node3D
class_name WeaponManager

const SWORD_SCENE = preload("res://scenes/weapons/sword.tscn")

var current_weapon: BaseWeapon = null
var can_attack: bool = true
var is_attacking: bool = false

@onready var hands_mesh: Node3D = get_node_or_null("../Hands")

var weapon_hitbox_sync: Node3D = null


func _ready() -> void:
	print("✅ WeaponManager READY")
	
	weapon_hitbox_sync = _find_weapon_hitbox()
	
	if weapon_hitbox_sync:
		print("✅ Found weapon hitbox syncer")


func _find_weapon_hitbox() -> Node3D:
	var paths = [
		"../../../../../WeaponHitbox",
		"../../../../../../Head/WeaponHitbox",
		"../../../../../../../PlayerCharacterV2/Head/WeaponHitbox"
	]
	
	for path in paths:
		var node = get_node_or_null(path)
		if node:
			return node
	
	var player = get_tree().get_first_node_in_group("player")
	if player:
		return player.find_child("WeaponHitbox", true, false)
	
	return null


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("weapon_1"):
		unequip_weapon()
	
	if Input.is_action_just_pressed("weapon_2"):
		equip_weapon(SWORD_SCENE)
	
	# ✅ ИЗМЕНЕНО: Разрешаем атаку даже во время предыдущей (для комбо)
	if Input.is_action_just_pressed("attack") and current_weapon:
		if can_attack or (is_attacking and _can_continue_combo()):
			attack()


func _can_continue_combo() -> bool:
	# Проверяем что ещё в окне комбо
	if not current_weapon:
		return false
	
	return current_weapon.combo_active


func equip_weapon(weapon_scene: PackedScene) -> void:
	if current_weapon:
		current_weapon.queue_free()
		current_weapon = null
	
	current_weapon = weapon_scene.instantiate() as BaseWeapon
	add_child(current_weapon)
	
	if hands_mesh:
		hands_mesh.visible = false
	
	if weapon_hitbox_sync:
		weapon_hitbox_sync.set_weapon(current_weapon)
	
	var weapon_name = current_weapon.weapon_data.weapon_name if current_weapon.weapon_data else "Unknown"
	print("⚔️ Equipped: ", weapon_name)


func unequip_weapon() -> void:
	if current_weapon:
		current_weapon.queue_free()
		current_weapon = null
	
	if hands_mesh:
		hands_mesh.visible = true
	
	if weapon_hitbox_sync:
		weapon_hitbox_sync.set_weapon(null)


func attack() -> void:
	if not current_weapon:
		return
	
	is_attacking = true
	can_attack = false
	
	# ✅ НОВОЕ: Получаем индекс комбо
	var combo_index = current_weapon.get_combo_index() if current_weapon.has_method("get_combo_index") else 0
	
	# Визуальная анимация
	current_weapon.attack()
	
	# Активация hitbox с задержкой
	if weapon_hitbox_sync and current_weapon.weapon_data:
		var hit_timing = current_weapon.weapon_data.hit_timing
		var swing_duration = current_weapon.weapon_data.swing_duration
		var activation_delay = swing_duration * hit_timing
		
		await get_tree().create_timer(activation_delay).timeout
		
		# Передаём индекс комбо в hitbox
		if weapon_hitbox_sync.has_method("set_combo_index"):
			weapon_hitbox_sync.set_combo_index(combo_index)
		
		weapon_hitbox_sync.set_attacking(true)
		
		await get_tree().create_timer(swing_duration * 0.4).timeout
		
		weapon_hitbox_sync.set_attacking(false)
	
	# Cooldown
	if current_weapon and current_weapon.weapon_data:
		await get_tree().create_timer(current_weapon.weapon_data.swing_duration * 0.3).timeout
	else:
		await get_tree().create_timer(0.2).timeout
	
	can_attack = true
	is_attacking = false

# weapon_hitbox_sync.gd
extends Node3D

@onready var hitbox: Area3D = $Hitbox
@onready var camera: Camera3D = $"../CameraHolder/CameraShaker/Camera"

var current_weapon: BaseWeapon = null
var is_attacking: bool = false
var hitbox_shape: CollisionShape3D
var hit_enemies: Array = []
var current_combo_index: int = 0
const DAMAGE_NUMBER = preload("res://Scenes/damage_number.tscn")

func _ready() -> void:
	if hitbox:
		hitbox.area_entered.connect(_on_hitbox_area_entered)
		hitbox.monitoring = false
		print("✅ WeaponHitbox syncer ready")
	else:
		push_error("❌ Hitbox not found!")
	
	if camera and camera.has_method("start_hit_shake"):
		print("✅ Camera hit shake available")
	else:
		push_warning("⚠️ Camera hit shake not available")


func set_weapon(weapon: BaseWeapon) -> void:
	current_weapon = weapon
	
	if weapon:
		_create_hitbox_for_weapon()
		print("✅ Weapon set: ", weapon.name)
	else:
		_clear_hitbox()
		
func set_combo_index(index: int) -> void:
	current_combo_index = index
	print("🥊 Combo index set: ", index + 1)


func _create_hitbox_for_weapon() -> void:
	_clear_hitbox()
	
	var attack_range = 1.5
	if current_weapon and current_weapon.weapon_data:
		attack_range = current_weapon.weapon_data.attack_range
	
	hitbox_shape = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = attack_range
	hitbox_shape.shape = sphere
	hitbox_shape.position = Vector3(0, 0, -1.0)
	
	hitbox.add_child(hitbox_shape)
	
	print("✅ Hitbox created: range=", attack_range, "m")


func _clear_hitbox() -> void:
	if hitbox_shape:
		hitbox_shape.queue_free()
		hitbox_shape = null


func _physics_process(_delta: float) -> void:
	if not camera:
		return
	
	# Синхронизация с камерой
	global_position = camera.global_position
	global_rotation = camera.global_rotation


func set_attacking(attacking: bool) -> void:
	is_attacking = attacking
	
	if hitbox:
		hitbox.monitoring = attacking
	
	if attacking:
		hit_enemies.clear()
		print("⚔️ HITBOX ACTIVE")
	else:
		print("💤 Hitbox inactive")



func _on_hitbox_area_entered(area: Area3D) -> void:
	if not is_attacking:
		return
	
	if area.name == "Hurtbox":
		var enemy = area.get_parent()
		
		if enemy in hit_enemies:
			return
		
		hit_enemies.append(enemy)
		
		if enemy and enemy.has_node("Health"):
			var health = enemy.get_node("Health") as Health
			
			# ✅ ИЗМЕНЕНО: Рассчитываем урон с множителем комбо
			var base_damage = 10
			var damage_multiplier = 1.0
			
			if current_weapon and current_weapon.weapon_data:
				base_damage = current_weapon.weapon_data.damage
				
				# Получаем множитель урона текущего комбо
				if current_weapon.has_method("get_combo_damage_multiplier"):
					damage_multiplier = current_weapon.get_combo_damage_multiplier()
			
			var final_damage = int(base_damage * damage_multiplier)
			
			print("═══════════════════════════")
			print("💥 HIT CONFIRMED!")
			print("🥊 Combo: ", current_combo_index)
			print("💪 Base damage: ", base_damage)
			print("📈 Multiplier: ", damage_multiplier, "x")
			print("💥 Final damage: ", final_damage)
			
			# Local hit stop (дольше для финишера)
			var hit_stop_duration = 0.05
			if current_combo_index == 3:
				hit_stop_duration = 0.08  # Финишер = дольше freeze
			_local_hit_stop(hit_stop_duration, enemy)
			
			# Screen shake (сильнее для финишера)
			if camera and camera.has_method("start_hit_shake"):
				# Финишер = больше shake
				if current_combo_index == 3:
					camera.start_hit_shake()  # Можно передать параметр если есть
				else:
					camera.start_hit_shake()
			
			# Knockback (сильнее для финишера)
			if enemy.has_method("apply_knockback"):
				var knockback_dir = (enemy.global_position - camera.global_position).normalized()
				var knockback_force = 5.0 * damage_multiplier  # Масштабируем knockback
				enemy.apply_knockback(knockback_dir, knockback_force)
			
			# Damage number
			_spawn_damage_number(area.global_position, final_damage)
			
			# Damage
			health.take_damage(final_damage)
			
			print("═══════════════════════════")


func _local_hit_stop(duration: float, enemy: Node) -> void:
	print("⏸️ Local hit stop started (", duration, "s)")
	
	# 1. Пауза анимации оружия
	if current_weapon and current_weapon.has_method("pause_animation"):
		current_weapon.pause_animation()
	
	# ✅ ИЗМЕНЕНО: НЕ останавливаем physics врага
	# Это позволит knockback сработать сразу
	# var enemy_was_processing = false
	# if enemy is CharacterBody3D:
	# 	enemy_was_processing = enemy.is_physics_processing()
	# 	enemy.set_physics_process(false)
	# 	enemy.velocity = Vector3.ZERO
	
	# 2. Ждём
	await get_tree().create_timer(duration, true, false, true).timeout
	
	# 3. Возобновляем анимацию оружия
	if current_weapon and current_weapon.has_method("resume_animation"):
		current_weapon.resume_animation()
	
	# ✅ Убрали возобновление physics (т.к. не останавливали)
	# if enemy is CharacterBody3D and enemy_was_processing:
	# 	enemy.set_physics_process(true)
	
	print("▶️ Local hit stop finished")

func _spawn_damage_number(pos: Vector3, damage: int) -> void:
	var dmg_number = DAMAGE_NUMBER.instantiate()
	get_tree().root.add_child(dmg_number)
	dmg_number.global_position = pos + Vector3(0, 1.5, 0)  # Над врагом
	dmg_number.set_damage(damage)
	print("💯 Damage number spawned: ", damage)

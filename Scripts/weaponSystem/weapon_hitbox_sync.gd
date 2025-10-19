# weapon_hitbox_sync.gd
extends Node3D
class_name WeaponHitboxSync

# ==============================================================================
# ⬇️ Свойства с @onready (Оптимизация: более надёжный доступ)
# ==============================================================================
@onready var hitbox: Area3D = $Hitbox
@onready var camera: Camera3D = get_viewport().get_camera_3d()

# ==============================================================================
# ⬇️ Внутренние переменные
# ==============================================================================
var current_weapon: BaseWeapon = null
var is_attacking: bool = false
var hitbox_shape: CollisionShape3D = null
var hit_enemies: Array[Node] = []
var current_combo_index: int = -1
var current_step_data: ComboStepData = null

# Кэшируем сцену
const DAMAGE_NUMBER = preload("res://scenes/damage_number.tscn")

var damage_number_parent: Node = null

# ==============================================================================
# ⬇️ НАСТРОЙКИ (Константы и Экспорты)
# ==============================================================================
@export_group("Combat Settings")
@export var base_damage: int = 10
@export var base_knockback_force: float = 5.0
@export var hitbox_active_duration: float = 0.15 

@export_group("Damage Numbers")
@export var damage_number_offset: Vector3 = Vector3(0, 1.5, 0)
@export var damage_number_enabled: bool = true

@export_group("Debug")
@export var debug_mode: bool = false
@export var debug_draw_hitbox: bool = false
@export var debug_print_hits: bool = true

# ==============================================================================
# ⬇️ Godot Lifecycle Methods
# ==============================================================================

func _ready() -> void:
	if hitbox:
		# CONNECT_DEFERRED для обработки попаданий после физики
		hitbox.area_entered.connect(_on_hitbox_area_entered, CONNECT_DEFERRED)
		hitbox.monitoring = false
		if debug_mode: print("✅ WeaponHitboxSync ready at: ", get_path())
	else:
		push_error("❌ Hitbox Area3D not found!")
	
	if not camera:
		push_warning("⚠️ Camera not found in Viewport!")
	
	damage_number_parent = get_tree().current_scene
	if not damage_number_parent:
		damage_number_parent = get_tree().root.get_child(0)
	
	if debug_draw_hitbox:
		_create_debug_mesh()

func _physics_process(_delta: float) -> void:
	if not camera:
		return
	
	global_position = camera.global_position
	global_rotation = camera.global_rotation

# ==============================================================================
# ⬇️ Public API
# ==============================================================================

func set_weapon(weapon: BaseWeapon) -> void:
	current_weapon = weapon
	
	if weapon:
		_create_hitbox_for_weapon()
		if debug_mode: print("✅ Weapon set: ", weapon.name)
	else:
		_clear_hitbox()

func activate_hitbox(combo_index: int, step_data: ComboStepData) -> void:
	if is_attacking:
		if debug_mode: push_warning("Attempted to activate hitbox while already attacking.")
		return
		
	is_attacking = true
	current_combo_index = combo_index
	current_step_data = step_data
	
	if hitbox:
		hitbox.monitoring = true
	
	hit_enemies.clear()
	
	_set_hitbox_active_timer()
	
	if debug_mode:
		print("⚔️ HITBOX ACTIVE (Combo ", combo_index + 1, ")")

func deactivate_hitbox() -> void:
	if not is_attacking:
		return
		
	is_attacking = false
	current_step_data = null
	
	if hitbox:
		hitbox.monitoring = false
	
	if debug_mode:
		print("💤 Hitbox inactive")

# ==============================================================================
# ⬇️ Private Methods - Hitbox Management (Skipped for brevity, identical to last correction)
# ==============================================================================
func _create_hitbox_for_weapon() -> void:
	_clear_hitbox()
	var attack_range = 1.5
	if current_weapon and current_weapon.weapon_data:
		attack_range = current_weapon.weapon_data.attack_range
	
	hitbox_shape = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = attack_range
	hitbox_shape.shape = sphere
	hitbox_shape.position = Vector3(0, 0, -attack_range * 0.5) 
	
	hitbox.add_child(hitbox_shape)
	
	if debug_draw_hitbox:
		var debug_mesh: MeshInstance3D = hitbox.get_node_or_null("DebugHitbox")
		if debug_mesh and debug_mesh.mesh is SphereMesh:
			var sphere_mesh: SphereMesh = debug_mesh.mesh
			sphere_mesh.radius = attack_range
			if debug_mesh.get_parent() == hitbox:
				debug_mesh.position = hitbox_shape.position

func _clear_hitbox() -> void:
	if hitbox_shape and is_instance_valid(hitbox_shape):
		hitbox_shape.queue_free()
		hitbox_shape = null

func _create_debug_mesh() -> void:
	if hitbox.has_node("DebugHitbox"): return
	var debug_mesh = MeshInstance3D.new()
	var sphere_mesh = SphereMesh.new()
	sphere_mesh.radius = 1.5 
	debug_mesh.mesh = sphere_mesh
	
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0, 0, 0.3)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	debug_mesh.material_override = mat
	
	debug_mesh.name = "DebugHitbox"
	hitbox.add_child(debug_mesh)


# ==============================================================================
# ⬇️ Private Methods - Timers and Hit Stop
# ==============================================================================

func _set_hitbox_active_timer() -> void:
	var active_duration = hitbox_active_duration
	var current_attack_index = current_combo_index
	
	await get_tree().create_timer(active_duration).timeout
	
	if current_attack_index == current_combo_index and is_attacking:
		deactivate_hitbox()

func _apply_local_hit_stop(duration: float) -> void:
	if duration <= 0: return
		
	if current_weapon and current_weapon.has_method("pause_animation"):
		current_weapon.pause_animation()
	
	# 💡 ИСПРАВЛЕНО: Таймер игнорирует time_scale (process_always=true, ignore_time_scale=true)
	await get_tree().create_timer(duration, true, false, true).timeout
	
	if not is_instance_valid(self):
		return
		
	if current_weapon and current_weapon.has_method("resume_animation"):
		current_weapon.resume_animation()

func _apply_knockback_delayed(enemy: Node, multiplier: float, delay: float) -> void:
	var enemy_ref = weakref(enemy)
	var camera_ref = weakref(camera)
	
	# 💡 ИСПРАВЛЕНО: Таймер игнорирует time_scale (process_always=true, ignore_time_scale=true)
	await get_tree().create_timer(delay, true, false, true).timeout
	
	var enemy_node = enemy_ref.get_ref()
	var camera_node = camera_ref.get_ref()
	
	if not enemy_node or not camera_node:
		return
	
	if enemy_node.has_method("apply_knockback"):
		var knockback_dir = (enemy_node.global_position - camera_node.global_position).normalized()
		var knockback_force = base_knockback_force * multiplier
		enemy_node.apply_knockback(knockback_dir, knockback_force)

# ==============================================================================
# ⬇️ Private Methods - Hit Processing
# ==============================================================================

func _on_hitbox_area_entered(area: Area3D) -> void:
	# 💡 ИСПРАВЛЕНО: Проверка на группу "hurtbox"
	if not is_attacking or not area.is_in_group("hurtbox"):
		return
	
	var enemy: Node = area.get_parent()
	
	if enemy in hit_enemies:
		return
	
	hit_enemies.append(enemy)
	
	var health: Health = enemy.get_node_or_null("Health") as Health
	if not health:
		if debug_mode: print("Enemy does not have a 'Health' node or it's not a Health script.")
		return
		
	# --- Расчёт урона ---
	var weapon_base_damage = base_damage
	if current_weapon and current_weapon.weapon_data:
		weapon_base_damage = current_weapon.weapon_data.damage
	
	var damage_multiplier = 1.0
	var hit_stop_duration = 0.05
	var camera_shake_strength = 1.0
	var knockback_multiplier = 1.0
	
	if current_step_data:
		damage_multiplier = current_step_data.damage_multiplier
		hit_stop_duration = current_step_data.hit_stop_duration
		camera_shake_strength = current_step_data.camera_shake_strength
		knockback_multiplier = current_step_data.knockback_multiplier
		
	var final_damage = int(weapon_base_damage * damage_multiplier)
	
	if debug_mode or debug_print_hits:
		print("═══════════════════════════")
		print("💥 HIT CONFIRMED!")
		print("💥 Final damage: ", final_damage)
		print("═══════════════════════════")
	
	# --- ЭФФЕКТЫ ---
	_apply_local_hit_stop(hit_stop_duration) 
	
	if camera and camera.has_method("start_hit_shake"):
		camera.start_hit_shake(camera_shake_strength) 
	
	if enemy.has_method("apply_stun"):
		enemy.apply_stun(hit_stop_duration)
	
	health.take_damage(final_damage)
	
	_apply_knockback_delayed(enemy, knockback_multiplier, hit_stop_duration)
	
	_spawn_damage_number(area.global_position, final_damage)

func _spawn_damage_number(pos: Vector3, damage: int) -> void:
	if not damage_number_enabled: return
	
	if not is_instance_valid(damage_number_parent):
		push_error("Damage number parent invalid!")
		damage_number_parent = get_tree().root.get_child(0)
		if not is_instance_valid(damage_number_parent): return
	
	var dmg_number = DAMAGE_NUMBER.instantiate()
	damage_number_parent.add_child(dmg_number)
	dmg_number.global_position = pos + damage_number_offset
	
	if dmg_number.has_method("set_damage"):
		dmg_number.set_damage(damage)

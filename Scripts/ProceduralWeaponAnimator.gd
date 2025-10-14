extends Node
class_name ProceduralWeaponAnimator

@export var weapon_root: Node3D  # Теперь это весь PLA!
@export var attack_speed_multiplier: float = 1.0

var is_animating: bool = false
var current_tween: Tween = null

# Сохраняем исходную transform
var original_position: Vector3
var original_rotation: Vector3

func _ready() -> void:
	if weapon_root:
		original_position = weapon_root.position
		original_rotation = weapon_root.rotation_degrees
		print("✅ WeaponAnimator: Animating entire weapon root")
		print("   Node: %s" % weapon_root.name)
		print("   Position: %s" % original_position)
		print("   Rotation: %s" % original_rotation)
	else:
		push_error("❌ WeaponAnimator: weapon_root is NULL!")

func play_attack(combo_index: int, duration: float = 0.3) -> void:
	if is_animating and current_tween:
		current_tween.kill()
	
	is_animating = true
	
	match combo_index:
		1:
			await animate_light_attack(duration)
		2:
			await animate_medium_attack(duration)
		3:
			await animate_heavy_attack(duration)
		_:
			print("⚠️ Unknown combo index: %d" % combo_index)
	
	is_animating = false

# УМЕНЬШЕННЫЕ значения для меньшего смещения рук
func animate_light_attack(duration: float) -> void:
	if not weapon_root:
		return
	
	print("🗡️ Playing Light Attack")
	
	var total_time = duration / attack_speed_multiplier
	var windup_time = total_time * 0.25
	var strike_time = total_time * 0.2
	var recovery_time = total_time * 0.55
	
	current_tween = create_tween()
	current_tween.set_parallel(true)
	
	# Windup (небольшой замах)
	current_tween.tween_property(weapon_root, "position", 
		original_position + Vector3(-0.08, 0.08, 0.05), windup_time)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(-20, -12, -12), windup_time)
	
	# Strike (быстрый взмах)
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position + Vector3(0.12, -0.08, -0.03), strike_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(25, 15, 15), strike_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	# Recovery
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position, recovery_time).set_ease(Tween.EASE_OUT)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation, recovery_time).set_ease(Tween.EASE_OUT)
	
	await current_tween.finished

func animate_medium_attack(duration: float) -> void:
	if not weapon_root:
		return
	
	print("🗡️ Playing Medium Attack")
	
	var total_time = duration / attack_speed_multiplier
	var windup_time = total_time * 0.3
	var strike_time = total_time * 0.25
	var recovery_time = total_time * 0.45
	
	current_tween = create_tween()
	current_tween.set_parallel(true)
	
	# Windup
	current_tween.tween_property(weapon_root, "position", 
		original_position + Vector3(-0.15, 0.03, 0.05), windup_time)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(8, -30, -8), windup_time)
	
	# Strike
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position + Vector3(0.18, 0.0, -0.06), strike_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(5, 35, 12), strike_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	
	# Recovery
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position, recovery_time).set_ease(Tween.EASE_OUT)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation, recovery_time).set_ease(Tween.EASE_OUT)
	
	await current_tween.finished

func animate_heavy_attack(duration: float) -> void:
	if not weapon_root:
		return
	
	print("🗡️🗡️🗡️ Playing HEAVY Attack!")
	
	var total_time = duration / attack_speed_multiplier
	var windup_time = total_time * 0.4
	var strike_time = total_time * 0.2
	var recovery_time = total_time * 0.4
	
	current_tween = create_tween()
	current_tween.set_parallel(true)
	
	# Windup (большой замах вверх)
	current_tween.tween_property(weapon_root, "position", 
		original_position + Vector3(0.0, 0.2, 0.12), windup_time) \
		.set_ease(Tween.EASE_OUT)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(-60, 0, -5), windup_time) \
		.set_ease(Tween.EASE_OUT)
	
	# Strike (мощный удар вниз)
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position + Vector3(0.0, -0.15, -0.12), strike_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation + Vector3(45, 0, 3), strike_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	
	# Recovery
	current_tween.chain().tween_property(weapon_root, "position", 
		original_position, recovery_time).set_ease(Tween.EASE_OUT)
	current_tween.tween_property(weapon_root, "rotation_degrees", 
		original_rotation, recovery_time).set_ease(Tween.EASE_OUT)
	
	await current_tween.finished

func stop_animation() -> void:
	if current_tween:
		current_tween.kill()
	is_animating = false
	if weapon_root:
		weapon_root.position = original_position
		weapon_root.rotation_degrees = original_rotation

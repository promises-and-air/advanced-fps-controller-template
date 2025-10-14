extends StaticBody3D
class_name TestEnemy

## Health settings
@export var max_health: float = 1000.0
var current_health: float

## References
@onready var mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	
	# Проверка что mesh существует
	if not mesh:
		push_error("❌ TestEnemy: MeshInstance3D not found!")
		return
	
	# Получаем материал и красим в красный
	var material = mesh.get_active_material(0)
	if material and material is StandardMaterial3D:
		material.albedo_color = Color.RED
	
	print("✅ Enemy '", name, "' spawned")
	print("   Position: ", global_position)
	print("   Health: ", max_health)
	print("   Collision Layer: ", collision_layer)
	print("   Collision Mask: ", collision_mask)


func take_damage(amount: float) -> void:
	current_health -= amount
	
	var health_percent = int(current_health / max_health * 100)
	
	print("🩸 ", name, " took ", amount, " damage!")
	print("   Health: ", current_health, "/", max_health, " (", health_percent, "%)")
	
	# Visual feedback
	flash_white()
	
	# Death check
	if current_health <= 0:
		die()


func flash_white() -> void:
	"""Мигание белым при получении урона"""
	if not mesh:
		return
	
	var material = mesh.get_active_material(0)
	if material and material is StandardMaterial3D:
		# Сохраняем оригинальный цвет
		var original_color = material.albedo_color
		
		# Белый
		material.albedo_color = Color.WHITE
		await get_tree().create_timer(0.1).timeout
		
		# Возврат к оригиналу
		material.albedo_color = original_color


func die() -> void:
	"""Смерть врага"""
	print("💀 ", name, " died!")
	
	# Убираем из группы
	remove_from_group("enemies")
	
	# Анимация исчезновения
	if mesh:
		var tween = create_tween()
		tween.set_parallel(true)
		
		# Уменьшаем размер
		tween.tween_property(mesh, "scale", Vector3.ZERO, 0.3)
		
		# Крутим
		tween.tween_property(mesh, "rotation", Vector3(PI, PI, 0), 0.3)
		
		await tween.finished
	
	# Удаляем из сцены
	queue_free()

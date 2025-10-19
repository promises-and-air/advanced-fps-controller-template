# health_bar.gd
extends Node3D

@export var health_node_path: NodePath
@export var bar_width: float = 1.0
@export var bar_height: float = 0.1
@export var offset_y: float = 2.0

var health: Health
var bar_mesh: MeshInstance3D
var bar_material: StandardMaterial3D


func _ready() -> void:
	# Получаем Health node
	if health_node_path:
		health = get_node(health_node_path) as Health
	else:
		health = get_parent().get_node_or_null("Health") as Health
	
	if not health:
		push_error("Health node not found!")
		return
	
	health.health_changed.connect(_on_health_changed)
	
	_create_health_bar()
	_update_bar()


func _create_health_bar() -> void:
	# Создаём меш для HP bar
	bar_mesh = MeshInstance3D.new()
	add_child(bar_mesh)
	
	# 💡 ИСПРАВЛЕНИЕ: Вернули создание геометрии (BoxMesh)!
	var box_mesh = BoxMesh.new()
	box_mesh.size = Vector3(bar_width, bar_height, 0.02)
	bar_mesh.mesh = box_mesh
	
	# Материал
	bar_material = StandardMaterial3D.new()
	bar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_material.albedo_color = Color.GREEN
	
	# ✅ Оптимизация: Включаем Billboard в материале (вместо _process)
	bar_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED 
	
	bar_mesh.material_override = bar_material
	
	# Позиция над головой.
	bar_mesh.position = Vector3(0, offset_y, 0)


# ❌ Удалена функция _process (она больше не нужна!)


func _on_health_changed(current: float, max_value: float) -> void:
	_update_bar()


func _update_bar() -> void:
	if not health or not bar_mesh:
		return
	
	var health_percent = health.current_health / health.max_health
	
	# 1. 🛑 УДАЛИТЬ: bar_mesh.scale.x = health_percent
	
	# 2. ✅ ИСПРАВЛЕНИЕ: Создаем новую геометрию с правильной шириной
	var current_bar_width = bar_width * health_percent
	
	var box_mesh = BoxMesh.new()
	box_mesh.size = Vector3(current_bar_width, bar_height, 0.02)
	bar_mesh.mesh = box_mesh
	
	# 3. Смещение полосы влево, чтобы выглядело как "уменьшение"
	# Полоса должна сдвигаться на половину разницы между полной и текущей шириной
	var x_offset = (bar_width - current_bar_width) / 2.0
	bar_mesh.position.x = -x_offset
	
	# Сохраняем вертикальный сдвиг
	bar_mesh.position.y = offset_y 
	
	# 4. Меняем цвет в зависимости от HP
	if health_percent > 0.6:
		bar_material.albedo_color = Color.GREEN
	elif health_percent > 0.3:
		bar_material.albedo_color = Color.ORANGE
	else:
		bar_material.albedo_color = Color.RED
	
	# Важно: Снова применить материал, чтобы он был привязан к новому мешу
	# В некоторых случаях Godot может потерять материал при смене меша.
	bar_mesh.material_override = bar_material

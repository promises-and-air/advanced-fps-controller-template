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
	
	var box_mesh = BoxMesh.new()
	box_mesh.size = Vector3(bar_width, bar_height, 0.02)
	bar_mesh.mesh = box_mesh
	
	# Материал
	bar_material = StandardMaterial3D.new()
	bar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_material.albedo_color = Color.GREEN
	bar_mesh.material_override = bar_material
	
	# Позиция над головой
	bar_mesh.position = Vector3(0, offset_y, 0)
	
	# Billboard (всегда смотрит на камеру)
	bar_mesh.top_level = true


func _process(_delta: float) -> void:
	if not bar_mesh:
		return
	
	# Billboard эффект - смотрит на камеру
	var camera = get_viewport().get_camera_3d()
	if camera:
		bar_mesh.global_position = global_position + Vector3(0, offset_y, 0)
		bar_mesh.look_at(camera.global_position, Vector3.UP)


func _on_health_changed(current: float, max_value: float) -> void:
	_update_bar()


func _update_bar() -> void:
	if not health or not bar_mesh:
		return
	
	var health_percent = health.current_health / health.max_health
	
	# Масштабируем bar
	bar_mesh.scale.x = health_percent
	
	# Меняем цвет в зависимости от HP
	if health_percent > 0.6:
		bar_material.albedo_color = Color.GREEN
	elif health_percent > 0.3:
		bar_material.albedo_color = Color.ORANGE
	else:
		bar_material.albedo_color = Color.RED

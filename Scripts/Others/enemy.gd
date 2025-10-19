# enemy.gd
extends CharacterBody3D

@onready var health: Health = $Health
@onready var hurtbox: Area3D = $Hurtbox

var knockback_velocity: Vector3 = Vector3.ZERO
var knockback_friction: float = 12.0

var mesh_data: Array = []  # {mesh: MeshInstance3D, original_materials: Array}
var is_flashing: bool = false

var pending_knockback: Vector3 = Vector3.ZERO


func _ready() -> void:
	if health:
		health.died.connect(_on_died)
		health.health_changed.connect(_on_health_changed)
		print("✅ Enemy spawned: ", name)
		print("   HP: ", health.max_health)
	
	_store_mesh_materials()


func _physics_process(delta: float) -> void:
	if pending_knockback != Vector3.ZERO:
		knockback_velocity = pending_knockback
		pending_knockback = Vector3.ZERO
	
	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.lerp(Vector3.ZERO, knockback_friction * delta)
		move_and_slide()
	else:
		knockback_velocity = Vector3.ZERO
		velocity = Vector3.ZERO


func apply_knockback(direction: Vector3, force: float) -> void:
	var kb = direction.normalized() * force
	
	if is_physics_processing():
		knockback_velocity = kb
	else:
		pending_knockback = kb


func _on_health_changed(current: float, max_value: float) -> void:
	print("💔 Enemy HP: ", current, "/", max_value, " (", int(current/max_value*100), "%)")
	_flash_red()


func _on_died() -> void:
	print("💀 Enemy died: ", name)
	queue_free()


# Находим все меши и сохраняем их материалы
func _store_mesh_materials() -> void:
	mesh_data.clear()
	_recursive_store_materials(self)
	print("🔍 Stored materials from ", mesh_data.size(), " meshes")


func _recursive_store_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var materials: Array = []
		
		# Сохраняем ВСЕ материалы (override и встроенные)
		for i in range(node.mesh.get_surface_count()):
			var mat = node.get_surface_override_material(i)
			if not mat:
				mat = node.mesh.surface_get_material(i)
			materials.append(mat)
		
		mesh_data.append({
			"mesh": node,
			"original_materials": materials
		})
	
	for child in node.get_children():
		_recursive_store_materials(child)


# Flash с временным красным материалом
func _flash_red() -> void:
	if is_flashing:
		return
	
	is_flashing = true
	
	# Создаём красный материал
	var red_mat = StandardMaterial3D.new()
	red_mat.albedo_color = Color(1.0, 0.2, 0.2)
	red_mat.emission_enabled = true
	red_mat.emission = Color(1.0, 0.0, 0.0)
	red_mat.emission_energy = 1.5
	red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	# Применяем ко всем мешам
	for data in mesh_data:
		var mesh: MeshInstance3D = data["mesh"]
		for i in range(mesh.mesh.get_surface_count()):
			mesh.set_surface_override_material(i, red_mat)
	
	print("🔴 Flash RED applied")
	
	# Ждём
	await get_tree().create_timer(0.15).timeout
	
	# Возвращаем оригинальные материалы
	for data in mesh_data:
		var mesh: MeshInstance3D = data["mesh"]
		var materials: Array = data["original_materials"]
		
		for i in range(materials.size()):
			mesh.set_surface_override_material(i, null)  # Сбрасываем override
	
	print("✅ Flash restored")
	
	is_flashing = false

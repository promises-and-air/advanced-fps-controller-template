# base_weapon.gd
class_name BaseWeapon extends Node3D

@export var weapon_data: WeaponData

@onready var weapon_mount: Node3D = $WeaponMount 
@onready var weapon_mesh_container: Node3D = $WeaponMount/WeaponMesh 
@onready var combo_reset_timer: Timer = Timer.new()

var current_tween: Tween = null
var current_combo_index: int = 0
var is_combo_active: bool = false
var is_animation_finished: bool = true

var idle_offset: Vector3
var base_mesh_rotation: Vector3

@export_group("Animation Curves")
@export var windup_ease: Tween.EaseType = Tween.EASE_OUT
@export var windup_trans: Tween.TransitionType = Tween.TRANS_CUBIC
@export var strike_ease: Tween.EaseType = Tween.EASE_IN
@export var strike_trans: Tween.TransitionType = Tween.TRANS_SINE
@export var recovery_ease: Tween.EaseType = Tween.EASE_IN_OUT
@export var recovery_trans: Tween.TransitionType = Tween.TRANS_CUBIC

@export_group("Animation Timing")
@export var windup_fraction: float = 0.35
@export var strike_fraction: float = 0.25
@export var recovery_fraction: float = 0.4

@export_group("Animation Intensity")
@export var position_multiplier: float = 1.0
@export var rotation_multiplier: float = 1.0

signal attack_hit_window_started(combo_index: int, step_data: ComboStepData)
signal attack_finished()

func _ready() -> void:
	print("🔧 BaseWeapon READY: ", name)
	
	if position != Vector3.ZERO:
		push_warning("⚠️ BaseWeapon position not (0,0,0). Resetting.")
		position = Vector3.ZERO
	
	if weapon_mount:
		idle_offset = weapon_mount.position
		print("✅ WeaponMount Found. Idle Offset saved: ", idle_offset)
	else:
		push_error("❌ WeaponMount not found! Position animation will fail.")
	
	if weapon_mesh_container:
		base_mesh_rotation = Vector3.ZERO
		weapon_mesh_container.rotation_degrees = base_mesh_rotation
		print("✅ WeaponMeshContainer Found. Rotation reset to 0.")
	else:
		push_error("❌ WeaponMesh container not found! Rotation animation will fail.")

	# ✅ Настройка combo reset таймера
	if not combo_reset_timer.is_inside_tree():
		add_child(combo_reset_timer)
		
	combo_reset_timer.one_shot = true
	combo_reset_timer.timeout.connect(Callable(self, "_on_combo_timeout")) # Используем Callable

	_set_weapon_layer(2)
	
	if not weapon_data:
		push_error("BaseWeapon: weapon_data not assigned!")
	elif weapon_data.get_combo_count() == 0:
		push_warning("BaseWeapon: weapon_data has no combo steps!")

func _set_weapon_layer(layer: int) -> void:
	if not weapon_mesh_container:
		return
	_apply_layer_recursive(weapon_mesh_container, layer)

func _apply_layer_recursive(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		node.layers = 1 << (layer - 1)
	
	for child in node.get_children(): 
		_apply_layer_recursive(child, layer)

func attack() -> void:
	if not is_animation_finished:
		return
	
	if not weapon_data or weapon_data.get_combo_count() == 0:
		push_error("BaseWeapon: Cannot attack without combo steps!")
		return
	
	var combo_count = weapon_data.get_combo_count()
	
	if current_combo_index >= combo_count:
		current_combo_index = 0
	
	print("⚔️ COMBO ATTACK ", current_combo_index + 1, "/", combo_count)
	
	is_animation_finished = false
	is_combo_active = true
	combo_reset_timer.start(weapon_data.combo_window)
	
	var step_data = weapon_data.get_combo_step(current_combo_index)
	
	if step_data:
		_perform_attack_animation(step_data)
		
		var duration = weapon_data.swing_duration * step_data.speed_multiplier
		var hit_delay = duration * step_data.hit_timing
		
		var saved_combo_index = current_combo_index
		
		# ✅ Используем Callable для безопасного bind
		var timer = get_tree().create_timer(hit_delay)
		timer.timeout.connect(Callable(self, "_emit_hit_window").bind(saved_combo_index, step_data), CONNECT_ONE_SHOT)
	
	current_combo_index += 1

# ✅ Безопасная эмиссия сигнала
func _emit_hit_window(combo_idx: int, step_data: ComboStepData) -> void:
	if not is_inside_tree():
		return
	attack_hit_window_started.emit(combo_idx, step_data)

func _perform_attack_animation(step_data: ComboStepData) -> void:
	if not weapon_mount or not weapon_mesh_container:
		return
	_kill_tween()
	
	var duration = weapon_data.swing_duration * step_data.speed_multiplier
	
	current_tween = create_tween()
	current_tween.set_parallel(false)
	
	var windup_rot_offset = step_data.windup_rotation * rotation_multiplier
	var strike_rot_offset = step_data.strike_rotation * rotation_multiplier
	
	var windup_pos = idle_offset + step_data.windup_position * position_multiplier
	var strike_pos = idle_offset + step_data.strike_position * position_multiplier
	
	# Фаза 1: Замах
	current_tween.tween_property(weapon_mesh_container, "rotation_degrees", windup_rot_offset, duration * windup_fraction).set_ease(windup_ease).set_trans(windup_trans)
	current_tween.parallel().tween_property(weapon_mount, "position", windup_pos, duration * windup_fraction).set_ease(windup_ease).set_trans(windup_trans)
	
	# Фаза 2: Удар
	current_tween.tween_property(weapon_mesh_container, "rotation_degrees", strike_rot_offset, duration * strike_fraction).set_ease(strike_ease).set_trans(strike_trans)
	current_tween.parallel().tween_property(weapon_mount, "position", strike_pos, duration * strike_fraction).set_ease(strike_ease).set_trans(strike_trans)
	
	# Фаза 3: Возврат
	current_tween.tween_property(weapon_mesh_container, "rotation_degrees", Vector3.ZERO, duration * recovery_fraction).set_ease(recovery_ease).set_trans(recovery_trans)
	current_tween.parallel().tween_property(weapon_mount, "position", idle_offset, duration * recovery_fraction).set_ease(recovery_ease).set_trans(recovery_trans)
	
	current_tween.finished.connect(_on_animation_complete, CONNECT_ONE_SHOT)

func _on_animation_complete() -> void:
	is_animation_finished = true
	attack_finished.emit()
	
	# 💡 ОЧИСТКА: Убираем reset position = Vector3.ZERO, так как это должно быть константой.
	# Если BaseWeapon не двигается, эта строка избыточна и потенциально опасна.
	weapon_mount.position = idle_offset
	weapon_mesh_container.rotation_degrees = Vector3.ZERO
		
	print("✅ Attack animation complete. Position and Rotation reset.")

func _kill_tween() -> void:
	if current_tween:
		if current_tween.is_valid():
			current_tween.kill()
		current_tween = null

func _on_combo_timeout() -> void:
	if is_animation_finished:
		reset_combo()

func reset_combo() -> void:
	current_combo_index = 0
	is_combo_active = false
	combo_reset_timer.stop()
	print("🔄 Combo reset")

func can_continue_combo() -> bool:
	if not weapon_data:
		return false
	return current_combo_index < weapon_data.get_combo_count() and is_combo_active

func is_attack_finished() -> bool:
	return is_animation_finished

func get_current_combo_index() -> int:
	return current_combo_index

func pause_animation() -> void:
	if current_tween and current_tween.is_valid() and current_tween.is_running():
		current_tween.pause()

func resume_animation() -> void:
	if current_tween and current_tween.is_valid() and not current_tween.is_running():
		current_tween.play()

func _exit_tree() -> void:
	_kill_tween()
	if combo_reset_timer:
		combo_reset_timer.stop()

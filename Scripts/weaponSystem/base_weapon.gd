# base_weapon.gd
class_name BaseWeapon extends Node3D

@export var weapon_data: WeaponData

@onready var weapon_mesh_container: Node3D = $WeaponMesh

var base_rotation: Vector3
var base_position: Vector3
var current_tween: Tween = null

var current_combo_index: int = 0
var combo_timer: float = 0.0
var combo_active: bool = false


func _ready() -> void:
	print("🔧 BaseWeapon READY: ", name)
	base_rotation = rotation
	base_position = position
	
	_set_weapon_layer(2)


func _process(delta: float) -> void:
	if combo_active:
		combo_timer -= delta
		if combo_timer <= 0:
			reset_combo()


func _set_weapon_layer(layer: int) -> void:
	_apply_layer_recursive(weapon_mesh_container, layer)


func _apply_layer_recursive(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		node.layers = 1 << (layer - 1)
	
	for child in node.get_children():
		_apply_layer_recursive(child, layer)


func attack() -> void:
	var combo_count = weapon_data.combo_count if weapon_data else 3
	
	if current_combo_index >= combo_count:
		current_combo_index = 0
	
	print("⚔️ COMBO ATTACK ", current_combo_index + 1, "/", combo_count)
	
	match current_combo_index:
		0:
			_attack_combo_1()
		1:
			_attack_combo_2()
		2:
			_attack_combo_3()
	
	current_combo_index += 1
	combo_active = true
	combo_timer = weapon_data.combo_window if weapon_data else 1.0


func reset_combo() -> void:
	current_combo_index = 0
	combo_active = false
	print("🔄 Combo reset")


# ✅ КОМБО 1: Быстрый горизонтальный удар (разведка)
# КОМБО 1: Быстрый горизонтальный slash (право → лево)
func _attack_combo_1() -> void:
	var duration = _get_combo_duration(0)
	
	current_tween = create_tween()
	current_tween.set_parallel(false)  # ✅ ПОСЛЕДОВАТЕЛЬНО!
	current_tween.set_ease(Tween.EASE_IN_OUT)
	current_tween.set_trans(Tween.TRANS_CUBIC)
	
	# ФАЗА 1: Замах вправо (35% времени)
	var windup_rot = Vector3(-25, 60, -15)
	var windup_pos = base_position + Vector3(0.05, 0.0, 0.05)
	
	var phase1 = create_tween()
	phase1.set_parallel(true)
	phase1.tween_property(self, "rotation_degrees", windup_rot, duration * 0.35).set_ease(Tween.EASE_OUT)
	phase1.tween_property(self, "position", windup_pos, duration * 0.35).set_ease(Tween.EASE_OUT)
	
	await phase1.finished
	
	# ФАЗА 2: Быстрый срез влево (25% времени)
	var strike_rot = Vector3(-15, -70, 30)
	var strike_pos = base_position + Vector3(-0.08, -0.05, -0.15)
	
	var phase2 = create_tween()
	phase2.set_parallel(true)
	phase2.tween_property(self, "rotation_degrees", strike_rot, duration * 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	phase2.tween_property(self, "position", strike_pos, duration * 0.25).set_ease(Tween.EASE_IN)
	
	await phase2.finished
	
	# ФАЗА 3: Follow-through (15% времени)
	var follow_rot = Vector3(-10, -80, 35)
	var follow_pos = base_position + Vector3(-0.1, -0.03, -0.12)
	
	var phase3 = create_tween()
	phase3.set_parallel(true)
	phase3.tween_property(self, "rotation_degrees", follow_rot, duration * 0.15).set_ease(Tween.EASE_OUT)
	phase3.tween_property(self, "position", follow_pos, duration * 0.15).set_ease(Tween.EASE_OUT)
	
	await phase3.finished
	
	# ФАЗА 4: Возврат (25% времени)
	var phase4 = create_tween()
	phase4.set_parallel(true)
	phase4.tween_property(self, "rotation_degrees", base_rotation, duration * 0.25).set_ease(Tween.EASE_IN_OUT)
	phase4.tween_property(self, "position", base_position, duration * 0.25).set_ease(Tween.EASE_IN_OUT)
	
	await phase4.finished
	
	_on_attack_finished()


# КОМБО 2: Вертикальный overhead slash (сверху вниз)
func _attack_combo_2() -> void:
	var duration = _get_combo_duration(1)
	
	current_tween = create_tween()
	current_tween.set_parallel(false)
	
	# ФАЗА 1: Поднятие меча высоко вверх (40% времени)
	var windup_rot = Vector3(-80, 15, -10)
	var windup_pos = base_position + Vector3(0.0, 0.12, -0.08)
	
	var phase1 = create_tween()
	phase1.set_parallel(true)
	phase1.tween_property(self, "rotation_degrees", windup_rot, duration * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	phase1.tween_property(self, "position", windup_pos, duration * 0.4).set_ease(Tween.EASE_OUT)
	
	await phase1.finished
	
	# ФАЗА 2: Мощный удар вниз (25% времени - быстро!)
	var strike_rot = Vector3(65, -10, 20)
	var strike_pos = base_position + Vector3(0.0, -0.15, 0.15)
	
	var phase2 = create_tween()
	phase2.set_parallel(true)
	phase2.tween_property(self, "rotation_degrees", strike_rot, duration * 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	phase2.tween_property(self, "position", strike_pos, duration * 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	
	await phase2.finished
	
	# ФАЗА 3: Follow-through (15% времени)
	var follow_rot = Vector3(75, -15, 25)
	var follow_pos = base_position + Vector3(0.0, -0.18, 0.18)
	
	var phase3 = create_tween()
	phase3.set_parallel(true)
	phase3.tween_property(self, "rotation_degrees", follow_rot, duration * 0.15).set_ease(Tween.EASE_OUT)
	phase3.tween_property(self, "position", follow_pos, duration * 0.15).set_ease(Tween.EASE_OUT)
	
	await phase3.finished
	
	# ФАЗА 4: Возврат (20% времени)
	var phase4 = create_tween()
	phase4.set_parallel(true)
	phase4.tween_property(self, "rotation_degrees", base_rotation, duration * 0.2).set_ease(Tween.EASE_IN_OUT)
	phase4.tween_property(self, "position", base_position, duration * 0.2).set_ease(Tween.EASE_IN_OUT)
	
	await phase4.finished
	
	_on_attack_finished()


# КОМБО 3: Мощный thrust/stab финишер (выпад вперёд)
func _attack_combo_3() -> void:
	var duration = _get_combo_duration(2)
	
	current_tween = create_tween()
	current_tween.set_parallel(false)
	
	# ФАЗА 1: Длинный замах назад-вправо (45% времени)
	var windup_rot = Vector3(15, 80, -25)
	var windup_pos = base_position + Vector3(0.1, 0.05, -0.2)
	
	var phase1 = create_tween()
	phase1.set_parallel(true)
	phase1.tween_property(self, "rotation_degrees", windup_rot, duration * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	phase1.tween_property(self, "position", windup_pos, duration * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	
	await phase1.finished
	
	# ФАЗА 2: Мощный thrust вперёд (30% времени - драматично!)
	var strike_rot = Vector3(-5, 0, 0)
	var strike_pos = base_position + Vector3(-0.05, -0.05, 0.3)
	
	var phase2 = create_tween()
	phase2.set_parallel(true)
	phase2.tween_property(self, "rotation_degrees", strike_rot, duration * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	phase2.tween_property(self, "position", strike_pos, duration * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	
	await phase2.finished
	
	# ФАЗА 3: Небольшой recoil (10% времени)
	var recoil_rot = Vector3(10, -5, 5)
	var recoil_pos = base_position + Vector3(0.0, 0.0, 0.25)
	
	var phase3 = create_tween()
	phase3.set_parallel(true)
	phase3.tween_property(self, "rotation_degrees", recoil_rot, duration * 0.1).set_ease(Tween.EASE_OUT)
	phase3.tween_property(self, "position", recoil_pos, duration * 0.1).set_ease(Tween.EASE_OUT)
	
	await phase3.finished
	
	# ФАЗА 4: Возврат (15% времени)
	var phase4 = create_tween()
	phase4.set_parallel(true)
	phase4.tween_property(self, "rotation_degrees", base_rotation, duration * 0.15).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	phase4.tween_property(self, "position", base_position, duration * 0.15).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	
	await phase4.finished
	
	_on_attack_finished()



# ✅ НОВАЯ ФУНКЦИЯ: Получить длительность атаки с множителем
func _get_combo_duration(combo_index: int) -> float:
	if not weapon_data:
		return 0.5
	
	var base_duration = weapon_data.swing_duration
	
	match combo_index:
		0:
			return base_duration * weapon_data.combo_1_speed_multiplier
		1:
			return base_duration * weapon_data.combo_2_speed_multiplier
		2:
			return base_duration * weapon_data.combo_3_speed_multiplier
		_:
			return base_duration


# ✅ НОВАЯ ФУНКЦИЯ: Получить множитель урона текущего комбо
func get_combo_damage_multiplier() -> float:
	if not weapon_data:
		return 1.0
	
	match current_combo_index - 1:  # -1 потому что индекс уже увеличен
		0:
			return weapon_data.combo_1_damage_multiplier
		1:
			return weapon_data.combo_2_damage_multiplier
		2:
			return weapon_data.combo_3_damage_multiplier
		_:
			return 1.0


func _on_attack_finished() -> void:
	current_tween = null


func pause_animation() -> void:
	if current_tween and current_tween.is_running():
		current_tween.pause()


func resume_animation() -> void:
	if current_tween and current_tween.is_valid():
		current_tween.play()


func get_combo_index() -> int:
	return current_combo_index

# weapon_manager.gd
extends Node3D
class_name WeaponManager

# 💡 УКАЖИ ЭТИ УЗЛЫ В ИНСПЕКТОРЕ
@export var anim_tree: AnimationTree
@export var hitbox_sync: WeaponHitboxSync
@export var current_weapon_data: WeaponData # 💡 Перетащи сюда свой sword_data.tres
@export var camera_shaker: Node3D
# "Пульты" для управления "этажами" AnimationTree
var root_playback: AnimationNodeStateMachinePlayback
var armed_playback: AnimationNodeStateMachinePlayback

# Ввод
const INPUT_ATTACK = "attack"
const INPUT_WEAPON_1 = "weapon_1" # (Убрать оружие)
const INPUT_WEAPON_2 = "weapon_2" # (Экипировать меч)

# Флаги для буферизации комбо
var can_combo: bool = false
var attack_buffered: bool = false # Наш главный флаг "памяти"
var current_combo_step: int = 0 # 0=Idle, 1=Light, 2=Medium, 3=Heavy

func _ready() -> void:
	await get_tree().process_frame
	root_playback = anim_tree.get("parameters/playback")
	
	# 💡 Мы получаем "пульт" сразу. Он будет 'null', пока мы не в 'Armed_Stance'.
	# (Мы исправим это в _process)
	armed_playback = anim_tree.get("parameters/Armed_Stance/playback") 

func _process(_delta: float) -> void:
	
	# 💡 ИСПРАВЛЕНИЕ: Если "пульта" нет (мы в Unarmed_Idle),
	# мы должны попытаться получить его *каждый кадр*.
	if armed_playback == null:
		if root_playback.get_current_node() == "Armed_Stance":
			armed_playback = anim_tree.get("parameters/Armed_Stance/playback")
		else:
			# Мы все еще в Unarmed_Idle, выходим из _process
			# (Но сначала читаем ввод, чтобы 'try_equip_weapon' сработал)
			if Input.is_action_just_pressed(INPUT_ATTACK):
				try_attack()
			if Input.is_action_just_pressed(INPUT_WEAPON_2):
				try_equip_weapon()
			if Input.is_action_just_pressed(INPUT_WEAPON_1):
				try_unequip_weapon()
			return
	
	# Если мы дошли сюда, 'armed_playback' *точно* существует.
	
	# Сбрасываем "пульт", если убрали оружие
	if root_playback.get_current_node() != "Armed_Stance":
		armed_playback = null
		return

	# --- Логика буферизации (когда в 'Armed_Stance') ---
	var current_state = armed_playback.get_current_node()

	if current_state == "Sword_Idle":
		if current_combo_step != 0:
			_reset_combo_state()
		if attack_buffered:
			try_attack() 

	# Чтение ввода (когда в 'Armed_Stance')
	if Input.is_action_just_pressed(INPUT_ATTACK):
		try_attack()
	if Input.is_action_just_pressed(INPUT_WEAPON_2):
		try_equip_weapon()
	if Input.is_action_just_pressed(INPUT_WEAPON_1):
		try_unequip_weapon()

# ==============================================================================
# ⬇️ Логика Экипировки и Атаки
# ==============================================================================

func try_equip_weapon() -> void:
	var current_root_state = root_playback.get_current_node()
	
	# 💡 ИЗМЕНЕНИЕ: Убрали проверку '== "Unarmed_Idle"'.
	# Теперь мы можем прервать *любое* действие (например, перекат или другую анимацию),
	# если мы сейчас НЕ в 'Armed_Stance' и НЕ 'Equipping'.
	if current_root_state != "Armed_Stance" and current_root_state != "Equipping":
		root_playback.travel("Equipping")
		
		if hitbox_sync:
			print("DEBUG: Передаю WeaponData в hitbox_sync...")
			hitbox_sync.set_weapon_data(current_weapon_data)
		else:
			print("DEBUG: ОШИБКА! Не могу передать WeaponData, hitbox_sync == null!")

func try_unequip_weapon() -> void:
	var current_root_state = root_playback.get_current_node()

	# 💡 ИЗМЕНЕНИЕ:
	# Мы разрешаем убрать оружие, если мы в 'Armed_Stance' 
	# ИЛИ если мы В ПРОЦЕССЕ экипировки ('Equipping').
	# Это позволяет прервать анимацию доставания меча на полпути.
	if (current_root_state == "Armed_Stance" or current_root_state == "Equipping") and current_root_state != "Unequipping":
		root_playback.travel("Unequipping")
		if hitbox_sync:
			hitbox_sync.set_weapon_data(null)

# 💡 ЛОГИКА "БУФЕРИЗАЦИИ"
# 💡 ЛОГИКА "БУФЕРИЗАЦИИ"
func try_attack() -> void:
	# 💡 ИСПРАВЛЕНИЕ: ГЛАВНЫЙ "ПРЕДОХРАНИТЕЛЬ"
	if armed_playback == null:
		print("DEBUG: try_attack() -> Игнор (не в боевой стойке)")
		return

	var current_state = armed_playback.get_current_node()

	if current_state == "Sword_Idle":
		# 1. Мы в покое: Начинаем новую цепочку
		print("DEBUG: try_attack() -> Начинаем 'Light_Attack' (из Idle)")
		armed_playback.travel("Light_Attack")
		current_combo_step = 1
		can_combo = false
		attack_buffered = false
		
	elif can_combo:
		# 2. Мы в "окне отмены": Продолжаем комбо
		print("DEBUG: try_attack() -> Продолжаем комбо (Шаг %d)" % current_combo_step)
		can_combo = false
		attack_buffered = false
		
		if current_combo_step == 1:
			armed_playback.travel("Medium_Attack")
			current_combo_step = 2
		elif current_combo_step == 2:
			armed_playback.travel("Heavy_Attack")
			current_combo_step = 3
		
		# 💡💡💡 ВОТ ИЗМЕНЕНИЕ (ЗАПРОС №2) 💡💡💡
		# Если мы в окне комбо *после* 3-го шага (Heavy), 
		# то следующая атака (если она забуферена) начнет цепочку заново.
		elif current_combo_step == 3:
			armed_playback.travel("Light_Attack")
			current_combo_step = 1
		
	elif current_state.begins_with("Light") or current_state.begins_with("Medium") or current_state.begins_with("Heavy"):
		# 3. 💡 Мы атакуем, "окно" закрыто:
		attack_buffered = true
		print("DEBUG: try_attack() -> Атака 'забуферена' (внесена в очередь)")

# ==============================================================================
# ⬇️ Функции, которые вызывает Анимация (Call Method Track)
# ==============================================================================

func _on_combo_window_open() -> void:
	print("DEBUG: Call Method -> _on_combo_window_open (Шаг: %d)" % current_combo_step)
	can_combo = true

	if attack_buffered:
		try_attack()

func _on_combo_window_close() -> void:
	print("DEBUG: Call Method -> _on_combo_window_close")
	can_combo = false

# --- Функции для хитбокса ---

func _on_hitbox_activate(damage_mult: float, hit_stop: float, shake: float, knockback: float) -> void:
	print("==========================================") 
	print("DEBUG: Call Method -> _on_hitbox_activate (Шаг %d)" % current_combo_step) 
	if hitbox_sync:
		print("DEBUG: hitbox_sync НАЙДЕН. Вызываю activate_hitbox...") 
		hitbox_sync.activate_hitbox(current_combo_step, damage_mult, hit_stop, shake, knockback)
	else:
		print("DEBUG: ОШИБКА! hitbox_sync == null!") 

func _on_hitbox_deactivate() -> void:
	print("DEBUG: Call Method -> _on_hitbox_deactivate") 
	if hitbox_sync:
		hitbox_sync.deactivate_hitbox()

# ==============================================================================
# ⬇️ Вспомогательные функции
# ==============================================================================

func _reset_combo_state() -> void:
	can_combo = false
	attack_buffered = false 
	current_combo_step = 0
	print("🔄 Combo RESET (Back to Idle)")
	
var camera_tween: Tween
func _play_camera_animation(animation_name: StringName) -> void:
	if not camera_shaker:
		return

	if camera_tween and camera_tween.is_valid():
		camera_tween.kill()

	camera_tween = get_tree().create_tween()
	
	match animation_name:
		&"light_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.15, -0.35, 0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.008, 0.008, -0.015), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		
		&"light_strike":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.15, 0.35, -0.35), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.008, -0.004, 0.012), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		
		&"medium_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.25, -0.6, 0), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.012, 0.012, -0.022), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		
		&"medium_strike":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.25, 0.6, -0.6), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.012, -0.006, 0.015), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			
		&"heavy_windup":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.35, -0.9, 0), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(0.015, 0.015, -0.035), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		
		&"heavy_strike":
			# Здесь я оставил значения чуть более выраженными, т.к. это "heavy"
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3(0.4, 1.0, -1.0), 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3(-0.015, -0.008, 0.022), 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		
		&"recover":
			camera_tween.tween_property(camera_shaker, "rotation_degrees", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			camera_tween.parallel().tween_property(camera_shaker, "position", Vector3.ZERO, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

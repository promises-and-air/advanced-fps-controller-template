# damage_number.gd
extends Label3D

@export var float_speed: float = 2.0
@export var lifetime: float = 1.0
@export var fade_start: float = 0.5


func _ready() -> void:
	# ✅ ИСПРАВЛЕНО: Весь tween создаётся ДО await
	var tween = create_tween()
	tween.set_parallel(true)
	
	# Летит вверх
	tween.tween_property(self, "position:y", position.y + float_speed, lifetime)
	
	# Увеличивается в начале (pop эффект)
	tween.tween_property(self, "scale", Vector3(1.5, 1.5, 1.5), 0.15).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector3(1.0, 1.0, 1.0), 0.15).set_delay(0.15)
	
	# Затухание (с задержкой)
	tween.tween_property(self, "modulate:a", 0.0, lifetime - fade_start).set_delay(fade_start)
	
	# Удаление после завершения
	tween.finished.connect(_on_tween_finished)


func _on_tween_finished() -> void:
	queue_free()


func set_damage(amount: int) -> void:
	text = str(amount)
	
	# Больше урон = больше размер и ярче цвет
	if amount >= 30:
		modulate = Color(1, 0, 0)  # Ярко-красный для критов
		scale = Vector3(1.3, 1.3, 1.3)
	elif amount >= 20:
		modulate = Color(1, 0.4, 0)  # Оранжевый
	else:
		modulate = Color(1, 0.3, 0.3)  # Светло-красный

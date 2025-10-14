extends ColorRect
class_name ComboVisualFeedback

# Цвета для каждой атаки
var attack_colors: Array[Color] = [
	Color(0.5, 0.5, 0.5, 0.0),  # Idle (прозрачный)
	Color(0.3, 0.8, 1.0, 0.3),  # Light (голубой)
	Color(1.0, 0.7, 0.2, 0.4),  # Medium (оранжевый)
	Color(1.0, 0.2, 0.2, 0.5)   # Heavy (красный)
]

func _ready() -> void:
	# Растягиваем на весь экран
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = attack_colors[0]

func show_attack_feedback(combo_index: int) -> void:
	if combo_index < 0 or combo_index >= attack_colors.size():
		return
	
	var target_color = attack_colors[combo_index]
	color = target_color
	
	# Плавное исчезновение
	var tween = create_tween()
	tween.tween_property(self, "color", Color(target_color.r, target_color.g, target_color.b, 0.0), 0.3)

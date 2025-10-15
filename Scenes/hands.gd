extends Node3D

signal attack_hit
signal attack_finished

func _emit_attack_hit():
	attack_hit.emit()

func _emit_attack_finished():
	attack_finished.emit()

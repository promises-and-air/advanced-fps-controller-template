extends State
class_name WallrunState

var wallrun_point: float = 0.0

func enter() -> void:
	wallrun_point = 0.0
	player.emit_signal("startWallRun", player.leftWallRun)

func physics_update(delta: float) -> void:
	var leftWallNormal = player.get_wall_normal().rotated(Vector3.UP, PI/2)
	var rightWallNormal = player.get_wall_normal().rotated(Vector3.UP, -PI/2)
	var newDir = leftWallNormal if leftWallNormal.angle_to(player.wallrunStartVel) < rightWallNormal.angle_to(player.wallrunStartVel) else rightWallNormal
	
	player.velocity = newDir.normalized() * clamp(player.wallrunStartVel.length(), player.speed/2, player.speed * 2.0)
	player.velocity -= player.get_wall_normal() * 2
	
	# ИСПОЛЬЗУЕМ WALLRUN CURVE!
	player.velocity += Vector3.UP * (player.wallrunCurve.sample(wallrun_point) * 4.0)
	
	player.move_and_slide()
	
	if wallrun_point < 1.0 and player.is_on_wall_only():
		wallrun_point += delta / 2.0
	
	player.prevWallNormal = player.get_wall_normal()

func check_transitions() -> String:
	if Input.is_action_pressed("jump"):
		player.prevWallRunPoint = player.position
		player.applyForce((Vector3.UP + player.get_wall_normal()/2).normalized() * 12.0)
		return "airstate"
	
	if wallrun_point >= 1.0 or not player.is_on_wall_only():
		return "airstate"
	
	return ""

func exit() -> void:
	if player.hasLeftWallRun:
		player.wallrun_reset_timer_left = 1.0
	if player.hasRightWallRun:
		player.wallrun_reset_timer_right = 1.0
	
	wallrun_point = 0.0
	player.prevWallNormal = Vector3.UP
	player.emit_signal("endWallRun", player.leftWallRun)

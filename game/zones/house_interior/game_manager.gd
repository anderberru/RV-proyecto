extends Node

enum Turn { PLAYER, BOT }
enum BallType { NONE, SOLIDS, STRIPES }

signal turn_changed(turn)
signal game_over(winner)

var current_turn: Turn = Turn.PLAYER
var player_type: BallType = BallType.NONE
var bot_type: BallType = BallType.NONE
var balls_pocketed_this_turn: Array = []
var cue_ball_pocketed: bool = false
var balls_moving: bool = false
var cue_ball_start_pos: Vector3
var resetting_cue_ball := false

signal ball_type_assigned
signal score_changed

var player_score: int = 0
var bot_score: int = 0

func _ready():
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball:
			cue_ball_start_pos = ball.global_position
		# congelar bolas al inicio
		ball.freeze = true
	print("GameManager ready")
	# esperar a que físicas estabilicen
	await get_tree().create_timer(1.0).timeout

	# desbloquear bolas
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball:
			cue_ball_start_pos = ball.global_position
		ball.freeze = false
		
var _pockets_connected := false

func _ensure_pockets_connected() -> void:
	if _pockets_connected:
		return
	var pockets = get_tree().get_nodes_in_group("agujero")
	if pockets.size() == 0:
		return
	for pocket in pockets:
		pocket.ball_pocketed.connect(on_ball_pocketed)
	_pockets_connected = true
	print("pockets connected: ", pockets.size())

var _balls_settling_time := 0.0

func _physics_process(delta):
	if Input.is_key_pressed(KEY_R):
		var cue_ball = get_tree().get_first_node_in_group("bola_blanca")
		#cue_ball.global_position = Vector3(0, 2, 0)
		cue_ball.global_position = cue_ball_start_pos + Vector3(0, 1.3, 0)
	
	#if not balls_moving and _any_ball_moving(): # para pruebas
	#	on_cue_strike()
	
	if balls_moving:
		if _any_ball_moving():
			print("still moving")
			_balls_settling_time = 0.0
		else:
			print("balls stopped")
			_balls_settling_time += delta
			if _balls_settling_time > 0.5:
				print("ENDING TURN")
				_balls_settling_time = 0.0
				balls_moving = false
				_end_turn()

func _any_ball_moving() -> bool:

	for ball in get_tree().get_nodes_in_group("ball"):

		if ball.freeze:
			continue

		var speed = ball.linear_velocity.length()
		var angular = ball.angular_velocity.length()

		if speed < 0.1:
			ball.linear_velocity = Vector3.ZERO

		if angular < 0.1:
			ball.angular_velocity = Vector3.ZERO

		if speed > 0.1 or angular > 0.1:
			return true

	return false

	
func on_ball_pocketed(ball: Node) -> void:

	print("pocket detected: ", ball.name)
	print(ball)
	print(ball.is_cue_ball)
	if ball.is_cue_ball:
		print("foul")
		_handle_foul()
		return

	balls_pocketed_this_turn.append(ball)

	ball.hide()
	ball.freeze = true
	
func on_ball_pocketed2(ball: Node) -> void:
	if resetting_cue_ball and ball.is_cue_ball:
		return
		
	balls_pocketed_this_turn.append(ball)
	if ball.is_cue_ball:
		cue_ball_pocketed = true
	else:
		ball.hide()
		ball.freeze = true

func on_cue_strike() -> void:
	_ensure_pockets_connected()
	print("shot fired")
	balls_moving = true
	balls_pocketed_this_turn.clear()
	cue_ball_pocketed = false

func _end_turn() -> void:
	print("turn ended, pocketed: ", balls_pocketed_this_turn.size(), " cue_ball_pocketed: ", cue_ball_pocketed)
	if cue_ball_pocketed:
		print("Esa no era...")
		_handle_foul()
		return

	if _check_win():
		return

	# Assign types FIRST
	if player_type == BallType.NONE and balls_pocketed_this_turn.size() > 0:
		var first = balls_pocketed_this_turn[0]
		if first.ball_number != 8:
			if current_turn == Turn.PLAYER:
				player_type = BallType.SOLIDS if first.ball_number < 8 else BallType.STRIPES
				bot_type = BallType.STRIPES if player_type == BallType.SOLIDS else BallType.SOLIDS
			else:
				bot_type = BallType.SOLIDS if first.ball_number < 8 else BallType.STRIPES
				player_type = BallType.STRIPES if bot_type == BallType.SOLIDS else BallType.SOLIDS
			ball_type_assigned.emit()

	# Update score for correctly pocketed balls
	var correct_ball_pocketed = false
	for ball in balls_pocketed_this_turn:
		if ball.is_cue_ball or ball.ball_number == 8:
			continue
		if current_turn == Turn.PLAYER and player_type != BallType.NONE:
			if (player_type == BallType.SOLIDS and ball.ball_number < 8) or \
			   (player_type == BallType.STRIPES and ball.ball_number > 8):
				correct_ball_pocketed = true
				player_score += 1
				score_changed.emit()
		elif current_turn == Turn.BOT and bot_type != BallType.NONE:
			if (bot_type == BallType.SOLIDS and ball.ball_number < 8) or \
			   (bot_type == BallType.STRIPES and ball.ball_number > 8):
				correct_ball_pocketed = true
				bot_score += 1
				score_changed.emit()

	print("correct_ball_pocketed: ", correct_ball_pocketed, " current_turn: ", current_turn)

	if not correct_ball_pocketed:
		_switch_turn()
	else:
		if current_turn == Turn.BOT:
			_bot_take_shot()
		# if PLAYER — just wait for next shot
		
func _handle_foul() -> void:

	print("FOUL")

	balls_moving = false

	var cue_ball = get_tree().get_first_node_in_group("bola_blanca")

	if not cue_ball:
		return

	cue_ball.visible = false
	cue_ball.freeze = true

	cue_ball.linear_velocity = Vector3.ZERO
	cue_ball.angular_velocity = Vector3.ZERO

	await get_tree().create_timer(1.0).timeout

	print("RESPAWNING")

	cue_ball.global_position = cue_ball_start_pos + Vector3(0, 0.3, 0)

	cue_ball.visible = true

	await get_tree().physics_frame

	cue_ball.freeze = false
	cue_ball.sleeping = false

	_switch_turn()
	
	
func _handle_foul2() -> void:
	print("FOUL")
	#resetting_cue_ball = true
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball:
			print("Bola blanca tp")
			# Detener por completo el movimiento de la bola
			ball.linear_velocity = Vector3.ZERO
			ball.angular_velocity = Vector3.ZERO

			# Mover la bola a la nueva posición global
			ball.freeze = true

			ball.global_position = cue_ball_start_pos + Vector3(0, 0.2, 0)

			await get_tree().physics_frame

			ball.freeze = false
			ball.sleeping = false
			ball.visible = true
			break
	
	await get_tree().create_timer(1.0).timeout
	#resetting_cue_ball = false
	# Cue ball in hand for opponent
	_switch_turn()
	

func _check_win() -> bool:
	for ball in balls_pocketed_this_turn:
		if ball.ball_number == 8:
			# Check if all your balls are pocketed first
			if _all_balls_pocketed(current_turn):
				game_over.emit("player" if current_turn == Turn.PLAYER else "bot")
			else:
				# Pocketed 8 ball too early — opponent wins
				game_over.emit("bot" if current_turn == Turn.PLAYER else "player")
			return true
	return false

func _all_balls_pocketed(turn: Turn) -> bool:
	var type = player_type if turn == Turn.PLAYER else bot_type
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball or ball.ball_number == 8:
			continue
		if type == BallType.SOLIDS and ball.ball_number < 8 and not ball.freeze:
			return false
		if type == BallType.STRIPES and ball.ball_number > 8 and not ball.freeze:
			return false
	return true

func _switch_turn() -> void:
	print("switching turn to: ", "BOT" if current_turn == Turn.PLAYER else "PLAYER")
	current_turn = Turn.BOT if current_turn == Turn.PLAYER else Turn.PLAYER
	turn_changed.emit(current_turn)
	if current_turn == Turn.BOT:
		_bot_take_shot()

func _bot_take_shot() -> void:
	print("Bot gonna shot...")
	await get_tree().create_timer(1.0).timeout  # short delay before bot shoots
	
	var cue_ball = get_tree().get_first_node_in_group("bola_blanca")
	if not cue_ball:
		print("BOLA BLANCA NOT FOUND")
		return
	
	var shot = _find_best_shot(cue_ball)
	if shot:
		print("Found best shot!!!")
		on_cue_strike()
		cue_ball.apply_central_impulse(shot)
	else:
		# No good shot found — hit randomly
		print("Bot hitting randomly")
		var random_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		on_cue_strike()
		var strength = float(randf_range(0.5, 3.0))
		cue_ball.apply_central_impulse(random_dir * strength)

func _find_best_shot(cue_ball: Node) -> Vector3:
	var pockets = get_tree().get_nodes_in_group("agujero")
	var balls = get_tree().get_nodes_in_group("ball")
	
	var best_impulse: Vector3 = Vector3.ZERO
	var best_score: float = -1.0
	
	for ball in balls:
		if ball.is_cue_ball:
			continue
		if not _is_bot_ball(ball):
			print("NOT BOT'S BALL")
			continue
		
		for pocket in pockets:
			var ball_to_pocket = (pocket.global_position - ball.global_position)
			var ball_to_pocket_dir = ball_to_pocket.normalized()
			var ball_to_pocket_dist = ball_to_pocket.length()
			
			# Where cue ball needs to contact the target ball
			var ball_radius = 0.05 # adjust to your ball size
			var hit_pos = ball.global_position - ball_to_pocket_dir * (ball_radius * 2)
			
			var cue_to_hit = (hit_pos - cue_ball.global_position)
			var cue_to_hit_dir = cue_to_hit.normalized()
			var cue_dist = cue_to_hit.length()
			
			if cue_dist < 0.01:
				continue
			
			# Check both paths are clear
			if not _is_path_clear(cue_ball.global_position, hit_pos, [ball]):
				print("CUE->HIT NOT CLEAR")
				continue
			if not _is_path_clear(ball.global_position, pocket.global_position, [ball, cue_ball]):
				print("BALL->POCKET NOT CLEAR")
				continue
						
			# Angle quality — how aligned is cue→ball→pocket
			var angle_dot = cue_to_hit_dir.dot(ball_to_pocket_dir)
			if angle_dot < 0.3: # skip very angled shots
				print("Shot very ANGLED")
				continue
			
			# Score: favor good angle, close ball, close pocket
			var score = angle_dot * 2.0
			score -= cue_dist * 0.5
			score -= ball_to_pocket_dist * 0.3
			
			if score > best_score:
				best_score = score
				# Power proportional to distance
				var power = clamp(cue_dist * 2.0, 0.5, 5.0)
				best_impulse = cue_to_hit_dir * power
	
	return best_impulse

func _is_bot_ball(ball: Node) -> bool:
	if ball.ball_number == 8:
		# Only shoot 8 ball if all bot balls are pocketed
		return _all_balls_pocketed(Turn.BOT)
	if bot_type == BallType.NONE:
		return true  # type not assigned yet, any ball is fine
	if bot_type == BallType.SOLIDS:
		return ball.ball_number < 8
	return ball.ball_number > 8

func _is_path_clear(from: Vector3, to: Vector3, ignore_balls: Array) -> bool:
	var space = get_tree().get_first_node_in_group("bola_blanca").get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = ignore_balls.map(func(b): return b.get_rid())
	query.collision_mask = 4  # only check the layer balls are on
	var result = space.intersect_ray(query)
	if not result.is_empty():
		print("path blocked by: ", result.collider.name)
	return result.is_empty()

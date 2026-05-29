extends Node

# Enumeración para el turno actual: jugador o bot
enum Turn { PLAYER, BOT }
# Enumeración para el tipo de bolas asignadas: ninguna, sólidas o rayadas
enum BallType { NONE, SOLIDS, STRIPES }

# Señal emitida cuando cambia el turno
signal turn_changed(turn)
# Señal emitida cuando termina el juego
signal game_over(winner)

# Turno actual, empieza el jugador
var current_turn: Turn = Turn.PLAYER
# Tipo de bolas del jugador (sólidas o rayadas), inicialmente sin asignar
var player_type: BallType = BallType.NONE
# Tipo de bolas del bot, inicialmente sin asignar
var bot_type: BallType = BallType.NONE
# Lista de bolas metidas en el turno actual
var balls_pocketed_this_turn: Array = []
# Si la bola blanca fue metida en este turno (falta)
var cue_ball_pocketed: bool = false
# Si las bolas están en movimiento
var balls_moving: bool = false
# Posición de respawn de la bola blanca tras una falta
@export var cue_ball_respawn_pos: Vector3 = Vector3(0.0, 1.096, -0.357)

# Señal emitida cuando se asignan los tipos de bolas a jugador y bot
signal ball_type_assigned
# Señal emitida cuando cambia la puntuación
signal score_changed

# Puntuación del jugador (bolas metidas correctamente)
var player_score: int = 0
# Puntuación del bot
var bot_score: int = 0

func _ready():
	print("GameManager ready")

# Control para no conectar los agujeros más de una vez
var _pockets_connected := false

# Conecta las señales de los agujeros al GameManager cuando la sala está cargada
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
	
	# Guardamos la referencia a la bola blanca cuando la sala ya está cargada
	var cue_ball = get_tree().get_first_node_in_group("bola_blanca")

# Temporizador para esperar a que las bolas se detengan completamente
var _balls_settling_time := 0.0

func _physics_process(delta):
	# Solo procesamos si las bolas están en movimiento
	if balls_moving:
		if _any_ball_moving():
			# Reiniciamos el temporizador si alguna bola sigue moviéndose
			_balls_settling_time = 0.0
		else:
			# Acumulamos tiempo de quietud
			_balls_settling_time += delta
			# Si llevan 0.5 segundos quietas, terminamos el turno
			if _balls_settling_time > 0.5:
				_balls_settling_time = 0.0
				balls_moving = false
				_end_turn()

# Comprueba si alguna bola no congelada sigue moviéndose
func _any_ball_moving() -> bool:
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.freeze:
			continue
		# Umbral de velocidad mínima para considerar la bola en movimiento
		if ball.linear_velocity.length() > 0.05:
			return true
	return false

# Llamado cuando una bola entra en un agujero
func on_ball_pocketed(ball: Node) -> void:
	balls_pocketed_this_turn.append(ball)
	if ball.is_cue_ball:
		# Marcamos falta si es la bola blanca
		cue_ball_pocketed = true
	else:
		# Ocultamos y congelamos la bola metida
		ball.hide()
		ball.freeze = true

# Llamado cuando el jugador o el bot golpea la bola blanca
func on_cue_strike() -> void:
	# Nos aseguramos de que los agujeros estén conectados
	_ensure_pockets_connected()
	print("shot fired")
	balls_moving = true
	# Limpiamos la lista de bolas metidas en este turno
	balls_pocketed_this_turn.clear()
	cue_ball_pocketed = false

# Lógica al terminar un turno (cuando todas las bolas se detienen)
func _end_turn() -> void:
	print("turn ended, pocketed: ", balls_pocketed_this_turn.size(), " cue_ball_pocketed: ", cue_ball_pocketed)
	
	# Si la bola blanca fue metida, es una falta
	if cue_ball_pocketed:
		print("Esa no era...")
		_handle_foul()
		return

	# Comprobamos si alguien ha ganado
	if _check_win():
		return

	# Asignamos los tipos de bolas si aún no están asignados
	var assigned_player_type = player_type
	var assigned_bot_type = bot_type
	if player_type == BallType.NONE and balls_pocketed_this_turn.size() > 0:
		var first = balls_pocketed_this_turn[0]
		if first.ball_number != 8:
			if current_turn == Turn.PLAYER:
				# La primera bola metida por el jugador determina su tipo
				assigned_player_type = BallType.SOLIDS if first.ball_number < 8 else BallType.STRIPES
				assigned_bot_type = BallType.STRIPES if assigned_player_type == BallType.SOLIDS else BallType.SOLIDS
			else:
				# La primera bola metida por el bot determina su tipo
				assigned_bot_type = BallType.SOLIDS if first.ball_number < 8 else BallType.STRIPES
				assigned_player_type = BallType.STRIPES if assigned_bot_type == BallType.SOLIDS else BallType.SOLIDS
			player_type = assigned_player_type
			bot_type = assigned_bot_type
			ball_type_assigned.emit()

	print("assigned_player_type: ", assigned_player_type, " assigned_bot_type: ", assigned_bot_type)
	
	# Comprobamos si se metieron bolas correctas y actualizamos puntuación
	var correct_ball_pocketed = false
	for ball in balls_pocketed_this_turn:
		if ball.is_cue_ball or ball.ball_number == 8 or ball.out_of_bounds:
			continue
		if current_turn == Turn.PLAYER and assigned_player_type != BallType.NONE:
			if (assigned_player_type == BallType.SOLIDS and ball.ball_number < 8) or \
			   (assigned_player_type == BallType.STRIPES and ball.ball_number > 8):
				correct_ball_pocketed = true
				player_score += 1
				score_changed.emit()
		elif current_turn == Turn.BOT and assigned_bot_type != BallType.NONE:
			if (assigned_bot_type == BallType.SOLIDS and ball.ball_number < 8) or \
			   (assigned_bot_type == BallType.STRIPES and ball.ball_number > 8):
				correct_ball_pocketed = true
				bot_score += 1
				score_changed.emit()

	print("correct_ball_pocketed: ", correct_ball_pocketed, " current_turn: ", current_turn, " bot_type: ", bot_type)

	# Si no se metió ninguna bola correcta, cambiamos de turno
	if not correct_ball_pocketed:
		_switch_turn()
	else:
		# Si se metió una bola correcta y es el bot, vuelve a tirar
		if current_turn == Turn.BOT:
			_bot_take_shot()
		# Si es el jugador, simplemente espera a que tire de nuevo

# Gestiona una falta: respawnea la bola blanca y cambia el turno
func _handle_foul() -> void:
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball:
			print("Bola blanca tp")
			ball.freeze = false
			ball.show()
			ball.linear_velocity = Vector3.ZERO
			ball.angular_velocity = Vector3.ZERO
			print("teleporting to: ", cue_ball_respawn_pos)
			# Usamos call_deferred para mover la bola después del paso de física
			ball.call_deferred("set_global_position", cue_ball_respawn_pos)
	_switch_turn()

# Comprueba si alguien ha ganado (bola 8 metida)
func _check_win() -> bool:
	print("checking win, balls pocketed: ", balls_pocketed_this_turn.size())
	for ball in balls_pocketed_this_turn:
		print("checking ball: ", ball.ball_number)
		if ball.ball_number == 8:
			# Si metió el 8 habiendo metido todas sus bolas, gana
			if _all_balls_pocketed(current_turn):
				game_over.emit("player" if current_turn == Turn.PLAYER else "bot")
			else:
				# Si metió el 8 antes de tiempo, gana el contrario
				game_over.emit("bot" if current_turn == Turn.PLAYER else "player")
			return true
	return false

# Comprueba si todas las bolas del tipo correspondiente están metidas
func _all_balls_pocketed(turn: Turn) -> bool:
	var type = player_type if turn == Turn.PLAYER else bot_type
	for ball in get_tree().get_nodes_in_group("ball"):
		if ball.is_cue_ball or ball.ball_number == 8:
			continue
		# Si queda alguna bola del tipo correspondiente sin congelar, no han terminado
		if type == BallType.SOLIDS and ball.ball_number < 8 and not ball.freeze:
			return false
		if type == BallType.STRIPES and ball.ball_number > 8 and not ball.freeze:
			return false
	return true

# Cambia el turno entre jugador y bot
func _switch_turn() -> void:
	print("switching turn to: ", "BOT" if current_turn == Turn.PLAYER else "PLAYER")
	current_turn = Turn.BOT if current_turn == Turn.PLAYER else Turn.PLAYER
	turn_changed.emit(current_turn)
	# Si le toca al bot, iniciamos su lógica de tiro
	if current_turn == Turn.BOT:
		_bot_take_shot()

# Control para evitar que el bot tire dos veces a la vez
var _bot_is_thinking := false

# Lógica del bot para calcular y ejecutar su tiro
func _bot_take_shot() -> void:
	if _bot_is_thinking:
		return
	_bot_is_thinking = true
	print("Bot gonna shot...")
	# Esperamos 1 segundo antes de que el bot tire
	await get_tree().create_timer(1.0).timeout
	print("Bot timer done")
	
	var cue_ball = get_tree().get_first_node_in_group("bola_blanca")
	if not cue_ball:
		print("BOLA BLANCA NOT FOUND")
		_bot_is_thinking = false
		return
	
	# Buscamos el mejor tiro posible
	var shot = _find_best_shot(cue_ball)
	if shot != Vector3.ZERO:
		print("Found best shot!!!")
		on_cue_strike()
		cue_ball.apply_central_impulse(shot)
	else:
		# Si no hay tiro bueno, tiramos en dirección aleatoria
		print("Bot hitting randomly")
		var random_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		on_cue_strike()
		var strength = float(randf_range(0.5, 3.0))
		cue_ball.apply_central_impulse(random_dir * strength)
	
	_bot_is_thinking = false

# Busca el mejor tiro para el bot evaluando todas las bolas y agujeros
func _find_best_shot(cue_ball: Node) -> Vector3:
	var pockets = get_tree().get_nodes_in_group("agujero")
	var balls = get_tree().get_nodes_in_group("ball")
	
	var best_impulse: Vector3 = Vector3.ZERO
	var best_score: float = -1.0
	
	for ball in balls:
		# Ignoramos la bola blanca y las bolas congeladas (ya metidas)
		if ball.is_cue_ball or ball.freeze:
			continue
		if not _is_bot_ball(ball):
			print("NOT BOT'S BALL")
			continue
		
		for pocket in pockets:
			# Vector y dirección de la bola al agujero
			var ball_to_pocket = (pocket.global_position - ball.global_position)
			var ball_to_pocket_dir = ball_to_pocket.normalized()
			var ball_to_pocket_dist = ball_to_pocket.length()
			
			# Posición donde la bola blanca debe golpear la bola objetivo
			var ball_radius = 0.05
			var hit_pos = ball.global_position - ball_to_pocket_dir * (ball_radius * 2)
			
			# Vector y dirección de la bola blanca al punto de impacto
			var cue_to_hit = (hit_pos - cue_ball.global_position)
			var cue_to_hit_dir = cue_to_hit.normalized()
			var cue_dist = cue_to_hit.length()
			
			if cue_dist < 0.01:
				continue
			
			# Comprobamos que el camino bola blanca -> impacto esté libre
			if not _is_path_clear(cue_ball.global_position, hit_pos, [ball]):
				print("CUE->HIT NOT CLEAR")
				continue
			# Comprobamos que el camino bola -> agujero esté libre
			if not _is_path_clear(ball.global_position, pocket.global_position, [ball, cue_ball]):
				print("BALL->POCKET NOT CLEAR")
				continue
						
			# Calculamos la calidad del ángulo del tiro
			var angle_dot = cue_to_hit_dir.dot(ball_to_pocket_dir)
			# Descartamos tiros con ángulo muy cerrado
			if angle_dot < 0.3:
				print("Shot very ANGLED")
				continue
			
			# Puntuamos el tiro: mejor ángulo, bola más cerca, agujero más cerca
			var score = angle_dot * 2.0
			score -= cue_dist * 0.5
			score -= ball_to_pocket_dist * 0.3
			
			# Guardamos el mejor tiro encontrado
			if score > best_score:
				best_score = score
				# La potencia es proporcional a la distancia
				var power = clamp(cue_dist * 2.0, 0.5, 5.0)
				best_impulse = cue_to_hit_dir * power
	
	return best_impulse

# Determina si una bola es del tipo que debe meter el bot
func _is_bot_ball(ball: Node) -> bool:
	if ball.ball_number == 8:
		# Solo intentamos meter el 8 si ya metimos todas nuestras bolas
		return _all_balls_pocketed(Turn.BOT)
	if bot_type == BallType.NONE:
		# Si aún no hay tipo asignado, cualquier bola vale
		return true
	if bot_type == BallType.SOLIDS:
		return ball.ball_number < 8
	return ball.ball_number > 8

# Comprueba si el camino entre dos puntos está libre de bolas
func _is_path_clear(from: Vector3, to: Vector3, ignore_balls: Array) -> bool:
	var space = get_tree().get_first_node_in_group("bola_blanca").get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	# Excluimos las bolas que no deben bloquear el rayo
	query.exclude = ignore_balls.map(func(b): return b.get_rid())
	# Solo detectamos la capa de bolas
	query.collision_mask = 4
	var result = space.intersect_ray(query)
	if not result.is_empty():
		print("path blocked by: ", result.collider.name)
	return result.is_empty()

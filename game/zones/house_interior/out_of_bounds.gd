extends Area3D

func _ready():
	# Conectamos la señal para detectar objetos que entren en la zona
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	print("out of bounds: ", body.name)
	# Solo procesamos bolas
	if body.is_in_group("ball"):
		if body.is_cue_ball:
			# Si es la bola blanca, la devolvemos a su posición de respawn
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.global_position = GameManager.cue_ball_respawn_pos
		else:
			# Si es otra bola, la ocultamos y notificamos al GameManager
			body.hide()
			body.freeze = true
			# Marcamos la bola como fuera de límites para que no puntue
			body.out_of_bounds = true
			GameManager.on_ball_pocketed(body)

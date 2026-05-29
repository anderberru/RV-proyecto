extends RigidBody3D

# Número de la bola (0 = bola blanca, 1-7 = sólidas, 8 = negra, 9-15 = rayadas)
@export var ball_number: int = 0

# Si esta bola es la bola blanca
@export var is_cue_ball: bool = false

# Si esta bola ha salido de la mesa por fuera (no por un agujero)
@export var out_of_bounds: bool = false

func _ready():
	if is_cue_ball:
		# Esperamos un frame para que la bola esté en su posición final en la escena
		await get_tree().process_frame
		# Guardamos la posición inicial como punto de respawn tras una falta
		GameManager.cue_ball_respawn_pos = global_position
		print("cue ball respawn pos set: ", global_position)

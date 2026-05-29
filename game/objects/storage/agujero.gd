extends Area3D

# Señal emitida cuando una bola entra en el agujero
signal ball_pocketed(ball)

func _ready():
	# Conectamos la señal de detección de cuerpos que entren en el agujero
	body_entered.connect(_on_body_entered)

# Llamado cuando un cuerpo entra en el área del agujero
func _on_body_entered(body):
	print("pocket detected: ", body.name)
	# Solo procesamos si es una bola
	if body.is_in_group("ball"):
		ball_pocketed.emit(body)

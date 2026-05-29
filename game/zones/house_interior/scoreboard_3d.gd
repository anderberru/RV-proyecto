extends Node3D

# Referencias a los labels del marcador en el SubViewport
@onready var turn_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/turn
@onready var player_type_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainer/BallType
@onready var player_score_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainer/score
@onready var bot_type_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainerBot/BallType
@onready var bot_score_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainerBot/score

func _ready():
	# Conectamos las señales del GameManager para actualizar el marcador en tiempo real
	GameManager.turn_changed.connect(_on_turn_changed)
	GameManager.ball_type_assigned.connect(_on_ball_type_assigned)
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.game_over.connect(_on_game_over)
	# Actualizamos todos los labels con el estado inicial
	_update_all()

# Muestra el resultado final cuando el juego termina
func _on_game_over(winner: String) -> void:
	if winner == "player":
		turn_label.text = "YOU WON!"
	else:
		turn_label.text = "YOU LOST..."

# Actualiza todos los labels con el estado actual del GameManager
func _update_all():
	_on_turn_changed(GameManager.current_turn)
	_on_ball_type_assigned()
	_on_score_changed()

# Actualiza el label del turno cuando cambia
func _on_turn_changed(_turn) -> void:
	turn_label.text = "TURN: PLAYER" if GameManager.current_turn == GameManager.Turn.PLAYER else "TURN: BOT"

# Actualiza los labels del tipo de bolas cuando se asignan
func _on_ball_type_assigned() -> void:
	player_type_label.text = _type_string(GameManager.player_type)
	bot_type_label.text = _type_string(GameManager.bot_type)

# Actualiza los labels de puntuación cuando cambia el marcador
func _on_score_changed() -> void:
	player_score_label.text = "Balls: " + str(GameManager.player_score)
	bot_score_label.text = "Balls: " + str(GameManager.bot_score)

# Convierte el tipo de bola a texto legible
func _type_string(type) -> String:
	match type:
		GameManager.BallType.SOLIDS:
			return "SOLIDS"
		GameManager.BallType.STRIPES:
			return "STRIPES"
		# Si aún no está asignado, mostramos interrogación
		_:
			return "?"

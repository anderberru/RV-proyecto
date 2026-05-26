extends Node3D

@onready var turn_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/turn
@onready var player_type_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainer/BallType
@onready var player_score_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainer/score
@onready var bot_type_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainerBot/BallType
@onready var bot_score_label = $SubViewportContainer/SubViewport/Control/VBoxContainer/HBoxContainer/VBoxContainerBot/score

func _ready():
	GameManager.turn_changed.connect(_on_turn_changed)
	GameManager.ball_type_assigned.connect(_on_ball_type_assigned)
	GameManager.score_changed.connect(_on_score_changed)
	_update_all()

func _update_all():
	_on_turn_changed(GameManager.current_turn)
	_on_ball_type_assigned()
	_on_score_changed()

func _on_turn_changed(_turn) -> void:
	turn_label.text = "TURN: PLAYER" if GameManager.current_turn == GameManager.Turn.PLAYER else "TURN: BOT"

func _on_ball_type_assigned() -> void:
	player_type_label.text = _type_string(GameManager.player_type)
	bot_type_label.text = _type_string(GameManager.bot_type)

func _on_score_changed() -> void:
	player_score_label.text = "Balls: " + str(GameManager.player_score)
	bot_score_label.text = "Balls: " + str(GameManager.bot_score)

func _type_string(type) -> String:
	match type:
		GameManager.BallType.SOLIDS:
			return "SOLIDS"
		GameManager.BallType.STRIPES:
			return "STRIPES"
		_:
			return "?"

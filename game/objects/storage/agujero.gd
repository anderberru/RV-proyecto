extends Area3D

signal ball_pocketed(ball)

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	print("pocket detected: ", body.name)
	if body.is_in_group("ball"):
		ball_pocketed.emit(body)

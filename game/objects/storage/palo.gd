@tool 
extends XRToolsPickable

var _two_hand_active := false
var _frozen_front_world_pos: Vector3 = Vector3.ZERO
var _front_frozen := false
var _prev_global_position := Vector3.ZERO

@onready var tip_area = $TipArea

func _ready():
	await get_tree().process_frame
	super()
	tip_area.body_entered.connect(_on_tip_hit)

func _on_tip_hit(body):
	if body.is_in_group("bola_blanca"):
		var tip_velocity = (global_position - _prev_global_position) / get_physics_process_delta_time()
		if tip_velocity.length() > 0.01:
			GameManager.on_cue_strike()

func _physics_process(_delta):
	_prev_global_position = global_position

	if not is_picked_up():
		return

	if not _grab_driver.secondary:
		if _two_hand_active:
			_grab_driver.remote_path = _grab_driver.get_path_to(self)
			_two_hand_active = false
		_front_frozen = false
		return

	if not _two_hand_active:
		_grab_driver.remote_path = NodePath()
		_two_hand_active = true

	var primary_controller = _grab_driver.primary.controller
	var secondary_controller = _grab_driver.secondary.controller
	if not primary_controller or not secondary_controller:
		return

	var primary_point = _grab_driver.primary.point
	var secondary_point = _grab_driver.secondary.point
	if not primary_point or not secondary_point:
		return

	var rear_pos: Vector3 = primary_controller.global_position
	var front_pos: Vector3 = secondary_controller.global_position
	var rear_grab_point: XRToolsGrabPoint = primary_point
	var front_grab_point: XRToolsGrabPoint = secondary_point

	if primary_point.position.y > 0:
		rear_pos = secondary_controller.global_position
		front_pos = primary_controller.global_position
		rear_grab_point = secondary_point
		front_grab_point = primary_point

	var trigger = secondary_controller.get_float("trigger")
	if trigger > 0.5:
		if not _front_frozen:
			_frozen_front_world_pos = front_grab_point.global_position
			_front_frozen = true
		front_pos = _frozen_front_world_pos
	else:
		_front_frozen = false

	var dir = (front_pos - rear_pos).normalized()
	if dir.length_squared() < 0.000001:
		return

	var up_hint = Vector3.FORWARD if abs(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var right = dir.cross(up_hint).normalized()
	if _grab_driver.primary.controller.name == "LeftHand":
		right = -right
	var up = right.cross(dir).normalized()

	var unrolled_basis = Basis(right, dir, up).orthonormalized()
	var final_basis = unrolled_basis.rotated(unrolled_basis.y, -PI/2)
	global_transform.basis = final_basis

	force_update_transform()

	var target = _grab_driver.primary.by.global_position
	global_position += target - rear_grab_point.global_position

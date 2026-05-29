@tool 
extends XRToolsPickable

# Si el palo está siendo agarrado con dos manos
var _two_hand_active := false

# Posición (del mundo) congelada de la mano delantera (al pulsar el gatillo)
var _frozen_front_world_pos: Vector3 = Vector3.ZERO

# Si la posición de la mano delantera está congelada
var _front_frozen := false

# Posición global del palo en el frame anterior (para calcular velocidad)
var _prev_global_position := Vector3.ZERO

# Área en la punta del palo para detectar golpes a la bola blanca
@onready var tip_area = $TipArea

func _ready():
	# Esperamos un frame para que XRTools esté completamente inicializado
	await get_tree().process_frame
	# Llamamos al _ready del padre (XRToolsPickable)
	super()
	# Conectamos la señal de detección de colisión en la punta del palo
	tip_area.body_entered.connect(_on_tip_hit)

# Llamado cuando algo entra en el área de la punta del palo
func _on_tip_hit(body):
	if body.is_in_group("bola_blanca"):
		# Calculamos la velocidad de la punta del palo en este frame
		var tip_velocity = (global_position - _prev_global_position) / get_physics_process_delta_time()
		# Solo cuenta como golpe si el palo se mueve lo suficientemente rápido
		if tip_velocity.length() > 0.01:
			GameManager.on_cue_strike()

func _physics_process(_delta):
	# Guardamos la posición actual para calcular la velocidad en el siguiente frame
	_prev_global_position = global_position

	# Si el palo no está agarrado, no hacemos nada más
	if not is_picked_up():
		return

	# Si solo hay una mano agarrando el palo
	if not _grab_driver.secondary:
		# Si estábamos en modo dos manos, restauramos el control de XRTools
		if _two_hand_active:
			_grab_driver.remote_path = _grab_driver.get_path_to(self)
			_two_hand_active = false
		# Descongelamos la posición delantera
		_front_frozen = false
		return

	# Activamos el modo dos manos y desactivamos el control automático de XRTools
	if not _two_hand_active:
		_grab_driver.remote_path = NodePath()
		_two_hand_active = true

	# Obtenemos los controladores XR de ambas manos
	var primary_controller = _grab_driver.primary.controller
	var secondary_controller = _grab_driver.secondary.controller
	if not primary_controller or not secondary_controller:
		return

	# Obtenemos los puntos de agarre de ambas manos
	var primary_point = _grab_driver.primary.point
	var secondary_point = _grab_driver.secondary.point
	if not primary_point or not secondary_point:
		return

	# Por defecto, la mano primaria es la trasera y la secundaria la delantera
	var rear_pos: Vector3 = primary_controller.global_position
	var front_pos: Vector3 = secondary_controller.global_position
	var rear_grab_point: XRToolsGrabPoint = primary_point
	var front_grab_point: XRToolsGrabPoint = secondary_point

	# Si el punto de agarre primario tiene Y > 0, es el delantero — intercambiamos
	if primary_point.position.y > 0:
		rear_pos = secondary_controller.global_position
		front_pos = primary_controller.global_position
		rear_grab_point = secondary_point
		front_grab_point = primary_point

	# Comprobamos si el gatillo de la mano secundaria está pulsado
	var trigger = secondary_controller.get_float("trigger")
	if trigger > 0.5:
		# Al pulsar el gatillo, congelamos la posición delantera en el espacio mundial
		if not _front_frozen:
			_frozen_front_world_pos = front_grab_point.global_position
			_front_frozen = true
		# Usamos la posición congelada como referencia delantera
		front_pos = _frozen_front_world_pos
	else:
		# Al soltar el gatillo, descongelamos la posición delantera
		_front_frozen = false

	# Calculamos la dirección del palo de la mano trasera a la delantera
	var dir = (front_pos - rear_pos).normalized()
	if dir.length_squared() < 0.000001:
		return

	# Calculamos los ejes del palo evitando singularidades con Vector3.UP
	var up_hint = Vector3.FORWARD if abs(dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	var right = dir.cross(up_hint).normalized()
	
	# Corregimos la orientación si la mano primaria es la izquierda
	if _grab_driver.primary.controller.name == "LeftHand":
		right = -right
	var up = right.cross(dir).normalized()

	# Construimos la base de rotación del palo sin corrección de giro
	var unrolled_basis = Basis(right, dir, up).orthonormalized()
	# Aplicamos corrección de -90° para alinear la malla del palo (eje Y) con la dirección
	var final_basis = unrolled_basis.rotated(unrolled_basis.y, -PI/2)
	global_transform.basis = final_basis

	# Forzamos la actualización del transform para que los nodos hijos se actualicen
	force_update_transform()

	# Anclamos el punto de agarre trasero a la posición de la mano primaria
	var target = _grab_driver.primary.by.global_position
	global_position += target - rear_grab_point.global_position

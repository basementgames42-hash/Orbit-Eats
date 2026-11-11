class_name GolemBot
extends WaiterBot
## Magma Market's heavy carrier: a slow stone robot that carries 6 and
## stomps straight over hot magma tiles (heat_immune) while the other robots
## wait for them to cool. It stocks the main counter like a Waiter-bot.

var _stomp: float = 0.0


func _init() -> void:
	heat_immune = true


func _physics_process(delta: float) -> void:
	super(delta)
	# Heavy, rocking walk instead of the hover bob.
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.1:
		_stomp += delta * 7.0
	model.position.y = absf(sin(_stomp)) * 0.06
	model.rotation.z = sin(_stomp) * 0.07

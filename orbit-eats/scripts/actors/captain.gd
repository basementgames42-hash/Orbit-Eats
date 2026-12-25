class_name Captain
extends CharacterBody3D
## The player's chef captain: floating-joystick movement, a carry stack, and a
## movement-modifier hook for planet twists (ice, low gravity, magma...).
##
## A movement modifier (a TwistModule) can have
##   func modify_velocity(captain: Captain, desired: Vector3, current: Vector3, delta: float) -> Vector3
##     changes how the captain walks (slower, slippery, stunned...)
##   func push_velocity(captain: Captain) -> Vector3
##     shoves the captain along on top of that (wind, belts)

const GRAVITY := 20.0

@onready var model: Node3D = $Model
@onready var carry: CarryStack = $Model/Tray/CarryStack

var move_speed: float = 4.0
var acceleration: float = 40.0
var turn_speed: float = 14.0
var pickup_time: float = 0.2
var movement_modifiers: Array[TwistModule] = []
## The captain's own walking speed. A twist's shove is added on top each frame
## and kept out of this: fed back in, it would build up frame after frame and
## pin the captain against a wall.
var walk_velocity: Vector3 = Vector3.ZERO
var _step_up: float = 0.0   # standing on something raised (boardwalks)

## Interaction flags read by stations, counters and cash piles.
var is_server: bool = true
var collects_cash: bool = true

var _joystick: Vector2 = Vector2.ZERO
var _walk_time: float = 0.0
var _head: Node3D

## Jump Pad float (low gravity): a scripted arc from _jump_from to _jump_to.
var jumping: bool = false
var _jump_from: Vector3
var _jump_to: Vector3
var _jump_t: float = 0.0
var _jump_time: float = 1.2
var _jump_height: float = 2.0
var _pad_jump: bool = true
var _rise_from: float = 0.0   # raised floors at both ends of a jump
var _rise_to: float = 0.0
var _squash: Tween


func _ready() -> void:
	add_to_group("carrier")
	add_to_group("captain")
	_use_art_model()
	EventBus.joystick_input.connect(func(v: Vector2) -> void: _joystick = v)
	EventBus.captain_upgraded.connect(func(_s: String, _l: int) -> void: _apply_stats())
	Gear.changed.connect(_apply_stats)
	# Movement twists (ice floors, low gravity...) adjust the captain's velocity.
	for m: TwistModule in TwistManager.modules.values():
		movement_modifiers.append(m)
	_apply_stats()


## Swap the greybox meshes for the Blender captain when it's available.
## The carry stack stays where it is: the Blender tray sits at the same spot.
func _use_art_model() -> void:
	var art := ModelFactory.glb("captain")
	if art == null:
		return
	for c in model.get_children():
		if c is MeshInstance3D:
			if c.name == "Tray":
				(c as MeshInstance3D).mesh = null
			else:
				c.visible = false
	model.add_child(art)
	_head = art.find_child("captain_head", true, false)
	Cosmetics.apply_captain(model, _head)
	EventBus.cosmetics_changed.connect(_on_cosmetics_changed)


func _on_cosmetics_changed() -> void:
	Cosmetics.apply_captain(model, _head)


func _apply_stats() -> void:
	var cfg: Dictionary = BalanceDB.get_global("captain", {})
	# Captain Gear adds on top of upgrades (Jet Boots, Pocket Apron...).
	move_speed = GameState.captain_stat("move_speed") * (1.0 + Gear.bonus("move_speed"))
	pickup_time = GameState.captain_stat("pickup_time")
	carry.capacity = roundi(GameState.captain_stat("carry_capacity") + Gear.bonus("carry"))
	acceleration = float(cfg.get("acceleration", acceleration))
	turn_speed = float(cfg.get("turn_speed", turn_speed))


## Which way the player is pushing right now (x, z), walls or not.
func input_direction() -> Vector2:
	return _read_input()


func _read_input() -> Vector2:
	if _joystick != Vector2.ZERO:
		return _joystick
	# Keyboard fallback for desktop testing.
	var v := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
			- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
			- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	return v.limit_length(1.0)


## Stands the captain still (teleports, landings, falls).
func halt() -> void:
	velocity = Vector3.ZERO
	walk_velocity = Vector3.ZERO


## Float across a gap to `to` in `duration` seconds (Jump Pads).
func start_jump(to: Vector3, duration: float, height: float, is_pad_jump: bool = true) -> void:
	if jumping:
		return
	jumping = true
	_pad_jump = is_pad_jump
	_jump_from = global_position
	_jump_to = Vector3(to.x, _jump_from.y, to.z)
	_jump_t = 0.0
	_jump_time = maxf(duration, 0.1)
	_jump_height = height
	_rise_from = _step_up
	_rise_to = TwistManager.floor_height(_jump_to)
	if _squash:
		_squash.kill()
	halt()
	if not is_pad_jump:
		return  # a bounce (hot tiles): keep facing the way we were going
	var dir := _jump_to - _jump_from
	model.rotation.y = atan2(-dir.x, -dir.z)
	EventBus.captain_jumped.emit(_jump_from, _jump_to)
	EventBus.sfx_requested.emit("jump")


func _jump_step(delta: float) -> void:
	_jump_t = minf(_jump_t + delta / _jump_time, 1.0)
	var t := _jump_t
	global_position = _jump_from.lerp(_jump_to, t) + Vector3.UP * (4.0 * _jump_height * t * (1.0 - t))
	# Low gravity: the tray's stack drifts apart and wobbles while floating.
	if _pad_jump:
		carry.float_amount = sin(t * PI)
		model.rotation.x = lerpf(-0.25, 0.2, t)
		# Stretched while flying fast, round again at the top.
		var tall := 1.0 + 0.16 * absf(cos(t * PI))
		model.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	carry.sway = 0.6
	_step_up = lerpf(_rise_from, _rise_to, t)
	model.position.y = _step_up
	if _jump_t >= 1.0:
		jumping = false
		carry.float_amount = 0.0
		model.rotation.x = 0.0
		halt()
		if not _pad_jump:
			return
		model.scale = Vector3(1.14, 0.78, 1.14)
		_squash = create_tween()
		_squash.tween_property(model, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		EventBus.captain_landed.emit(global_position)
		EventBus.sfx_requested.emit("thud")
		EventBus.camera_shake.emit(0.08)
		for m: TwistModule in TwistManager.modules.values():
			if m.has_method("on_captain_landed"):
				m.on_captain_landed(self)


const FALL_LIMIT := -3.0

## Where the captain stood when the planet loaded (inside the diner).
var _home: Vector3 = Vector3.INF


## Puts a captain who fell off the floor back where they started.
func _rescue() -> void:
	global_position = _home if _home != Vector3.INF else Vector3(0, 0.1, 4)
	halt()
	EventBus.camera_shake.emit(0.1)


func _physics_process(delta: float) -> void:
	if _home == Vector3.INF:
		_home = global_position + Vector3.UP * 0.1
	if jumping:
		_jump_step(delta)
		return
	var input := _read_input()
	var desired := Vector3(input.x, 0.0, input.y) * move_speed
	var next := walk_velocity.move_toward(desired, acceleration * delta)
	var push := Vector3.ZERO
	for mod in movement_modifiers:
		next = mod.modify_velocity(self, desired, next, delta)
		push += mod.push_velocity(self)
	if jumping:
		return  # a hot tile just bounced the captain into the air
	walk_velocity = next

	velocity.x = walk_velocity.x + push.x
	velocity.z = walk_velocity.z + push.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	# Walls stop the walking part too.
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		n.y = 0.0
		if n.length() > 0.5 and walk_velocity.dot(n) < 0.0:
			walk_velocity = walk_velocity.slide(n.normalized())
	# Safety net: if the captain ever ends up off the floor (through a gap
	# somewhere), put them back inside instead of falling forever.
	if global_position.y < FALL_LIMIT:
		_rescue()

	# Face and stride the way the captain walks, not the way the wind blows.
	var speed := Vector2(walk_velocity.x, walk_velocity.z).length()
	if speed > 0.1:
		var target_yaw := atan2(-walk_velocity.x, -walk_velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	_animate(delta, speed)


func _animate(delta: float, speed: float) -> void:
	var moving := clampf(speed / maxf(move_speed, 0.01), 0.0, 1.0)
	carry.sway = moving
	if moving > 0.05:
		_walk_time += delta * 12.0
	else:
		_walk_time = lerpf(_walk_time, roundf(_walk_time / PI) * PI, clampf(delta * 10.0, 0.0, 1.0))
	_step_up = move_toward(_step_up, TwistManager.floor_height(global_position), delta * 1.2)
	model.position.y = absf(sin(_walk_time)) * 0.06 * moving + _step_up
	model.rotation.z = sin(_walk_time) * 0.06 * moving
	if _head:
		# Idle breathing plus a little nod while walking.
		_head.position.y = sin(Time.get_ticks_msec() * 0.003) * 0.012 + absf(sin(_walk_time)) * 0.02 * moving
		_head.rotation.x = sin(_walk_time * 2.0) * 0.05 * moving

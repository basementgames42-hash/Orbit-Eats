class_name Tutorial
extends Node3D
## The first-90-seconds tutorial (design doc "Tutorial"):
##  1. move    – a hand shows dragging to move
##  2. grill   – walk to the grill and pick up a burger
##  3. counter – an arrow points to the counter; serve the first Blorp
##  4. cash    – walk onto the cash pile to collect it
##  5. buy     – earn enough for the first unlock and tap Buy on the pop-up card
## Then the tutorial ends and the goal hint in the top bar takes over.
## The current step is saved, so quitting mid-tutorial resumes it.
## It only advances while the game is running (title/intro cards pause it).

const STEPS := ["move", "grill", "counter", "cash", "buy"]

@export var captain_path: NodePath
@export var grill_path: NodePath
@export var counter_path: NodePath

var step: String = ""
var _captain: Captain
var _grill: Station
var _counter: Counter
var _arrows: GuideArrows
var _start_pos: Vector3
var _served: bool = false
var _collected: bool = false
var _buy_entry: Dictionary = {}


func _ready() -> void:
	if GameState.tutorial_done:
		queue_free()
		return
	_captain = get_node(captain_path)
	_grill = get_node(grill_path)
	_counter = get_node(counter_path)
	_arrows = GuideArrows.new()
	_arrows.captain = _captain
	add_child(_arrows)
	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: _served = true)
	EventBus.cash_collected.connect(func(_a: int, _p: Vector3) -> void: _collected = true)
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void:
		if step == "buy":
			_announce())
	var resume := GameState.tutorial_step
	if resume == "soda":  # saves from before the buy card
		resume = "buy"
	# Deferred so the HUD (which listens for instructions) is ready first.
	_enter.call_deferred(resume if STEPS.has(resume) else STEPS[0])


func _enter(s: String) -> void:
	step = s
	GameState.tutorial_step = s
	_start_pos = _captain.global_position
	_served = false
	_collected = false
	match s:
		"grill":
			_arrows.point_at(_grill.zone)
		"counter":
			_arrows.point_at(_counter.serve_zone)
		"cash":
			_arrows.point_at(_counter.cash_pile)
		_:
			_arrows.point_at(null)
	if s == "buy":
		_buy_entry = GameState.next_unlock_entry()
	EventBus.tutorial_guidance.emit(s != "buy")
	_announce()


func _announce() -> void:
	var text := ""
	match step:
		"move":
			text = "Drag anywhere to move"
		"grill":
			text = "Walk to the grill to grab some burgers"
		"counter":
			text = "Bring them to the counter to serve the Blorp"
		"cash":
			text = "Walk onto the cash to collect it!"
		"buy":
			var entry_name := str(_buy_entry.get("name", "next upgrade"))
			var cost := GameState.discounted(int(_buy_entry.get("cost", 0)))
			# While saving up, the goal bar (with its progress) says what to
			# earn; the big box comes back once it can be bought.
			if GameState.credits >= cost:
				text = "Tap Buy on the card to get the %s" % entry_name
	EventBus.tutorial_instruction.emit(text, step == "move")


func _physics_process(_delta: float) -> void:
	if step.is_empty():
		return
	var done := false
	match step:
		"move":
			var moved := _captain.global_position - _start_pos
			moved.y = 0.0
			done = moved.length() >= float(BalanceDB.get_global("tutorial", {}).get("move_distance", 1.5))
		"grill":
			done = not _captain.carry.is_empty()
		"counter":
			done = _served
		"cash":
			done = _collected or (_counter.cash_pile.total == 0 and GameState.credits > 0)
		"buy":
			done = _buy_entry.is_empty() or GameState.is_unlocked(str(_buy_entry["id"]))
	if done:
		_complete_step()


func _complete_step() -> void:
	Analytics.log_event("tutorial_step", {"step": step})
	var i := STEPS.find(step)
	if i + 1 < STEPS.size():
		_enter(STEPS[i + 1])
		return
	step = ""
	GameState.tutorial_done = true
	GameState.tutorial_step = ""
	_arrows.point_at(null)
	EventBus.tutorial_guidance.emit(false)
	EventBus.tutorial_finished.emit()
	EventBus.toast_requested.emit("You're a natural, Captain!")
	Analytics.log_event("tutorial_complete", {"seconds_since_install": int(Time.get_unix_time_from_system()) - GameState.install_time})
	SaveManager.queue_save()
	queue_free()

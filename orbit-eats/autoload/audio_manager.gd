extends Node
## Music per planet, SFX pooling, volume settings and haptics.
##
## Gameplay never calls this directly: it listens to EventBus (payments,
## unlocks, pickups...) and to EventBus.sfx_requested for one-off sounds.
## Music ducks while the game is paused (menus and popups).

const BUSES := {"music_volume": "Music", "sfx_volume": "SFX"}
const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL_SIZE := 10
const DUCK_DB := -9.0
const COIN_STREAK_WINDOW := 0.6  # seconds between coins that keep a streak going
const COIN_PITCH_STEP := 0.06
const COIN_PITCH_MAX := 1.7

var _streams: Dictionary = {}  # name -> AudioStream
var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _coin_streak: int = 0
var _last_coin_ms: int = -100000
var _played_this_frame: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name: String in BUSES.values():
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	for key: String in BUSES:
		_apply_volume(key, float(GameState.get_setting(key, 1.0)))
	EventBus.setting_changed.connect(func(key: String, value: Variant) -> void:
		if BUSES.has(key):
			_apply_volume(key, float(value)))

	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)

	_connect_events()
	play_music(BalanceDB.current_planet_id)


func _connect_events() -> void:
	EventBus.sfx_requested.connect(func(n: String) -> void: play(n))
	EventBus.rush_changed.connect(_on_rush_changed)
	EventBus.coin_landed.connect(play_coin)
	EventBus.item_picked_up.connect(func(_item: Node3D, carrier: Node) -> void:
		if not carrier.get("is_robot"):
			play("pickup", randf_range(0.95, 1.1)))
	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: play("happy", randf_range(0.95, 1.1)))
	EventBus.customer_left_unhappy.connect(func(_s: String) -> void: play("sad"))
	EventBus.cash_collected.connect(func(_a: int, _p: Vector3) -> void: haptic(HAPTIC_LIGHT))
	# Vibration: a light tick for frequent moments, a firm buzz for purchases,
	# a double buzz for the big ones.
	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: haptic(HAPTIC_TICK))
	EventBus.station_upgraded.connect(func(_id: String, level: int) -> void:
		var big := not GameState.station_milestone_at(level).is_empty()
		if big:
			haptic_double()
		else:
			haptic(HAPTIC_LIGHT))
	EventBus.captain_upgraded.connect(func(_s: String, _l: int) -> void: haptic(HAPTIC_FIRM))
	EventBus.robot_upgraded.connect(func(_s: String, _l: int) -> void: haptic(HAPTIC_FIRM))
	EventBus.chef_rank_up.connect(func(_r: int, _t: String) -> void:
		haptic_double()
		EventBus.camera_shake.emit(0.15))
	EventBus.streak_changed.connect(func(streak: int, broke: bool) -> void:
		if broke:
			haptic(HAPTIC_FIRM)
		elif (BalanceDB.get_global("streak", {}).get("milestones", []) as Array).any(func(m: Variant) -> bool: return int(m) == streak):
			haptic_double())
	EventBus.cash_stolen.connect(func(_a: int, _p: Vector3) -> void: haptic_double(HAPTIC_FIRM))
	EventBus.customer_left_unhappy.connect(func(_s: String) -> void: haptic(HAPTIC_FIRM))
	EventBus.crate_opened.connect(func(_t: String, _r: Dictionary) -> void: haptic_double())
	EventBus.planet_completed.connect(func(_id: String) -> void:
		haptic(HAPTIC_BIG)
		EventBus.camera_shake.emit(0.3))
	EventBus.twist_success.connect(func(id: String) -> void:
		if id == "hot_food":
			play("toasty"))
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		var is_robot := false
		for s: Dictionary in BalanceDB.get_planet_value("staff", []):
			if s["id"] == id:
				is_robot = true
		play("robot" if is_robot else "unlock")
		haptic(HAPTIC_FIRM))
	for sig: Signal in [EventBus.recipe_discovered, EventBus.codex_card_unlocked, EventBus.field_manual_updated]:
		sig.connect(func(_id: String) -> void: play("happy", 1.2))


func _process(_delta: float) -> void:
	_played_this_frame.clear()
	if _music.playing:
		var target := DUCK_DB if get_tree().paused else 0.0
		_music.volume_db = move_toward(_music.volume_db, target, 30.0 * get_process_delta_time())


# --- Playback ----------------------------------------------------------------

func _stream(sfx_name: String) -> AudioStream:
	if not _streams.has(sfx_name):
		var path := SFX_DIR + sfx_name + ".wav"
		_streams[sfx_name] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sfx_name]


## Plays a one-shot sound from assets/audio/sfx/. The same sound only plays
## once per frame, so a burst of identical events doesn't stack up.
func play(sfx_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if _played_this_frame.has(sfx_name):
		return
	var stream := _stream(sfx_name)
	if stream == null:
		return
	_played_this_frame[sfx_name] = true
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


## Coin chime whose pitch climbs while coins keep arriving close together.
func play_coin() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_coin_ms < COIN_STREAK_WINDOW * 1000.0:
		_coin_streak += 1
	else:
		_coin_streak = 0
	_last_coin_ms = now
	_played_this_frame.erase("coin")
	play("coin", minf(1.0 + _coin_streak * COIN_PITCH_STEP, COIN_PITCH_MAX), -4.0)


func coin_streak() -> int:
	return _coin_streak


## Rush events can nudge the music tempo (Magma Market's Eruption).
func _on_rush_changed(active: bool) -> void:
	var pitch := float(BalanceDB.get_planet_value("rush", {}).get("music_pitch", 1.0)) if active else 1.0
	create_tween().tween_property(_music, "pitch_scale", pitch, 1.5)


func play_music(planet_id: String) -> void:
	_music.pitch_scale = 1.0
	# A map can borrow another's loop (the weekend event diners do).
	planet_id = str(BalanceDB.planet_config(planet_id).get("music", planet_id))
	var path := MUSIC_DIR + planet_id + "_loop.wav"
	if not ResourceLoader.exists(path):
		_music.stop()
		return
	var stream: AudioStreamWAV = load(path)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_music.stream = stream
	_music.play()


func _exit_tree() -> void:
	# Release streams before the engine shuts down (avoids leak warnings).
	_music.stop()
	_music.stream = null
	for p in _pool:
		p.stop()
		p.stream = null
	_streams.clear()


func is_music_playing() -> bool:
	return _music.playing


func music_volume_db() -> float:
	return _music.volume_db


# --- Haptics -----------------------------------------------------------------

## Light vibration on payments and unlocks (mobile only; respects settings).
const HAPTIC_TICK := 10    # serves: barely there
const HAPTIC_LIGHT := 18   # cash, station levels
const HAPTIC_FIRM := 40    # purchases, losses
const HAPTIC_BIG := 120    # planet complete

## Vibrates the phone (native apps and phone browsers; desktops ignore it).
## Off with the Vibration setting.
func haptic(duration_ms: int = HAPTIC_LIGHT, amplitude: float = 0.5) -> void:
	if not bool(GameState.get_setting("haptics", true)):
		return
	if OS.has_feature("mobile") or OS.has_feature("web"):
		Input.vibrate_handheld(duration_ms, amplitude)


## Two quick buzzes, for milestones and big rewards.
func haptic_double(duration_ms: int = 30) -> void:
	haptic(duration_ms, 0.8)
	get_tree().create_timer(0.11, true, false, true).timeout.connect(func() -> void: haptic(duration_ms, 0.8))


# --- Volume --------------------------------------------------------------------

func _apply_volume(key: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(BUSES[key])
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func bus_volume_db(key: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUSES[key]))

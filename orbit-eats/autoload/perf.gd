extends Node
## Keeps phones and the web build smooth. Phones (and iPhone browsers) render
## 3D at the screen's full retina resolution, which is the biggest cost by
## far, so on mobile and web the 3D view is drawn at about 720 px wide and
## scaled up (the UI stays sharp). If the frame rate still sags, quality
## steps down: lower 3D resolution, then no sun shadows. Desktop is left alone.

## Target width of the 3D render in pixels on phones.
const TARGET_3D_WIDTH := 720.0
const MIN_SCALE := 0.45
const SAMPLE_SECONDS := 3.0
## Average fps under this (at a 60 fps cap) steps quality down.
const LOW_FPS := 48.0

var active: bool = false
var scale_3d: float = 1.0
var shadows_off: bool = false
var _sample_t: float = 0.0
var _frames: int = 0
var _settle_t: float = 4.0  # let scenes load before judging


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = (OS.has_feature("web") or OS.has_feature("mobile")) and DisplayServer.get_name() != "headless"
	if not active:
		set_process(false)
		return
	get_window().size_changed.connect(_apply_scale)
	get_tree().node_added.connect(_on_node_added)
	_apply_scale()


## The 3D resolution scale for the current window, before any step-downs.
func base_scale() -> float:
	var w := float(get_window().size.x)
	return clampf(TARGET_3D_WIDTH / maxf(w, 1.0), MIN_SCALE, 1.0)


func _apply_scale() -> void:
	var vp := get_viewport()
	scale_3d = minf(scale_3d, base_scale()) if scale_3d < 1.0 else base_scale()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale_3d


func _process(delta: float) -> void:
	if _settle_t > 0.0:
		_settle_t -= delta
		return
	_frames += 1
	_sample_t += delta
	if _sample_t < SAMPLE_SECONDS:
		return
	var fps := _frames / _sample_t
	_frames = 0
	_sample_t = 0.0
	var cap := float(Engine.max_fps) if Engine.max_fps > 0 else 60.0
	if fps >= minf(LOW_FPS, cap * 0.8) or get_tree().paused:
		return
	if scale_3d > MIN_SCALE + 0.01:
		scale_3d = maxf(MIN_SCALE, scale_3d - 0.1)
		get_viewport().scaling_3d_scale = scale_3d
		print("Perf: %.0f fps, 3D scale -> %.2f" % [fps, scale_3d])
	elif not shadows_off:
		shadows_off = true
		_set_shadows(get_tree().root)
		print("Perf: %.0f fps, sun shadows off" % fps)
	else:
		set_process(false)  # nothing left to trade


func _on_node_added(n: Node) -> void:
	if shadows_off and n is DirectionalLight3D:
		(n as DirectionalLight3D).shadow_enabled = false


func _set_shadows(root: Node) -> void:
	for l in root.find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).shadow_enabled = false

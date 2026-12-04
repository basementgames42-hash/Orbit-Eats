class_name SafeArea
extends RefCounted
## Phone notches, camera holes and home indicators: how far (in viewport
## pixels, 1080-wide UI space) the top and bottom UI must stay in from the
## screen edges.
##  - Android / iOS: DisplayServer's safe area.
##  - Web: the browser's CSS env(safe-area-inset-*) (the page uses
##    viewport-fit=cover, so the canvas reaches under the notch).
##  - Desktop: none.
## For testing, the user argument --safe-area=TOP,BOTTOM (in UI pixels)
## fakes a notch.

static var _cached: Vector2 = Vector2(-1, -1)


## Vector2(top, bottom) insets in viewport pixels. `viewport` converts
## screen pixels to UI pixels.
static func insets(viewport: Viewport, refresh: bool = false) -> Vector2:
	if _cached.x >= 0.0 and not refresh:
		return _cached
	var top := 0.0
	var bottom := 0.0
	var forced := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--safe-area="):
			var parts := a.trim_prefix("--safe-area=").split(",")
			top = float(parts[0])
			bottom = float(parts[1]) if parts.size() > 1 else 0.0
			forced = true
	if not forced:
		var ui_size := viewport.get_visible_rect().size
		var win := Vector2(DisplayServer.window_get_size())
		var scale := ui_size.y / maxf(win.y, 1.0)
		if OS.has_feature("web"):
			var px := _web_insets()
			top = px.x * scale
			bottom = px.y * scale
		elif OS.has_feature("mobile"):
			var safe := DisplayServer.get_display_safe_area()
			var screen := Vector2(DisplayServer.screen_get_size())
			top = float(safe.position.y) * scale
			bottom = maxf(0.0, screen.y - float(safe.end.y)) * scale
	_cached = Vector2(maxf(top, 0.0), maxf(bottom, 0.0))
	return _cached


## The browser's safe-area insets in canvas pixels (CSS px × devicePixelRatio).
static func _web_insets() -> Vector2:
	if not ClassDB.class_exists("JavaScriptBridge") and not Engine.has_singleton("JavaScriptBridge"):
		return Vector2.ZERO
	var js := """
		(function() {
			var d = document.createElement('div');
			d.style.cssText = 'position:fixed;top:0;left:0;padding-top:env(safe-area-inset-top);padding-bottom:env(safe-area-inset-bottom);visibility:hidden';
			document.body.appendChild(d);
			var cs = getComputedStyle(d);
			var r = (parseFloat(cs.paddingTop) || 0) + ',' + (parseFloat(cs.paddingBottom) || 0) + ',' + (window.devicePixelRatio || 1);
			d.remove();
			return r;
		})()
	"""
	var res: Variant = JavaScriptBridge.eval(js, true)
	if res == null:
		return Vector2.ZERO
	var parts := str(res).split(",")
	if parts.size() < 3:
		return Vector2.ZERO
	var dpr := float(parts[2])
	return Vector2(float(parts[0]) * dpr, float(parts[1]) * dpr)

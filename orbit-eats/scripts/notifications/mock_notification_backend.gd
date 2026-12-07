class_name MockNotificationBackend
extends NotificationBackend
## Records scheduled notifications instead of sending them (desktop, web and
## tests). `supported` pretends to be a phone; permission is granted at once.

var supported: bool = false
var granted: bool = false
## id -> {"title", "body", "delay"}
var scheduled: Dictionary = {}


func is_supported() -> bool:
	return supported


func has_permission() -> bool:
	return granted


func request_permission() -> void:
	granted = true
	permission_result.emit(true)


func schedule(id: String, title: String, body: String, delay_seconds: int) -> void:
	scheduled[id] = {"title": title, "body": body, "delay": delay_seconds}
	if OS.is_debug_build() and supported:
		print("Notification '%s' in %ds: %s" % [id, delay_seconds, body])


func cancel_all() -> void:
	scheduled.clear()

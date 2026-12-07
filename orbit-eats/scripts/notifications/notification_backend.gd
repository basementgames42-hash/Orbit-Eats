class_name NotificationBackend
extends Node
## Interface between Notifier and the phone's local notifications. The mock
## backend implements it for desktop, web and tests (it only records what
## would be sent); a store build plugs in an Android/iOS local-notification
## plugin implementing the same calls.

## Fired after request_permission() with the OS's answer.
signal permission_result(granted: bool)


func is_supported() -> bool:
	return false


func has_permission() -> bool:
	return false


func request_permission() -> void:
	permission_result.emit(false)


## Shows `body` after `delay_seconds`, replacing any earlier one with this id.
func schedule(_id: String, _title: String, _body: String, _delay_seconds: int) -> void:
	pass


func cancel_all() -> void:
	pass

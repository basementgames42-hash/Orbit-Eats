class_name BusserBot
extends Robot
## Collects the cash customers leave on tables (walking onto a table's cash
## pile collects it, same as the captain), then returns to the charging bay.

var _table: Table
var _at_home: bool = true


func _ready() -> void:
	super()
	collects_cash = true


func _job(_delta: float) -> void:
	if _table and (_table.cash_pile.total <= 0 or not _table.active):
		_table = null
	if not _should_think():
		return
	if _table == null:
		_table = _pick_table()
		if _table:
			go_to(_table.busser_spot(global_position))
			_at_home = false
		elif not _at_home and not is_moving():
			go_to(home)
			_at_home = true
	elif not is_moving() and distance_to_target() > 0.6:
		go_to(_table.busser_spot(global_position))


func _pick_table() -> Table:
	var best: Table = null
	var best_score := -INF
	for t: Table in get_tree().get_nodes_in_group("tables"):
		if not t.active or t.cash_pile.total <= 0:
			continue
		# Prefer big piles that are close by.
		var score := float(t.cash_pile.total) - global_position.distance_to(t.global_position) * 2.0
		if score > best_score:
			best_score = score
			best = t
	return best

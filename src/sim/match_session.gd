class_name MatchSession
extends RefCounted

var current_tick: int = 0


func reset() -> void:
	current_tick = 0


func advance_tick() -> int:
	current_tick += 1
	return current_tick


func submit_local_input(_player_id: int, _frame: InputFrame) -> void:
	pass

class_name LocalMatchSession
extends MatchSession

var last_input_by_player: Dictionary = {}


func submit_local_input(player_id: int, frame: InputFrame) -> void:
	last_input_by_player[player_id] = frame

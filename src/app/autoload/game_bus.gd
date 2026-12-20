extends Node

signal request_start_match(mode_id: StringName)
signal request_start_practice
signal request_open_locker
signal request_open_online_lobby
signal request_start_online_match(cfg: Dictionary)
signal request_open_tournament
signal request_start_tournament_match(cfg: Dictionary)
signal request_return_to_title

signal shuttle_hit(kind: StringName, world_pos: Vector3, is_human: bool)
signal net_clipped(world_pos: Vector3)
signal serve_ready
signal point_scored(winner_team: int, reason: String)
signal ui_clicked
signal settings_changed

extends Node

# Real 2-Process ENet Online Multiplayer + Tournament Cup End-to-End Verification Harness!
# Tests real ENet UDP socket handshake, Roster/Hero sync, Chat, Match Launch,
# Host Authoritative Serve -> Client net_event_struck RPC, Client 60Hz InputFrame -> Host Movement,
# 30Hz World Snapshots, Quick Emote RPC, and Tournament 8-Hero Bracket!

const MATCH_SCENE: PackedScene = preload("res://src/gameplay/match/match_scene.tscn")
const TEST_PORT: int = 7788

class SyntheticOnlineInput:
	extends InputProvider
	var move_dir: Vector2 = Vector2.ZERO
	var aim_pos: Vector2 = Vector2(0.0, -4.0)
	var trigger_serve_at_tick: int = -1

	func sample(_dt: float, ctx: Dictionary) -> InputFrame:
		var f := InputFrame.new()
		f.tick = int(ctx["tick"])
		f.move_xz = move_dir
		f.aim_world = aim_pos
		f.has_aim = true
		if trigger_serve_at_tick > 0 and f.tick == trigger_serve_at_tick:
			f.action_bits = InputFrame.ACTION_CLEAR
		return f

var _role: String = "host"
var _match: MatchController = null
var _elapsed: float = 0.0
var _step: int = 0
var _p1_initial_pos: Vector3 = Vector3.ZERO
var _p1_tracked: bool = false

var _got_roster_2: bool = false
var _got_chat: bool = false
var _got_match_launch: bool = false
var _got_snapshot: bool = false
var _got_struck_on_client: bool = false
var _got_skill_on_client: bool = false
var _got_return_lobby: bool = false
var _got_emote: bool = false
var _got_client_input_on_host: bool = false
var _reticle_isolation_ok: bool = false
var _tournament_ok: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--e2e-role="):
			_role = arg.split("=", false, 1)[1]

	if _role == "host":
		_verify_tournament_bracket()

	OnlineManager.roster_updated.connect(_on_roster)
	OnlineManager.chat_received.connect(_on_chat)
	OnlineManager.match_launch_received.connect(_on_launch)
	OnlineManager.net_world_snapshot.connect(_on_snap)
	OnlineManager.net_event_struck.connect(_on_struck)
	OnlineManager.net_event_skill_triggered.connect(_on_skill)
	OnlineManager.net_event_quick_emote.connect(_on_emote)
	OnlineManager.return_to_lobby_received.connect(_on_return_lobby)

	if _role == "host":
		ProfileStore.unlock_and_equip("outfits", "emperor_kuro", 0)
		var err := OnlineManager.host_room("E2E Arena", "1v1", "cyber_dome", 7, TEST_PORT, false)
		if err != OK:
			printerr("[E2E-HOST] FAIL: host_room err=%d" % err)
			get_tree().quit(1)
			return
		print("[E2E-HOST] Hosting ENet UDP :%d with Emperor Kuro" % TEST_PORT)
	else:
		ProfileStore.unlock_and_equip("outfits", "frost_yuki", 0)
		var err := OnlineManager.join_room("127.0.0.1", TEST_PORT)
		if err != OK:
			printerr("[E2E-CLIENT] FAIL: join_room err=%d" % err)
			get_tree().quit(1)
			return
		print("[E2E-CLIENT] Connecting to 127.0.0.1:%d with Frost Yuki" % TEST_PORT)


func _verify_tournament_bracket() -> void:
	TournamentManager.start_new_cup()
	var ok := TournamentManager.seeds.size() == 8 and TournamentManager.current_round == 0
	var cfg0 := TournamentManager.get_next_match_config()
	ok = ok and str(cfg0.get("round_name", "")) == "TỨ KẾT" and str(cfg0.get("court_id", "")) == "indoor_maple"
	var r0 := TournamentManager.report_player_match_result(true, 7, 3)
	ok = ok and TournamentManager.current_round == 1 and not bool(r0.get("champion", false))
	var cfg1 := TournamentManager.get_next_match_config()
	ok = ok and str(cfg1.get("round_name", "")) == "BÁN KẾT" and str(cfg1.get("court_id", "")) == "kyoto_sakura"
	var _r1 := TournamentManager.report_player_match_result(true, 9, 5)
	ok = ok and TournamentManager.current_round == 2
	var cfg2 := TournamentManager.get_next_match_config()
	ok = ok and str(cfg2.get("round_name", "")) == "CHUNG KẾT" and str(cfg2.get("court_id", "")) == "cyber_dome"
	var r2 := TournamentManager.report_player_match_result(true, 11, 7)
	ok = ok and TournamentManager.player_champion and bool(r2.get("champion", false))
	_tournament_ok = ok
	print("[E2E-HOST] Tournament 8-Hero Cup Bracket E2E: %s" % ("PASS" if ok else "FAIL"))


func _on_roster(roster: Dictionary) -> void:
	if roster.size() >= 2:
		_got_roster_2 = true
		if _role == "client" and _step == 0:
			_step = 1
			OnlineManager.toggle_ready()
			OnlineManager.send_chat("E2E Ready!")


func _on_chat(_sender: String, text: String, _team: int) -> void:
	if text == "E2E Ready!":
		_got_chat = true


func _on_launch(cfg: Dictionary) -> void:
	_got_match_launch = true
	_match = MATCH_SCENE.instantiate() as MatchController
	_match.online_match = true
	_match.online_config = cfg
	_match.initial_mode_id = &"1v1"
	add_child(_match)

	# Inject synthetic deterministic player input into MatchController's local human slot!
	if _match._human_player != null:
		var syn := SyntheticOnlineInput.new()
		if _role == "host":
			syn.move_dir = Vector2(0.4, 0.0)
			syn.aim_pos = Vector2(-1.4, -4.4)
			syn.trigger_serve_at_tick = 24
		else:
			syn.move_dir = Vector2(-0.85, -0.35).normalized()
			syn.aim_pos = Vector2(1.2, 4.2)
		_match._providers[_match._human_player.player_id] = syn

	if _role == "host" and _match._players.size() >= 2:
		_p1_initial_pos = _match._players[1].global_position
		_p1_tracked = true
		_reticle_isolation_ok = _match._players[0].is_local_viewer and (not _match._players[1].is_local_viewer)
	elif _role == "client" and _match._players.size() >= 2:
		_reticle_isolation_ok = (not _match._players[0].is_local_viewer) and _match._players[1].is_local_viewer

	print("[E2E-%s] Online MatchController launched (local_team=%d, court=%s)" % [_role.to_upper(), OnlineManager.local_team, str(cfg.get("court_id", ""))])


func _on_snap(snap: Dictionary) -> void:
	if snap.has("pl") and (snap["pl"] as Array).size() >= 2:
		_got_snapshot = true


func _on_struck(data: Dictionary) -> void:
	if data.has("vel"):
		_got_struck_on_client = true


func _on_skill(_pid: int, sk_id: StringName, _aim: Vector2, _has: bool) -> void:
	if sk_id == &"imperial_phoenix":
		_got_skill_on_client = true


func _on_return_lobby() -> void:
	_got_return_lobby = true


func _on_emote(_team: int, _sender: String, text: String) -> void:
	if text.contains("ĐỈNH"):
		_got_emote = true


func _physics_process(delta: float) -> void:
	_elapsed += delta

	if _role == "host":
		if _got_roster_2 and _got_chat and _step == 0:
			_step = 1
			OnlineManager.host_start_match()
		if _match != null and _p1_tracked and _match._players.size() >= 2:
			var p1 := _match._players[1]
			if p1.global_position.distance_to(_p1_initial_pos) > 0.30:
				_got_client_input_on_host = true
			if _step == 1 and _elapsed > 1.8:
				_step = 2
				OnlineManager.send_quick_emote("🔥 ĐỈNH CAO!")
				OnlineManager.broadcast_event_skill_triggered(0, &"imperial_phoenix", Vector2(-1.2, -4.0), true)
			if _step == 2 and _elapsed > 2.3:
				_step = 3
				OnlineManager.host_return_to_lobby()
		if _got_roster_2 and _got_chat and _got_match_launch and _got_emote and _got_client_input_on_host and _got_return_lobby and _reticle_isolation_ok and _tournament_ok and _elapsed > 2.6:
			print("[E2E-HOST] ALL ONLINE HOST + INPUT + SKILL + REMATCH + TOURNAMENT CHECKS PASSED!")
			_clean_quit(0)
			return
	else:
		if _got_roster_2 and _got_chat and _got_match_launch and _got_snapshot and _got_struck_on_client and _got_skill_on_client and _got_emote and _got_return_lobby and _reticle_isolation_ok and _elapsed > 2.5:
			print("[E2E-CLIENT] ALL ONLINE CLIENT SYNC + SERVE + SKILL + REMATCH CHECKS PASSED (team=%d, ping=%dms)!" % [OnlineManager.local_team, OnlineManager.current_ping_ms])
			_clean_quit(0)
			return

	if _elapsed > 10.0:
		printerr("[E2E-%s] TIMEOUT! roster2=%s chat=%s launch=%s snap=%s struck=%s skill=%s emote=%s lobby=%s ret=%s host_rx_in=%s tour=%s" % [
			_role.to_upper(), _got_roster_2, _got_chat, _got_match_launch, _got_snapshot, _got_struck_on_client, _got_skill_on_client, _got_emote, _got_return_lobby, _reticle_isolation_ok, _got_client_input_on_host, _tournament_ok
		])
		_clean_quit(1)


func _clean_quit(code: int) -> void:
	OnlineManager.disconnect_all(true)
	if _match != null:
		_match.queue_free()
		_match = null
	get_tree().quit(code)

extends Node

# Real 3-Process Cross-Platform Cloud WebSocket Online E2E Test!
# Process 1: Python FastAPI Global Relay Server (ws://127.0.0.1:8089/ws)
# Process 2: Godot Headless PC Client A (--e2e-role=host --platform=pc)
# Process 3: Godot Headless Mobile Client B (--e2e-role=client --platform=mobile)
# Verifies:
#   1) 6-Char Room Code Creation + Public Room Discovery + Join by Code
#   2) Cross-Platform Roster Sync (PC vs Mobile), Chat, Ready, Launch
#   3) 60Hz Binary WebSocket Client InputFrame -> Host Movement
#   4) Host Serve -> Client Struck Binary Packet + Ultimate Skill Binary Packet + 30Hz Snapshots + Quick Emote
#   5) Rematch Return-to-Lobby Sync
#   6) Global Quick-Match Auto-Pairing (1v1) with ZERO room code!

const MATCH_SCENE: PackedScene = preload("res://src/gameplay/match/match_scene.tscn")
const WS_URL: String = "ws://127.0.0.1:8089/ws"

class SyntheticCloudInput:
	extends InputProvider
	var move_dir: Vector2 = Vector2.ZERO
	var aim_pos: Vector2 = Vector2(0.0, -4.0)
	var trigger_serve_at_tick: int = -1
	var pending_bits: int = 0

	func sample(_dt: float, ctx: Dictionary) -> InputFrame:
		var f := InputFrame.new()
		f.tick = int(ctx["tick"])
		f.move_xz = move_dir
		f.aim_world = aim_pos
		f.has_aim = true
		if trigger_serve_at_tick > 0 and f.tick == trigger_serve_at_tick:
			f.action_bits |= InputFrame.ACTION_CLEAR
		if pending_bits != 0:
			f.action_bits |= pending_bits
			pending_bits = 0
		return f

var _role: String = "host"
var _ws_url: String = WS_URL
var _match: MatchController = null
var _elapsed: float = 0.0
var _stage: int = 0
var _p1_start: Vector3 = Vector3.ZERO
var _p1_tracked: bool = false
var _joined_code: String = ""

var _ws_ok: bool = false
var _code_ok: bool = false
var _roster2_ok: bool = false
var _chat_ok: bool = false
var _launch1_ok: bool = false
var _snap_ok: bool = false
var _struck_ok: bool = false
var _skill_ok: bool = false
var _emote_ok: bool = false
var _host_rx_input_ok: bool = false
var _t0_serve_ace_ok: bool = false
var _t1_client_serve_ace_ok: bool = false
var _client_serve_sent: bool = false
var _client_serve_delay: float = 0.0
var _syn: SyntheticCloudInput = null
var _return_lobby_ok: bool = false
var _quickmatch_ok: bool = false
var _room_poll_t: float = 0.0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--e2e-role="):
			_role = arg.split("=", false, 1)[1]
		elif arg.begins_with("--ws-url="):
			_ws_url = arg.split("=", false, 1)[1]

	OnlineManager.cloud_status_changed.connect(_on_cloud_status)
	OnlineManager.cloud_rooms_updated.connect(_on_rooms)
	OnlineManager.roster_updated.connect(_on_roster)
	OnlineManager.chat_received.connect(_on_chat)
	OnlineManager.match_launch_received.connect(_on_launch)
	OnlineManager.net_world_snapshot.connect(_on_snap)
	OnlineManager.net_event_struck.connect(_on_struck)
	OnlineManager.net_event_skill_triggered.connect(_on_skill)
	OnlineManager.net_event_quick_emote.connect(_on_emote)
	OnlineManager.net_event_point_scored.connect(_on_point_scored)
	OnlineManager.net_event_serve_reset.connect(_on_serve_reset)
	OnlineManager.return_to_lobby_received.connect(_on_return_lobby)

	if _role == "host":
		assert(OnlineManager.normalize_ws_url("103.82.12.34:8080") == "ws://103.82.12.34:8080/ws", "Raw VPS IPv4 must default to ws://")
		assert(OnlineManager.normalize_ws_url("172.16.0.5:8765") == "ws://172.16.0.5:8765/ws", "Private IPv4 must default to ws://")
		assert(OnlineManager.normalize_ws_url("play.myvps.vn") == "wss://play.myvps.vn/ws", "Domain must default to wss://")
		assert(OnlineManager.normalize_ws_url("http://play.myvps.vn:8080") == "ws://play.myvps.vn:8080/ws", "Explicit http:// must stay ws://")
		assert(ProfileStore.owns_item("rackets", "sakura_bloom") and ProfileStore.owns_item("rackets", "imperial_phoenix"), "CatalogDB racket IDs must match ProfileStore")
		ProfileStore.unlock_and_equip("outfits", "emperor_kuro", 0)
		assert(ProfileStore.get_equipped_outfit_id() == "emperor_kuro", "unlock_and_equip must update equipped hero synchronously!")
	else:
		ProfileStore.unlock_and_equip("outfits", "frost_yuki", 0)
		assert(ProfileStore.get_equipped_outfit_id() == "frost_yuki", "unlock_and_equip must update equipped hero synchronously!")

	OnlineManager.connect_cloud(_ws_url, false, false)
	print("[CLOUD-E2E-%s] Connecting to %s (platform=%s)" % [_role.to_upper(), _ws_url, PlatformProfile.profile_name()])


func _on_cloud_status(connected: bool, _cnt: int, _msg: String) -> void:
	if connected and not _ws_ok:
		_ws_ok = true
		if _role == "host":
			OnlineManager.cloud_create_room("Global CrossPlay Room", "1v1", "cyber_dome", 7, true)
		else:
			OnlineManager.cloud_refresh_rooms()


func _on_rooms(rooms: Array, _cnt: int) -> void:
	if _role == "client" and _joined_code == "" and _stage == 0:
		for r in rooms:
			var d := r as Dictionary
			var code := str(d.get("room_code", ""))
			if code.length() == 6:
				_joined_code = code
				_code_ok = true
				print("[CLOUD-E2E-CLIENT] Discovered Public Room Code: %s — joining!" % code)
				OnlineManager.cloud_join_room(code)
				return


func _on_roster(roster: Dictionary) -> void:
	if OnlineManager.cloud_room_code.length() == 6:
		_code_ok = true
	if roster.size() >= 2:
		_roster2_ok = true
		if _role == "client" and _stage == 0:
			_stage = 1
			OnlineManager.toggle_ready()
			OnlineManager.send_chat("CrossPlay Mobile Ready!")


func _on_chat(_sender: String, text: String, _team: int) -> void:
	if text == "CrossPlay Mobile Ready!":
		_chat_ok = true


func _on_launch(cfg: Dictionary) -> void:
	if bool(cfg.get("quickmatch", false)):
		_quickmatch_ok = true
		print("[CLOUD-E2E-%s] GLOBAL QUICK-MATCH AUTO-PAIRED! room=%s team=%d" % [_role.to_upper(), str(cfg.get("room_code", "")), OnlineManager.local_team])
		return

	_launch1_ok = true
	if _match != null:
		_match.queue_free()
	_match = MATCH_SCENE.instantiate() as MatchController
	_match.online_match = true
	_match.online_config = cfg
	_match.initial_mode_id = &"1v1"
	add_child(_match)

	if _match._human_player != null:
		_syn = SyntheticCloudInput.new()
		if _role == "host":
			_syn.move_dir = Vector2(0.4, 0.0)
			_syn.aim_pos = Vector2(-1.4, -4.4)
			_syn.trigger_serve_at_tick = 32
		else:
			_syn.move_dir = Vector2(-0.85, -0.35).normalized()
			_syn.aim_pos = Vector2(1.4, 4.2) # Team 1 aiming into Team 0's +Z court!
		_match._providers[_match._human_player.player_id] = _syn

	if _role == "host" and _match._players.size() >= 2:
		_p1_start = _match._players[1].global_position
		_p1_tracked = true
	print("[CLOUD-E2E-%s] Cloud WS Match launched (code=%s, team=%d, host=%s)" % [_role.to_upper(), OnlineManager.cloud_room_code, OnlineManager.local_team, OnlineManager.is_host()])


func _on_snap(snap: Dictionary) -> void:
	if snap.has("pl") and (snap["pl"] as Array).size() >= 2:
		_snap_ok = true


func _on_struck(data: Dictionary) -> void:
	if data.has("vel"):
		_struck_ok = true


func _on_skill(_pid: int, sk_id: StringName, _aim: Vector2, _has: bool) -> void:
	if sk_id == &"imperial_phoenix":
		_skill_ok = true


func _on_emote(_team: int, _sender: String, text: String) -> void:
	if text.contains("ĐỈNH"):
		_emote_ok = true


func _on_point_scored(data: Dictionary) -> void:
	if _role == "client":
		var w := int(data.get("winner", -1))
		var r := str(data.get("reason", ""))
		print("[CLOUD-E2E-CLIENT] Point scored: winner=%d reason=%s" % [w, r])
		if w == 1 and r == "ACE +1":
			_t1_client_serve_ace_ok = true
		# Send a stale click during POINT_SCORED to verify Host flushes stale inputs!
		if _syn != null:
			_syn.pending_bits |= InputFrame.ACTION_CLEAR


func _on_serve_reset(data: Dictionary) -> void:
	if _role == "client" and int(data.get("srv_team", 0)) == 1 and not _client_serve_sent:
		_client_serve_delay = 0.42
		print("[CLOUD-E2E-CLIENT] Serve rotated to Team 1 (Client)! Will send DROP serve over Cloud WS...")


func _on_return_lobby() -> void:
	_return_lobby_ok = true
	if _match != null:
		_match.queue_free()
		_match = null
	# Now test Phase 2: Leave room & hit Global Quick-Match Auto-Pairing!
	OnlineManager.cloud_leave_room()
	OnlineManager.cloud_quickmatch("1v1")


func _physics_process(delta: float) -> void:
	_elapsed += delta

	if _role == "client" and _ws_ok and _joined_code == "" and _stage == 0:
		_room_poll_t += delta
		if _room_poll_t >= 0.35:
			_room_poll_t = 0.0
			OnlineManager.cloud_refresh_rooms()

	if _role == "client" and _client_serve_delay > 0.0:
		_client_serve_delay -= delta
		if _client_serve_delay <= 0.0 and _syn != null and not _client_serve_sent:
			_client_serve_sent = true
			_syn.aim_pos = Vector2(2.6, 2.2) # Tricky short-drop aim on Team 1 -> MUST land legal ACE inside Team 0 box!
			_syn.pending_bits |= InputFrame.ACTION_DROP
			print("[CLOUD-E2E-CLIENT] Fired Team 1 Online DROP Serve over WebSocket!")

	if _role == "host":
		if _roster2_ok and _chat_ok and _stage == 0:
			_stage = 1
			OnlineManager.host_start_match()
		if _match != null and _p1_tracked and _match._players.size() >= 2:
			if _match._players[1].global_position.distance_to(_p1_start) > 0.25:
				_host_rx_input_ok = true
			# Wait for Host Team 0 serve ACE to land cleanly -> then rotate serve to Team 1 (Client) to test real Client Serve!
			if _stage == 1 and _match.rules != null and _match.rules.scores[0] >= 1 and _match.rules.last_point_reason == "ACE +1":
				_t0_serve_ace_ok = true
				_stage = 2
				print("[CLOUD-E2E-HOST] Team 0 Serve ACE verified! Rotating serve to Team 1 (Client) to test Online Client Serve...")
				_match.rules.serving_team = 1
				_match.rules.start_serve()
				_match._setup_serve_positions()
				OnlineManager.broadcast_event_serve_reset({
					"srv_team": _match.rules.serving_team,
					"srv_role": _match.rules.serving_role,
					"scores": [_match.rules.scores[0], _match.rules.scores[1]],
					"sets": [_match.rules.sets[0], _match.rules.sets[1]],
					"cur_set": _match.rules.current_set,
				})
			# Verify Client (Team 1) Online Serve landed strictly IN-BOUNDS as ACE +1 (ZERO serve fault!)
			if _stage == 2 and _match.rules != null and _match.rules.scores[1] >= 1:
				if _match.rules.last_point_reason == "ACE +1" and _match.rules.last_point_winner == 1:
					_t1_client_serve_ace_ok = true
					_stage = 3
					print("[CLOUD-E2E-HOST] TEAM 1 ONLINE CLIENT SERVE LANDED 100%% LEGAL ACE! Now verifying Skill & Emote...")
					OnlineManager.send_quick_emote("🔥 ĐỈNH CAO!")
					OnlineManager.broadcast_event_skill_triggered(0, &"imperial_phoenix", Vector2(-1.2, -4.0), true)
				else:
					printerr("[CLOUD-E2E-HOST] TEAM 1 CLIENT SERVE FAULTED! winner=%d reason=%s" % [_match.rules.last_point_winner, _match.rules.last_point_reason])
					_clean_quit(1)
					return
			if _stage == 3 and _elapsed > 6.5:
				_stage = 4
				OnlineManager.host_return_to_lobby()

		if _ws_ok and _code_ok and _roster2_ok and _chat_ok and _launch1_ok and _t0_serve_ace_ok and _t1_client_serve_ace_ok and _emote_ok and _host_rx_input_ok and _return_lobby_ok and _quickmatch_ok:
			print("[CLOUD-E2E-HOST] ALL GLOBAL CLOUD WS (PC HOST + T0/T1 LEGAL SERVES + 60Hz RELAY + SKILL + REMATCH + QUICKMATCH) PASSED!")
			_clean_quit(0)
			return
	else:
		if _ws_ok and _code_ok and _roster2_ok and _chat_ok and _launch1_ok and _snap_ok and _struck_ok and _t1_client_serve_ace_ok and _skill_ok and _emote_ok and _return_lobby_ok and _quickmatch_ok:
			print("[CLOUD-E2E-CLIENT] ALL GLOBAL CLOUD WS (MOBILE CLIENT + T1 ONLINE SERVE ACE + 60Hz RELAY + SKILL + REMATCH + QUICKMATCH) PASSED!")
			_clean_quit(0)
			return

	if _elapsed > 18.0:
		printerr("[CLOUD-E2E-%s] TIMEOUT! ws=%s code=%s r2=%s chat=%s l1=%s snap=%s strk=%s t0s=%s t1s=%s sk=%s em=%s rx=%s ret=%s qm=%s" % [
			_role.to_upper(), _ws_ok, _code_ok, _roster2_ok, _chat_ok, _launch1_ok, _snap_ok, _struck_ok, _t0_serve_ace_ok, _t1_client_serve_ace_ok, _skill_ok, _emote_ok, _host_rx_input_ok, _return_lobby_ok, _quickmatch_ok
		])
		_clean_quit(1)


func _clean_quit(code: int) -> void:
	OnlineManager.disconnect_all(true)
	if _match != null:
		_match.queue_free()
		_match = null
	get_tree().quit(code)

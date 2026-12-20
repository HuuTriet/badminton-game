extends SceneTree

# Authoritative 60Hz ENet UDP Dedicated Match Server (standalone minimal Docker image, port 7778)
var _peer := ENetMultiplayerPeer.new()
var _lan_beacon := PacketPeerUDP.new()
var _port: int = 7778
var _tick: int = 0
var _beacon_accum: float = 0.0
var _connected_peers: Array[int] = []


func _initialize() -> void:
	var env_port := OS.get_environment("BADMINTON_SERVER_PORT")
	if env_port != "":
		_port = int(env_port)
	var err := _peer.create_server(_port, 64)
	if err != OK:
		printerr("[BadmintonServer] Failed to bind UDP port %d (err=%d)" % [_port, err])
		quit(1)
		return
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	_lan_beacon.set_broadcast_enabled(true)
	print("[BadmintonServer] Listening on ENet UDP :%d (60 Hz authoritative server + LAN beacon)" % _port)


func _on_peer_connected(id: int) -> void:
	if not _connected_peers.has(id):
		_connected_peers.append(id)
	print("[BadmintonServer] Peer connected: %d (active=%d)" % [id, _connected_peers.size()])


func _on_peer_disconnected(id: int) -> void:
	_connected_peers.erase(id)
	print("[BadmintonServer] Peer disconnected: %d (active=%d)" % [id, _connected_peers.size()])


func _process(delta: float) -> bool:
	_peer.poll()
	_tick += 1
	_beacon_accum += delta
	if _beacon_accum >= 1.2:
		_beacon_accum = 0.0
		var pkt := JSON.stringify({
			"magic": "BADMINTON_PRO_ROOM_V1",
			"room_name": "Dedicated Pro Server",
			"host_name": "Server",
			"mode_id": "1v1",
			"court_id": "cyber_dome",
			"match_points": 11,
			"players": _connected_peers.size(),
			"max_players": 2,
			"port": _port,
		}).to_utf8_buffer()
		_lan_beacon.set_dest_address("255.255.255.255", 7779)
		_lan_beacon.put_packet(pkt)
	return false

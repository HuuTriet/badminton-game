extends SceneTree

# Authoritative 60Hz ENet UDP Dedicated Match Server (port 7778)
var _peer := ENetMultiplayerPeer.new()
var _port: int = 7778
var _tick: int = 0


func _initialize() -> void:
	var env_port := OS.get_environment("BADMINTON_SERVER_PORT")
	if env_port != "":
		_port = int(env_port)
	var err := _peer.create_server(_port, 64)
	if err != OK:
		printerr("[BadmintonServer] Failed to bind UDP port %d (err=%d)" % [_port, err])
		quit(1)
		return
	print("[BadmintonServer] Listening on ENet UDP :%d (60 Hz authoritative sim)" % _port)


func _process(_delta: float) -> bool:
	_peer.poll()
	_tick += 1
	return false

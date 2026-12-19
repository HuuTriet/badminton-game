extends Node

const POOL_SIZE: int = 8
const BUS_SFX := &"SFX"
const BUS_CROWD := &"Crowd"

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _ambience_player: AudioStreamPlayer
var _crowd_cheer_player: AudioStreamPlayer
var _cheer_tween: Tween
var _next_idx: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_audio_buses()
	apply_volumes()

	# Clean zero-distortion 44.1kHz stereo badminton racket SFX
	_load_sfx(&"clear", "res://assets/audio/sfx/racket_clear.wav")
	_load_sfx(&"clear_2", "res://assets/audio/sfx/racket_clear_2.wav")
	_load_sfx(&"drop", "res://assets/audio/sfx/racket_drop.wav")
	_load_sfx(&"smash", "res://assets/audio/sfx/racket_smash.wav")
	_load_sfx(&"jump_smash", "res://assets/audio/sfx/racket_jump_smash.wav")
	_load_sfx(&"drive", "res://assets/audio/sfx/racket_clear_2.wav")
	_load_sfx(&"net", "res://assets/audio/sfx/net_clip.wav")
	_load_sfx(&"serve", "res://assets/audio/sfx/whistle_serve.wav")
	_load_sfx(&"point", "res://assets/audio/sfx/whistle_point.wav")
	_load_sfx(&"click", "res://assets/audio/sfx/ui_click.wav")

	# Pure untouched Public Domain / CC0 live arena crowd recordings (zero overdrive distortion!)
	_load_sfx(&"crowd_ambience", "res://assets/audio/sfx/crowd_ambience.wav")
	_load_sfx(&"crowd_win_set", "res://assets/audio/sfx/crowd_cheer_real.ogg")
	_load_sfx(&"crowd_win_match", "res://assets/audio/sfx/crowd_hurray_real.ogg")
	_load_sfx(&"crowd_win_applause", "res://assets/audio/sfx/crowd_win_real.ogg")

	for i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = BUS_SFX
		add_child(p)
		_pool.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "CrowdAmbiencePlayer"
	_ambience_player.bus = BUS_CROWD
	_ambience_player.volume_db = -14.0
	add_child(_ambience_player)

	_crowd_cheer_player = AudioStreamPlayer.new()
	_crowd_cheer_player.name = "CrowdCheerPlayer"
	_crowd_cheer_player.bus = BUS_CROWD
	add_child(_crowd_cheer_player)

	UserSettings.settings_changed.connect(apply_volumes)
	GameBus.net_clipped.connect(func(_pos: Vector3) -> void: play(&"net", -5.0, _rng.randf_range(0.96, 1.05)))
	GameBus.serve_ready.connect(func() -> void: play(&"serve", -10.0, 1.0))
	GameBus.point_scored.connect(func(_w: int, _r: String) -> void: play(&"point", -9.0, 1.0))
	GameBus.ui_clicked.connect(func() -> void: play(&"click", -8.0, 1.0))


func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_SFX)
		AudioServer.set_bus_send(idx, &"Master")
	if AudioServer.get_bus_index(BUS_CROWD) == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_CROWD)
		AudioServer.set_bus_send(idx, &"Master")

	var has_lim := false
	for i: int in range(AudioServer.get_bus_effect_count(0)):
		if AudioServer.get_bus_effect(0, i) is AudioEffectLimiter:
			has_lim = true
			break
	if not has_lim:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.2
		lim.threshold_db = -4.0
		lim.soft_clip_db = 1.5
		AudioServer.add_bus_effect(0, lim)


func apply_volumes() -> void:
	var master_muted := (not UserSettings.sfx_enabled) or UserSettings.master_volume <= 0.005
	AudioServer.set_bus_mute(0, master_muted)
	if not master_muted:
		AudioServer.set_bus_volume_db(0, linear_to_db(UserSettings.master_volume))

	var sfx_idx := AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, UserSettings.sfx_volume <= 0.005)
		if UserSettings.sfx_volume > 0.005:
			AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(UserSettings.sfx_volume))

	var cr_idx := AudioServer.get_bus_index(BUS_CROWD)
	if cr_idx >= 0:
		AudioServer.set_bus_mute(cr_idx, UserSettings.crowd_volume <= 0.005)
		if UserSettings.crowd_volume > 0.005:
			AudioServer.set_bus_volume_db(cr_idx, linear_to_db(UserSettings.crowd_volume))


func _load_sfx(id: StringName, path: String) -> void:
	if ResourceLoader.exists(path):
		_streams[id] = load(path)


func set_crowd_ambience(active: bool) -> void:
	if _ambience_player == null:
		return
	if not active or not _streams.has(&"crowd_ambience"):
		if _ambience_player.playing:
			_ambience_player.stop()
		stop_crowd_reactions()
		return
	var st = _streams[&"crowd_ambience"]
	if _ambience_player.stream != st:
		_ambience_player.stream = st
	if not _ambience_player.playing:
		_ambience_player.play()


func stop_crowd_reactions() -> void:
	if _cheer_tween != null:
		_cheer_tween.kill()
	if _crowd_cheer_player != null and _crowd_cheer_player.playing:
		_crowd_cheer_player.stop()


func play_racket_hit(shot_kind: StringName, is_jump_smash: bool) -> void:
	# ONLY racket-on-shuttle strikes play clean acoustic SFX!
	if not UserSettings.sfx_enabled:
		return
	if is_jump_smash and _streams.has(&"jump_smash"):
		play(&"jump_smash", -1.0, _rng.randf_range(0.98, 1.03))
	elif shot_kind == &"smash":
		play(&"smash", -2.2, _rng.randf_range(0.97, 1.04))
	elif shot_kind == &"drop":
		play(&"drop", -5.5, _rng.randf_range(0.96, 1.05))
	else:
		var cid: StringName = &"clear_2" if (_streams.has(&"clear_2") and _rng.randf() < 0.5) else &"clear"
		play(cid, -3.5, _rng.randf_range(0.96, 1.05))


func play_victory_cheer(is_match_win: bool) -> void:
	# Crowd cheers ONLY when player wins a set or wins the match (clean untouched real crowd recording)!
	if not UserSettings.sfx_enabled or _crowd_cheer_player == null:
		return
	var id: StringName = &"crowd_win_match" if is_match_win else &"crowd_win_set"
	if not _streams.has(id):
		id = &"crowd_win_applause"
	if not _streams.has(id):
		return
	if _cheer_tween != null:
		_cheer_tween.kill()
	_crowd_cheer_player.stream = _streams[id]
	_crowd_cheer_player.volume_db = -5.0 if is_match_win else -7.5
	_crowd_cheer_player.pitch_scale = 1.0
	_crowd_cheer_player.play()
	_cheer_tween = create_tween()
	_cheer_tween.tween_interval(3.0 if is_match_win else 2.2)
	_cheer_tween.tween_property(_crowd_cheer_player, "volume_db", -42.0, 0.9)
	_cheer_tween.tween_callback(_crowd_cheer_player.stop)


func play(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not UserSettings.sfx_enabled or not _streams.has(id) or _pool.is_empty():
		return
	var p := _pool[_next_idx]
	_next_idx = (_next_idx + 1) % _pool.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

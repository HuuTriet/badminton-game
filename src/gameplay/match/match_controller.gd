class_name MatchController
extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://src/gameplay/player/player_unit.tscn")

@export var initial_mode_id: StringName = &"1v1"
@export var practice_mode: bool = false

@onready var court: CourtArena = $CourtArena
@onready var camera_rig: MatchCameraRig = $MatchCameraRig
@onready var shuttle: Shuttlecock = $Shuttlecock
@onready var players_root: Node3D = $Players
@onready var hud: MatchHUD = $MatchHUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight

var physics_tuning: BadmintonPhysics
var mode: MatchModeData
var rules: MatchRules
var session: MatchSession
var court_cfg: Dictionary = {}
var racket_cfg: Dictionary = {}

var _players: Array[PlayerUnit] = []
var _team_players: Array = [[], []]
var _home_positions: Dictionary = {}
var _providers: Dictionary = {}
var _human_player: PlayerUnit
var _pc_provider: PCInputProvider
var _mobile_provider: MobileInputProvider
var _hitstop_timer: float = 0.0
var _slowmo_real_timer: float = 0.0
var _slowmo_target_scale: float = 1.0
var _match_recorded: bool = false
var _practice_feed_timer: float = 0.0
var _rally_hits: int = 0


func _ready() -> void:
	physics_tuning = CatalogDB.physics
	session = LocalMatchSession.new()

	racket_cfg = CatalogDB.get_racket(ProfileStore.get_equipped_racket_id())
	shuttle.configure(physics_tuning, racket_cfg)
	shuttle.grounded.connect(_on_shuttle_grounded)
	shuttle.net_clipped.connect(func(pos: Vector3) -> void:
		ImpactVFX.spawn(self, pos, Color(0.96, 0.98, 1.0), false)
		GameBus.net_clipped.emit(pos)
	)

	hud.reset_pressed.connect(_on_reset_pressed)
	hud.menu_pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		AudioManager.set_crowd_ambience(false)
		GameBus.ui_clicked.emit()
		GameBus.request_return_to_title.emit()
	)
	hud.clear_shot.connect(func(ax: float, man: bool) -> void:
		if _mobile_provider != null:
			_mobile_provider.trigger_clear(ax, man)
	)
	hud.drop_shot.connect(func(ax: float, man: bool) -> void:
		if _mobile_provider != null:
			_mobile_provider.trigger_drop(ax, man)
	)
	hud.smash_shot.connect(func(ax: float, man: bool) -> void:
		if _mobile_provider != null:
			_mobile_provider.trigger_smash(ax, man)
	)

	start_match(initial_mode_id, practice_mode)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioManager.set_crowd_ambience(false)


func start_match(mode_id: StringName, is_practice: bool = false) -> void:
	Engine.time_scale = 1.0
	_slowmo_real_timer = 0.0
	_rally_hits = 0
	practice_mode = is_practice
	mode = CatalogDB.build_mode_data(&"1v1" if practice_mode else mode_id)
	court_cfg = CatalogDB.get_court(ProfileStore.get_equipped_court_id())
	racket_cfg = CatalogDB.get_racket(ProfileStore.get_equipped_racket_id())
	shuttle.apply_trail_color(racket_cfg)

	rules = MatchRules.new(mode, physics_tuning)
	session.reset()
	ProfileStore.reset_match_telemetry()
	_match_recorded = false
	_practice_feed_timer = 0.50

	_apply_lighting()
	court.rebuild(mode, court_cfg, physics_tuning)
	_spawn_teams()
	AudioManager.set_crowd_ambience(true)

	if practice_mode:
		_setup_practice()
		hud.set_practice_mode(true)
	else:
		_setup_serve_positions()
		hud.set_practice_mode(false)
		hud.update_scoreboard(rules)
	GameBus.serve_ready.emit()


func _apply_lighting() -> void:
	var cid := str(court_cfg.get("id", "indoor_maple"))
	if world_env != null and world_env.environment != null:
		var sky_mat := world_env.environment.sky.sky_material as ProceduralSkyMaterial if world_env.environment.sky != null else null
		if sky_mat != null:
			if cid == "tokyo_night":
				sky_mat.sky_top_color = Color(0.05, 0.08, 0.18)
				sky_mat.sky_horizon_color = Color(0.14, 0.22, 0.42)
			elif cid == "sunset_beach":
				sky_mat.sky_top_color = Color(0.24, 0.62, 0.98)
				sky_mat.sky_horizon_color = Color(0.98, 0.80, 0.58)
			else:
				sky_mat.sky_top_color = Color(0.26, 0.58, 0.94)
				sky_mat.sky_horizon_color = Color(0.74, 0.88, 0.98)
		world_env.environment.ambient_light_energy = float(court_cfg.get("ambient_energy", 0.44))
	if sun_light != null:
		sun_light.light_energy = float(court_cfg.get("sun_energy", 0.86))


func _spawn_teams() -> void:
	for c in players_root.get_children():
		c.queue_free()
	_players.clear()
	_team_players = [[], []]
	_home_positions.clear()
	_providers.clear()
	_human_player = null
	_pc_provider = null
	_mobile_provider = null
	var active_human_provider: InputProvider
	if PlatformProfile.is_mobile():
		_mobile_provider = MobileInputProvider.new()
		active_human_provider = _mobile_provider
	else:
		_pc_provider = PCInputProvider.new()
		active_human_provider = _pc_provider

	var pool: Array[String] = ["blaze_red", "striker_blue", "phantom_black", "sakura_white"]
	pool.shuffle()
	var my_racket := CatalogDB.get_racket(ProfileStore.get_equipped_racket_id())
	var opp_racket := CatalogDB.get_racket("aero_swift" if ProfileStore.get_equipped_racket_id() == "solar_flame" else "solar_flame")

	var teams_to_spawn: Array[int] = [0]
	if not practice_mode:
		teams_to_spawn.append(1)

	var next_id: int = 0
	for team: int in teams_to_spawn:
		var spawns: Array[Vector3] = mode.get_spawn_positions(team)
		for idx: int in range(spawns.size()):
			var u := PLAYER_SCENE.instantiate() as PlayerUnit
			var human := (team == 0 and idx == 0)
			var oid: String = pool[next_id % pool.size()]
			var rk := my_racket if team == 0 else opp_racket
			u.name = "Player_%d_T%d" % [next_id, team]
			players_root.add_child(u)
			u.setup(next_id, team, idx, human, physics_tuning, CatalogDB.get_outfit(oid), rk)
			u.shuttle_struck.connect(_on_player_struck_shuttle)
			u.slowmo_requested.connect(_on_slowmo_requested)
			u.jump_smash_launched.connect(_on_jump_smash_launched)
			u.jumped.connect(_on_player_jumped)
			u.landed.connect(_on_player_landed)
			u.swing_whiffed.connect(_on_swing_whiffed)
			_players.append(u)
			_team_players[team].append(u)
			_home_positions[next_id] = spawns[idx]
			if human:
				_human_player = u
				_providers[next_id] = active_human_provider
			else:
				_providers[next_id] = BotInputProvider.new()
			next_id += 1


func _setup_practice() -> void:
	if _human_player != null:
		_human_player.reset_to(Vector3(0.0, 0.0, 3.6))
	rules.phase = MatchRules.Phase.RALLY
	rules.is_serve_flight = false
	court.set_serve_box_highlight(false)
	shuttle.hold_at(Vector3(0.0, 1.8, -3.5))
	_practice_feed_timer = 0.55


func _feed_practice_shuttle() -> void:
	if _human_player == null:
		return
	var origin := Vector3(randf_range(-1.8, 1.8), 2.0, -4.6)
	var target := Vector3(clampf(_human_player.global_position.x + randf_range(-1.2, 1.2), -2.2, 2.2), 0.25, randf_range(2.2, 4.8))
	shuttle.global_position = origin
	var v := ShuttleSolver.solve_shot_velocity(origin, target, 1.30, physics_tuning)
	shuttle.launch(v, &"clear", 1.0)
	rules.phase = MatchRules.Phase.RALLY
	rules.is_serve_flight = false
	rules.last_hitter_team = 1
	ImpactVFX.spawn(self, origin, Color(0.28, 0.92, 1.0), false)


func _setup_serve_positions() -> void:
	Engine.time_scale = 1.0
	_slowmo_real_timer = 0.0
	_rally_hits = 0
	camera_rig.set_smash_focus(false, Vector3.ZERO)
	for p: PlayerUnit in _players:
		p.reset_to(rules.get_player_serve_position(p.team, p.role_index))

	# Highlight exact official BWF diagonal service box on floor during SERVE!
	var box := rules.get_valid_serve_box()
	court.set_serve_box_highlight(rules.serving_team == 0, box)

	var srv := _get_server()
	if srv != null:
		var fz := -1.0 if srv.team == 0 else 1.0
		shuttle.hold_at(srv.global_position + Vector3(-0.22 * (1.0 if srv.team == 0 else -1.0), 0.96, fz * 0.44))


func _get_server() -> PlayerUnit:
	var roster: Array = _team_players[rules.serving_team]
	if roster.is_empty():
		return null
	var r_idx := clampi(rules.serving_role, 0, roster.size() - 1)
	return roster[r_idx] as PlayerUnit


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_R:
					if not hud.is_settings_open():
						_on_reset_pressed()
					return
				KEY_ESCAPE:
					if hud.is_settings_open():
						hud.close_settings()
						return
					Engine.time_scale = 1.0
					AudioManager.set_crowd_ambience(false)
					GameBus.request_return_to_title.emit()
					return
	if _pc_provider != null and not hud.is_settings_open():
		_pc_provider.handle_desktop_event(event)


func _on_slowmo_requested(scale: float, real_duration: float, zoom_punch: float) -> void:
	_slowmo_target_scale = clampf(scale, 0.20, 1.0)
	_slowmo_real_timer = maxf(_slowmo_real_timer, real_duration)
	Engine.time_scale = _slowmo_target_scale
	if zoom_punch > 0.0:
		camera_rig.add_shake(0.04, zoom_punch)


func _on_jump_smash_launched(player: PlayerUnit, ground_pos: Vector3) -> void:
	SwingVFX.spawn_jump_takeoff(self, ground_pos, Color(1.0, 0.68, 0.16))
	AudioManager.play(&"drop", -4.0, 1.38)
	if player.is_human:
		camera_rig.set_smash_focus(true, ground_pos + Vector3(0.0, 1.85, 0.0))


func _on_player_jumped(player: PlayerUnit, ground_pos: Vector3, smash_window: bool) -> void:
	var ring_col := Color(1.0, 0.68, 0.16) if smash_window else Color(0.86, 0.94, 1.0)
	SwingVFX.spawn_jump_takeoff(self, ground_pos, ring_col)
	AudioManager.play(&"drop", -5.0, 1.42 if smash_window else 1.25)
	if player.is_human and smash_window:
		camera_rig.set_smash_focus(true, ground_pos + Vector3(0.0, 1.85, 0.0))


func _on_player_landed(player: PlayerUnit) -> void:
	if player.is_human:
		_slowmo_real_timer = 0.0
		Engine.time_scale = 1.0
		camera_rig.set_smash_focus(false, Vector3.ZERO)


func _on_swing_whiffed(player: PlayerUnit) -> void:
	if player.is_human:
		camera_rig.set_smash_focus(false, Vector3.ZERO)
	# Subtle air-whoosh arc when swinging out of reach (honest feedback!)
	var arc_pos := player.global_position + Vector3(0.0, 1.05, 0.0)
	SwingVFX.spawn_racket_arc(self, arc_pos, 0.0 if player.team == 0 else PI, Color(0.82, 0.90, 0.98), false, player.is_swing_backhand())
	AudioManager.play(&"drop", -8.0, 0.72)


func _physics_process(delta: float) -> void:
	# Unscaled real-time slow-motion recovery so Engine.time_scale always snaps cleanly back to 1.0!
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	if _slowmo_real_timer > 0.0:
		_slowmo_real_timer -= real_dt
		if _slowmo_real_timer <= 0.0:
			Engine.time_scale = 1.0
			camera_rig.set_smash_focus(false, Vector3.ZERO)
	elif Engine.time_scale < 0.99:
		Engine.time_scale = lerpf(Engine.time_scale, 1.0, 1.0 - exp(-18.0 * real_dt))
		if Engine.time_scale > 0.98:
			Engine.time_scale = 1.0

	if hud != null and hud.is_settings_open():
		return

	var ppos := _human_player.global_position if _human_player != null else Vector3(0.0, 0.0, 3.5)

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - real_dt)
		camera_rig.update_rig(real_dt, shuttle.global_position, ppos)
		court.step_crowd(real_dt, shuttle.global_position, _rally_hits)
		return

	if practice_mode and not shuttle.active_in_flight:
		_practice_feed_timer -= delta
		if _practice_feed_timer <= 0.0:
			_feed_practice_shuttle()

	if not practice_mode and (rules.phase == MatchRules.Phase.POINT_SCORED or rules.phase == MatchRules.Phase.SET_OVER or rules.phase == MatchRules.Phase.MATCH_OVER):
		rules.phase_timer -= delta
		for p: PlayerUnit in _players:
			p.step_settle(delta)
		shuttle.step_physics(delta, mode, rules)
		camera_rig.update_rig(real_dt, shuttle.global_position, ppos)
		court.step_crowd(real_dt, shuttle.global_position, _rally_hits)
		if rules.phase_timer <= 0.0:
			if rules.phase == MatchRules.Phase.MATCH_OVER:
				_match_recorded = false
				rules.reset_match(mode)
			elif rules.phase == MatchRules.Phase.SET_OVER:
				rules.start_next_set()
			else:
				rules.start_serve()
			GameBus.serve_ready.emit()
			_setup_serve_positions()
			hud.update_scoreboard(rules)
		return

	var tick := session.advance_tick()
	var srv := _get_server()

	for p: PlayerUnit in _players:
		var prov: InputProvider = _providers[p.player_id]
		var ctx := {
			"tick": tick,
			"player": p,
			"teammates": _typed_team(p.team),
			"shuttle": shuttle,
			"mode": mode,
			"rules": rules,
			"home_pos": _home_positions[p.player_id],
			"is_server": (not practice_mode) and p == srv,
			"hud": hud,
			"camera_rig": camera_rig,
			"viewport": get_viewport(),
		}
		var inp := prov.sample(delta, ctx)
		if p.is_human:
			session.submit_local_input(p.player_id, inp)
		p.step_simulation(delta, inp, shuttle, mode, rules, (not practice_mode) and p == srv)

	shuttle.step_physics(delta, mode, rules)
	camera_rig.update_rig(real_dt, shuttle.global_position, ppos)
	court.step_crowd(real_dt, shuttle.global_position, _rally_hits)


func _typed_team(team: int) -> Array[PlayerUnit]:
	var list: Array[PlayerUnit] = []
	for p in _team_players[team]:
		list.append(p as PlayerUnit)
	return list


func _on_player_struck_shuttle(player: PlayerUnit, contact_pos: Vector3, new_vel: Vector3, shot_kind: StringName, drag_sc: float, is_jump_smash: bool) -> void:
	# Snap out of jump/windup slow-mo right on impact for explosive speed-contrast shock!
	if player.is_human:
		_slowmo_real_timer = 0.0
		Engine.time_scale = 1.0
		camera_rig.set_smash_focus(false, Vector3.ZERO)

	var is_heavy := shot_kind == &"smash"
	var fx_col := Color(1.0, 0.58, 0.12) if is_jump_smash else (Color(1.0, 0.80, 0.20) if is_heavy else (Color(0.20, 0.94, 0.72) if shot_kind == &"drop" else Color(0.94, 0.98, 1.0)))

	# Dual-layer curved racket slash crescent + sonic shockwaves + hit flash + spark needles!
	var arc_origin := player.global_position + Vector3(0.0, 1.18 if is_jump_smash else 1.04, 0.0)
	SwingVFX.spawn_racket_arc(self, arc_origin, 0.0 if player.team == 0 else PI, fx_col, is_heavy, player.is_swing_backhand())
	SwingVFX.spawn_contact(self, contact_pos, new_vel, fx_col, is_heavy, is_jump_smash)

	if practice_mode:
		shuttle.launch(new_vel, shot_kind, drag_sc)
	elif rules.phase == MatchRules.Phase.SERVE:
		rules.on_serve_launched(player.team)
		shuttle.launch(new_vel, shot_kind, drag_sc)
	else:
		rules.on_shuttle_hit(player.team)
		court.set_serve_box_highlight(false)
		shuttle.launch(new_vel, shot_kind, drag_sc)

	GameBus.shuttle_hit.emit(shot_kind, contact_pos, player.is_human)
	AudioManager.play_racket_hit(shot_kind, is_jump_smash)
	_rally_hits += 1

	if is_heavy:
		_hitstop_timer = 0.042 if is_jump_smash else 0.028
		camera_rig.add_shake(0.32 if is_jump_smash else 0.18, 0.72 if is_jump_smash else 0.28)
		court.trigger_smash_hype()
		if is_jump_smash:
			hud.flash_impact(Color(1.0, 0.88, 0.42), 0.18, 0.14)
	if player.is_human:
		ProfileStore.record_shot(shot_kind)
		if is_heavy and UserSettings.haptics_enabled:
			Input.vibrate_handheld(34 if is_jump_smash else 18)


func _on_shuttle_grounded(ground_pos: Vector3) -> void:
	# Ground visual only — ZERO extra sound when shuttle touches the floor!
	court.set_serve_box_highlight(false)
	if shuttle.last_shot_kind == &"smash":
		SwingVFX.spawn_floor_slam(self, ground_pos, Color(1.0, 0.48, 0.12))
	else:
		ImpactVFX.spawn(self, ground_pos + Vector3(0.0, 0.08, 0.0), Color(1.0, 0.92, 0.72), false)
	if practice_mode:
		_practice_feed_timer = 0.85
		return

	if rules.phase == MatchRules.Phase.SERVE:
		_setup_serve_positions()
		return

	rules.on_shuttle_grounded(ground_pos)
	hud.update_scoreboard(rules)
	GameBus.point_scored.emit(rules.last_point_winner, rules.last_point_reason)

	var col := UIPalette.ACCENT_MINT if rules.last_point_winner == 0 else UIPalette.ACCENT_CORAL
	if rules.phase == MatchRules.Phase.MATCH_OVER:
		if rules.last_point_winner == 0:
			court.trigger_point_cheer(0, true)
			AudioManager.play_victory_cheer(true)
		if not _match_recorded:
			_match_recorded = true
			ProfileStore.record_match_result(String(mode.mode_id), str(court_cfg.get("id", "indoor_maple")), rules.scores[0], rules.scores[1], rules.last_point_winner == 0)
		hud.flash_toast("CHIẾN THẮNG!" if rules.last_point_winner == 0 else "THUA CUỘC", 2.8, col)
	elif rules.phase == MatchRules.Phase.SET_OVER:
		if rules.last_point_winner == 0:
			court.trigger_point_cheer(0, false)
			AudioManager.play_victory_cheer(false)
		var set_msg := ("THẮNG SET %d!" if rules.last_point_winner == 0 else "THUA SET %d") % rules.current_set
		hud.flash_toast(set_msg, 1.8, col)
	else:
		hud.flash_toast(rules.last_point_reason, 0.95, col)


func _on_reset_pressed() -> void:
	GameBus.ui_clicked.emit()
	if practice_mode:
		_setup_practice()
		return
	rules.start_serve()
	_setup_serve_positions()
	hud.update_scoreboard(rules)

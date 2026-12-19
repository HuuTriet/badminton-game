extends SceneTree

# Headless verification suite for Badminton PC/Mobile + Full Official BWF Singles & Doubles Rules
var _failures: int = 0


func _initialize() -> void:
	var physics := load("res://data/tuning/default_physics.tres") as BadmintonPhysics
	_assert(physics != null, "default_physics.tres loaded")

	for p: String in [
		"res://assets/models/characters/athlete_yuna.glb",
		"res://assets/models/characters/athlete_kai.glb",
		"res://assets/models/characters/athlete_hana.glb",
		"res://assets/models/characters/athlete_ren.glb",
		"res://assets/models/rackets/racket_pro.glb",
		"res://assets/models/shuttle/shuttlecock.glb",
		"res://assets/textures/preview_racket_solar.png",
		"res://assets/textures/court_badminton_green.png",
		"res://assets/audio/sfx/racket_clear.wav",
		"res://assets/audio/sfx/racket_clear_2.wav",
		"res://assets/audio/sfx/racket_drop.wav",
		"res://assets/audio/sfx/racket_smash.wav",
		"res://assets/audio/sfx/racket_jump_smash.wav",
		"res://assets/audio/sfx/crowd_ambience.wav",
		"res://assets/audio/sfx/crowd_cheer_real.ogg",
		"res://assets/audio/sfx/crowd_hurray_real.ogg",
		"res://assets/audio/sfx/crowd_win_real.ogg",
		"res://assets/shaders/chibi_toon.gdshader",
		"res://assets/shaders/crowd_chibi_toon.gdshader",
		"res://assets/shaders/ink_outline.gdshader",
	]:
		_assert(ResourceLoader.exists(p), "Asset exists: %s" % p)

	# 1. 3D Behind-Court ShuttleSolver drag accuracy test
	var singles := MatchModeData.new()
	singles.mode_id = &"1v1"
	singles.players_per_team = 1
	var start := Vector3(-1.2, 1.8, 4.2)
	var target := Vector3(1.8, 0.16, -5.4)
	var v_clear := ShuttleSolver.solve_shot_velocity(start, target, 1.22, physics, 1.0)
	var pred := ShuttleSolver.predict_landing(start, v_clear, singles, physics, 1.0)
	var err := Vector2(pred["pos"].x - target.x, pred["pos"].z - target.z).length()
	_assert(err < 0.28 and bool(pred["in_bounds"]), "ShuttleSolver 3D drag accuracy < 0.28m (got %.3fm)" % err)

	# 2. Official BWF SINGLES (1v1) Rules Tests
	var r1 := MatchRules.new(singles, physics)
	# Even score (0-0): Team 0 serves from Right (+X) into diagonal box X in [-2.59..0], Z in [-6.70..-1.98]
	r1.on_serve_launched(0)
	r1.on_shuttle_grounded(Vector3(-1.2, 0.0, -6.30)) # Deep inside singles serve box -> ACE!
	_assert(r1.scores[0] == 1 and r1.last_point_reason == "ACE +1", "BWF Singles deep diagonal serve (6.30m) is ACE")

	# Odd score (1-0): Team 0 serves from Left (-X) into diagonal box X in [0..+2.59]!
	r1.start_serve()
	r1.on_serve_launched(0)
	r1.on_shuttle_grounded(Vector3(-1.2, 0.0, -3.50)) # Wrong side box -> SAI Ô GIAO!
	_assert(r1.scores[1] == 1 and r1.last_point_reason == "SAI Ô GIAO", "BWF Singles wrong diagonal serve box is FAULT")

	# Short serve (< 1.98m) -> NGẮN!
	r1.start_serve()
	r1.on_serve_launched(1)
	r1.on_shuttle_grounded(Vector3(-1.1, 0.0, 1.35))
	_assert(r1.scores[0] == 2 and r1.last_point_reason == "NGẮN!", "BWF Short serve (<1.98m) is FAULT")

	# Singles Rally outer tramline (X = 4.05, outside SINGLES_HALF_WIDTH=3.70) -> OUT!
	r1.start_serve()
	r1.on_serve_launched(0)
	r1.on_shuttle_hit(1) # Serve returned -> full rally now
	r1.on_shuttle_hit(0)
	r1.on_shuttle_grounded(Vector3(4.05, 0.0, -4.0))
	_assert(r1.scores[1] == 2 and r1.last_point_reason == "OUT", "BWF Singles outer tramline (4.05m) is OUT")

	# 3. Official BWF DOUBLES (2v2) Rules Tests
	var doubles := MatchModeData.new()
	doubles.mode_id = &"2v2"
	doubles.players_per_team = 2
	var r2 := MatchRules.new(doubles, physics)
	# Even score (0-0): Doubles serve box is Wide (4.35m) & Short (5.94m)
	r2.on_serve_launched(0)
	r2.on_shuttle_grounded(Vector3(-4.05, 0.0, -4.50)) # Wide tramline inside 5.94m -> ACE!
	_assert(r2.scores[0] == 1 and r2.serving_team == 0 and r2.serving_role == 0, "BWF Doubles wide serve (4.05m) is IN")
	# Serving team won -> ONLY Team 0 swaps Left/Right courts; Team 1 stays [1, -1]!
	_assert(int(r2.court_side[0][0]) == -1 and int(r2.court_side[0][1]) == 1 and int(r2.court_side[1][0]) == 1, "BWF Doubles serving team swaps sides on score")

	# Doubles long serve beyond 5.94m -> OUT (ĐÔI)!
	r2.start_serve()
	r2.on_serve_launched(0)
	r2.on_shuttle_grounded(Vector3(1.2, 0.0, -6.30))
	_assert(r2.scores[1] == 1 and r2.last_point_reason == "OUT (ĐÔI)", "BWF Doubles serve past 5.94m is FAULT")
	# Service Over -> NEITHER team swaps; Team 1 score=1 (odd) -> Role 1 (already on Left -1) becomes server!
	_assert(r2.serving_team == 1 and r2.serving_role == 1 and int(r2.court_side[1][1]) == -1, "BWF Doubles service-over selects player already on odd/even box without swapping")

	# Doubles Rally outer tramline (X = 4.05) -> IN!
	r2.start_serve()
	r2.on_serve_launched(1)
	r2.on_shuttle_hit(0) # returned
	r2.on_shuttle_grounded(Vector3(4.05, 0.0, -6.40)) # Back-right outer corner in rally -> IN!
	_assert(r2.scores[0] == 2 and r2.last_point_reason == "+1", "BWF Doubles rally full width (4.05m) & length (6.40m) is IN")

	# 4. Official BWF Scoring: 20-20 Deuce, 29-29 Sudden Death Cap at 30, Best of 3 Sets!
	var r3 := MatchRules.new(singles, physics)
	r3.scores[0] = 20
	r3.scores[1] = 20
	r3.on_serve_launched(0)
	r3.on_shuttle_grounded(Vector3(-1.0, 0.0, -4.0)) # 21-20 -> still playing (deuce!)
	_assert(r3.phase == MatchRules.Phase.POINT_SCORED and r3.sets[0] == 0, "BWF 21-20 does NOT win set (must lead by 2)")
	r3.scores[0] = 29
	r3.scores[1] = 29
	r3.start_serve()
	r3.on_serve_launched(0)
	r3.on_shuttle_grounded(Vector3(1.0, 0.0, -4.0)) # 30-29 -> sudden death cap wins Set 1!
	_assert(r3.phase == MatchRules.Phase.SET_OVER and r3.sets[0] == 1, "BWF 30-29 sudden death cap wins Set 1")
	r3.start_next_set()
	r3.scores[0] = 20
	r3.scores[1] = 15
	r3.on_serve_launched(0)
	r3.on_shuttle_grounded(Vector3(-1.0, 0.0, -4.0)) # 21-15 -> wins Set 2 -> MATCH_OVER!
	_assert(r3.phase == MatchRules.Phase.MATCH_OVER and r3.sets[0] == 2, "BWF winning 2 sets wins Match (Best of 3)")

	# 5. InputFrame binary round-trip + Pure PC Space=JUMP ONLY + Mobile Swipe-Aim
	var src := InputFrame.new()
	src.tick = 99
	src.move_xz = Vector2(-0.6, 0.8)
	src.aim_world = Vector2(2.1, -4.8)
	src.has_aim = true
	src.action_bits = InputFrame.ACTION_SMASH | InputFrame.ACTION_DROP | InputFrame.ACTION_JUMP
	var dst := InputFrame.from_bytes(src.to_bytes())
	_assert(dst.tick == 99 and dst.move_xz.is_equal_approx(src.move_xz) and dst.aim_world.is_equal_approx(src.aim_world) and dst.has_aim and dst.action_bits == src.action_bits, "InputFrame round-trip")

	var pc_prov := PCInputProvider.new()
	var sp_ev := InputEventKey.new()
	sp_ev.keycode = KEY_SPACE
	sp_ev.pressed = true
	pc_prov.handle_desktop_event(sp_ev)
	var pc_frame := pc_prov.sample(0.016, {"tick": 1, "hud": null, "mode": singles, "viewport": null})
	_assert(pc_frame.has_action(InputFrame.ACTION_JUMP) and not pc_frame.has_action(InputFrame.ACTION_SMASH) and not pc_frame.has_action(InputFrame.ACTION_CLEAR), "PC Space triggers JUMP ONLY")

	var mob_prov := MobileInputProvider.new()
	mob_prov.trigger_smash(-0.8, true)
	var mob_frame := mob_prov.sample(0.016, {"tick": 1, "hud": null, "mode": singles, "viewport": null})
	_assert(mob_frame.has_action(InputFrame.ACTION_SMASH) and mob_frame.has_aim and mob_frame.aim_world.x < -1.5, "MobileInputProvider swipe-aim smash")

	if _failures == 0:
		print("[BadmintonSimTests] ALL BWF RULES & SIM TESTS PASSED")
		quit(0)
	else:
		printerr("[BadmintonSimTests] FAILED: %d" % _failures)
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("[FAIL] %s" % msg)

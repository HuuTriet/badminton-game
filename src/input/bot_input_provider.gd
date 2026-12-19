class_name BotInputProvider
extends InputProvider

# Clean 3D behind-court Badminton AI (1v1 & 2v2 Doubles)
var _serve_delay: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func sample(dt: float, ctx: Dictionary) -> InputFrame:
	var me: PlayerUnit = ctx["player"]
	var teammates: Array[PlayerUnit] = ctx["teammates"]
	var shuttle: Shuttlecock = ctx["shuttle"]
	var mode: MatchModeData = ctx["mode"]
	var rules: MatchRules = ctx["rules"]
	var home_pos: Vector3 = ctx["home_pos"]
	var is_server: bool = ctx["is_server"]

	var frame := InputFrame.new()
	frame.tick = int(ctx["tick"])

	if rules.phase == MatchRules.Phase.SERVE:
		if is_server:
			_serve_delay += dt
			if _serve_delay >= 0.70:
				_serve_delay = 0.0
				frame.action_bits |= InputFrame.ACTION_DROP if _rng.randf() < 0.45 else InputFrame.ACTION_CLEAR
		else:
			_move_to(frame, me.global_position, rules.get_player_serve_position(me.team, me.role_index), 0.24)
		return frame

	_serve_delay = 0.0
	if rules.phase != MatchRules.Phase.RALLY or not shuttle.active_in_flight:
		_move_to(frame, me.global_position, home_pos, 0.28)
		return frame

	var land := shuttle.predicted_landing
	var coming_to_me := (me.team == 0 and land.z > -0.1) or (me.team == 1 and land.z < 0.1)
	# Smart BWF leave: if serve/shot is clearly heading OUT or into wrong serve box, let it drop!
	if coming_to_me and not shuttle.predicted_in_bounds and not shuttle.is_serve_toss:
		if rules.is_serve_flight:
			_move_to(frame, me.global_position, home_pos, 0.30)
			return frame
		var rw := mode.get_rally_half_width()
		if absf(land.x) > rw + 0.35 or absf(land.z) > mode.court_half_length + 0.35:
			_move_to(frame, me.global_position, home_pos, 0.30)
			return frame

	# BWF Law 11.4: in Doubles, only the official diagonal receiver chases & returns the serve!
	if mode.is_doubles() and rules.is_serve_flight and me.team != rules.serving_team:
		if me.role_index != rules.receiving_role:
			_move_to(frame, me.global_position, home_pos, 0.32)
			return frame
	elif not coming_to_me or not _is_best_chaser(me, teammates, land):
		_move_to(frame, me.global_position, home_pos, 0.32)
		return frame

	var rally_w := mode.get_rally_half_width()
	var target := Vector3(
		clampf(land.x, -rally_w - 0.35, rally_w + 0.35),
		0.0,
		clampf(land.z, -mode.court_half_length - 0.35, mode.court_half_length + 0.35)
	)
	_move_to(frame, me.global_position, target, 0.20)

	var d_flat := Vector2(shuttle.global_position.x - me.global_position.x, shuttle.global_position.z - me.global_position.z).length()
	var dy := absf(shuttle.global_position.y - (me.global_position.y + 1.1))

	if d_flat <= 1.55 and dy <= 1.80 and me.hit_cooldown <= 0.0:
		var roll := _rng.randf()
		if shuttle.global_position.y >= 1.90 and roll < 0.42:
			frame.action_bits |= InputFrame.ACTION_SMASH
		elif absf(me.global_position.z) < 3.6 and roll < 0.72:
			frame.action_bits |= InputFrame.ACTION_DROP
		else:
			frame.action_bits |= InputFrame.ACTION_CLEAR

	return frame


func _is_best_chaser(me: PlayerUnit, teammates: Array[PlayerUnit], land: Vector3) -> bool:
	var best: PlayerUnit = null
	var best_d := INF
	for p: PlayerUnit in teammates:
		var d := Vector2(p.global_position.x - land.x, p.global_position.z - land.z).length()
		if p.is_human:
			d *= 0.80
		if d < best_d:
			best_d = d
			best = p
	return best == me


func _move_to(frame: InputFrame, from_p: Vector3, to_p: Vector3, dz: float) -> void:
	var delta := Vector2(to_p.x - from_p.x, to_p.z - from_p.z)
	if delta.length() > dz:
		frame.move_xz = delta.normalized()

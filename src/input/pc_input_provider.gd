class_name PCInputProvider
extends InputProvider

# Pure Desktop PC input provider (zero mobile/touch logic):
#   WASD / Arrows -> 8-way court movement
#   Mouse         -> 1:1 unshaken court raycast (sits dead under cursor on opponent's half-court, zero shake jitter!)
#   Space         -> Jump ONLY (never auto-swings!)
#   LMB / J       -> Clear on ground · JUMP SMASH when clicked in mid-air!
#   RMB / K       -> Drop on ground  · Jump Drop Slice when clicked in mid-air!

var _frame: InputFrame = InputFrame.new()
var _aim_world: Vector2 = Vector2(0.0, -4.0)
var _aim_target: Vector2 = Vector2(0.0, -4.0)


func handle_desktop_event(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_SPACE:
					_frame.action_bits |= InputFrame.ACTION_JUMP
				KEY_J:
					_frame.action_bits |= InputFrame.ACTION_CLEAR
				KEY_K:
					_frame.action_bits |= InputFrame.ACTION_DROP
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_frame.action_bits |= InputFrame.ACTION_CLEAR
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_frame.action_bits |= InputFrame.ACTION_DROP


func compute_mouse_aim_target(viewport: Viewport, camera_rig: MatchCameraRig, mode: MatchModeData, rules: MatchRules = null) -> Vector2:
	var max_w := mode.court_half_width * 0.96 if (rules != null and rules.phase == MatchRules.Phase.SERVE) else mode.get_rally_half_width() * 0.96
	if camera_rig != null:
		var hit := camera_rig.raycast_to_court_stable(viewport.get_mouse_position())
		if bool(hit.get("hit", false)):
			var p: Vector3 = hit["pos"]
			return Vector2(
				clampf(p.x, -max_w, max_w),
				clampf(p.z, -mode.court_half_length * 0.96, -0.95)
			)
	# Fallback normalized viewport mapping
	var vp_size := viewport.get_visible_rect().size
	if vp_size.x < 1.0 or vp_size.y < 1.0:
		return _aim_target
	var m := viewport.get_mouse_position()
	var nx := clampf(((m.x / vp_size.x) - 0.5) / 0.34, -1.0, 1.0)
	var ny := clampf(((m.y / vp_size.y) - 0.24) / 0.34, 0.0, 1.0)
	return Vector2(nx * max_w, lerpf(-mode.court_half_length * 0.95, -1.05, ny))


func sample(dt: float, ctx: Dictionary) -> InputFrame:
	var mode: MatchModeData = ctx["mode"]
	var viewport: Viewport = ctx["viewport"]
	var camera_rig: MatchCameraRig = ctx.get("camera_rig", null) as MatchCameraRig
	var rules: MatchRules = ctx.get("rules", null) as MatchRules

	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	var mv := kb.normalized() if kb.length_squared() > 0.01 else Vector2.ZERO

	if viewport != null and mode != null:
		_aim_target = compute_mouse_aim_target(viewport, camera_rig, mode, rules)

	var real_dt := dt / maxf(Engine.time_scale, 0.15)
	_aim_world = _aim_world.lerp(_aim_target, 1.0 - exp(-28.0 * real_dt))

	_frame.tick = int(ctx["tick"])
	_frame.move_xz = mv
	_frame.aim_world = _aim_world
	_frame.has_aim = true

	var snap := InputFrame.new()
	snap.tick = _frame.tick
	snap.move_xz = _frame.move_xz
	snap.aim_world = _frame.aim_world
	snap.has_aim = _frame.has_aim
	snap.action_bits = _frame.action_bits
	_frame.clear_edges()
	return snap

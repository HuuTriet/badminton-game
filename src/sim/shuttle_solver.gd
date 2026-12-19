class_name ShuttleSolver
extends RefCounted

# Exact 3D exponential aerodynamic drag solver for behind-the-back badminton!
# Court length runs along Z ([-6.7..+6.7], Net at Z=0), width along X ([-3.05..+3.05]).

static func solve_shot_velocity(
	start: Vector3,
	target: Vector3,
	flight_time: float,
	physics: BadmintonPhysics,
	drag_scale: float = 1.0
) -> Vector3:
	var t := maxf(flight_time, 0.22)
	var kh := maxf(0.05, physics.shuttle_drag_x * drag_scale)
	var ky := maxf(0.05, physics.shuttle_drag_y * drag_scale)
	var v_term := -physics.gravity / ky

	var eh := 1.0 - exp(-kh * t)
	var ey := 1.0 - exp(-ky * t)

	var vx := (target.x - start.x) * kh / maxf(eh, 0.001)
	var vz := (target.z - start.z) * kh / maxf(eh, 0.001)
	var vy := v_term + ((target.y - start.y - v_term * t) * ky) / maxf(ey, 0.001)
	return Vector3(vx, vy, vz)


static func predict_landing(
	pos: Vector3,
	vel: Vector3,
	mode: MatchModeData,
	physics: BadmintonPhysics,
	drag_scale: float = 1.0,
	rules: MatchRules = null
) -> Dictionary:
	var p := pos
	var v := vel
	var dt := 0.025
	var t := 0.0
	var kh := maxf(0.05, physics.shuttle_drag_x * drag_scale)
	var ky := maxf(0.05, physics.shuttle_drag_y * drag_scale)
	var v_term := -physics.gravity / ky
	var dh := exp(-kh * dt)
	var dy := exp(-ky * dt)
	var rally_w := mode.get_rally_half_width()

	for _step: int in range(140):
		v.x *= dh
		v.z *= dh
		v.y = v_term + (v.y - v_term) * dy
		var next_p := p + v * dt
		t += dt
		if next_p.y <= physics.shuttle_radius:
			var frac := clampf((p.y - physics.shuttle_radius) / maxf(0.001, p.y - next_p.y), 0.0, 1.0)
			var land := p.lerp(next_p, frac)
			land.y = 0.0
			var in_b: bool
			if rules != null:
				in_b = rules.is_landing_in_bounds(land)
			else:
				in_b = absf(land.x) <= rally_w + MatchRules.LINE_TOLERANCE and absf(land.z) <= mode.court_half_length + MatchRules.LINE_TOLERANCE
			return {"pos": land, "time": maxf(0.0, t - dt * (1.0 - frac)), "in_bounds": in_b}
		p = next_p

	var in_end: bool
	if rules != null:
		in_end = rules.is_landing_in_bounds(Vector3(p.x, 0.0, p.z))
	else:
		in_end = absf(p.x) <= rally_w + MatchRules.LINE_TOLERANCE and absf(p.z) <= mode.court_half_length + MatchRules.LINE_TOLERANCE
	return {"pos": Vector3(p.x, 0.0, p.z), "time": t, "in_bounds": in_end}

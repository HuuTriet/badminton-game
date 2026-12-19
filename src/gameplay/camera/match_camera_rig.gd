class_name MatchCameraRig
extends Node3D

# Wide Telephoto Broadcast 3D Badminton Camera + Unshaken Reference Camera for 1:1 pixel-accurate zero-jitter aiming!
@onready var camera: Camera3D = $Camera3D

const BASE_FOV: float = 39.0
const NEUTRAL_POS: Vector3 = Vector3(0.0, 7.80, 16.0)
const NEUTRAL_LOOK: Vector3 = Vector3(0.0, 0.45, -0.15)

var _aim_ref_cam: Camera3D
var _shake: float = 0.0
var _shake_time: float = 0.0
var _punch_zoom: float = 0.0
var _smash_focus_active: bool = false
var _smash_focus_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	camera.fov = BASE_FOV
	camera.current = true
	global_position = NEUTRAL_POS
	camera.look_at(NEUTRAL_LOOK, Vector3.UP)

	# Dedicated non-current unshaken/unzoomed reference camera so mouse raycasts stay 100% rock-steady!
	_aim_ref_cam = Camera3D.new()
	_aim_ref_cam.name = "AimRefCamera"
	_aim_ref_cam.fov = BASE_FOV
	_aim_ref_cam.current = false
	_aim_ref_cam.top_level = true
	add_child(_aim_ref_cam)
	_aim_ref_cam.global_position = NEUTRAL_POS
	_aim_ref_cam.look_at(NEUTRAL_LOOK, Vector3.UP)


func add_shake(amount: float, zoom_punch: float = 0.0) -> void:
	_shake = minf(0.45, _shake + amount)
	_punch_zoom = minf(1.8, _punch_zoom + zoom_punch)


func set_smash_focus(active: bool, focus_pos: Vector3) -> void:
	_smash_focus_active = active
	_smash_focus_pos = focus_pos


func raycast_to_court_stable(screen_pos: Vector2) -> Dictionary:
	# Uses the unshaken, unzoomed reference camera -> exact 1:1 cursor-to-court feel with ZERO shake jitter!
	var ref := _aim_ref_cam if _aim_ref_cam != null else camera
	if ref == null:
		return {"hit": false, "pos": Vector3.ZERO}
	var origin := ref.project_ray_origin(screen_pos)
	var dir := ref.project_ray_normal(screen_pos)
	if dir.y >= -0.02:
		# Mouse pointed near/above horizon: project cleanly onto back baseline!
		var t_back := (-6.6 - origin.z) / minf(dir.z, -0.05)
		var p_back := origin + dir * maxf(t_back, 1.0)
		return {"hit": true, "pos": Vector3(p_back.x, 0.0, -6.6)}
	var t := -origin.y / dir.y
	if t <= 0.0:
		return {"hit": false, "pos": Vector3.ZERO}
	return {"hit": true, "pos": origin + dir * t}


func update_rig(real_dt: float, shuttle_pos: Vector3, player_pos: Vector3) -> void:
	var dt := minf(real_dt, 0.05)
	_shake_time += dt
	_shake = maxf(0.0, _shake - dt * 2.8)
	var zoom_decay := 3.4 if _smash_focus_active else 7.2
	_punch_zoom = lerpf(_punch_zoom, 0.0, 1.0 - exp(-zoom_decay * dt))

	# Gentle tactical framing keeping 100% of near & far wide court comfortably inside frame!
	var track_x := clampf(player_pos.x * 0.16 + shuttle_pos.x * 0.10, -1.15, 1.15)
	var track_z_back := clampf((player_pos.z - 4.4) * 0.22, -0.25, 0.85)
	var base_pos := Vector3(track_x, NEUTRAL_POS.y, NEUTRAL_POS.z + track_z_back)
	var base_look := Vector3(track_x * 0.30, NEUTRAL_LOOK.y, NEUTRAL_LOOK.z + track_z_back * 0.30)

	# Keep unshaken reference camera synced smoothly to base_pos (zero shake, zero zoom punch!)
	if _aim_ref_cam != null:
		_aim_ref_cam.global_position = _aim_ref_cam.global_position.lerp(base_pos, 1.0 - exp(-7.2 * dt))
		_aim_ref_cam.look_at(base_look, Vector3.UP)

	var desired_pos := Vector3(base_pos.x, base_pos.y - _punch_zoom * 0.42, base_pos.z - _punch_zoom * 1.15)
	var desired_look := Vector3(base_look.x, base_look.y + clampf(shuttle_pos.y * 0.06, 0.0, 0.40), base_look.z)
	var desired_fov := BASE_FOV - _punch_zoom * 3.0

	if _smash_focus_active:
		var fx := clampf(_smash_focus_pos.x * 0.42, -1.9, 1.9)
		desired_pos = Vector3(fx, 6.45, 13.8)
		desired_look = Vector3(_smash_focus_pos.x * 0.45, clampf(_smash_focus_pos.y * 0.62, 1.0, 2.2), clampf(_smash_focus_pos.z - 2.0, -2.0, 3.0))
		desired_fov = 34.5

	var follow_k := 1.0 - exp((-9.5 if _smash_focus_active else -7.2) * dt)
	global_position = global_position.lerp(desired_pos, follow_k)
	camera.fov = lerpf(camera.fov, clampf(desired_fov, 33.0, 44.0), 1.0 - exp(-11.0 * dt))

	if _shake > 0.001:
		var amp := _shake * _shake * 0.36
		camera.position = Vector3(
			sin(_shake_time * 34.0) * amp,
			cos(_shake_time * 25.0) * amp * 0.85,
			0.0
		)
	else:
		camera.position = Vector3.ZERO
	camera.look_at(desired_look, Vector3.UP)

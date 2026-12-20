class_name CourtArena
extends Node3D

const REF_STAND_SCENE: PackedScene = preload("res://assets/models/courts/referee_stand.glb")
const BENCH_SCENE: PackedScene = preload("res://assets/models/courts/team_bench.glb")
const PALM_BEND_SCENE: PackedScene = preload("res://assets/models/courts/palm_bend.glb")
const PALM_STRAIGHT_SCENE: PackedScene = preload("res://assets/models/courts/palm_straight.glb")
const PALM_COLORMAP: Texture2D = preload("res://assets/models/courts/Textures/colormap.png")
const NET_ALPHA_TEX: Texture2D = preload("res://assets/textures/net_mesh_alpha.png")
const NET_RIPPLE_SHADER: Shader = preload("res://assets/shaders/net_ripple.gdshader")
const LIGHT_BEAM_SHADER: Shader = preload("res://assets/shaders/light_beam.gdshader")

var _geometry_root: Node3D
var _crowd: CrowdManager
var _umpire: Umpire3D
var _serve_box_root: Node3D
var _serve_box_fill: MeshInstance3D
var _serve_box_border_nodes: Array[MeshInstance3D] = []
var _stand_box_root: Node3D
var _stand_box_fill: MeshInstance3D
var _stand_box_border_nodes: Array[MeshInstance3D] = []

# Interactive physical net ripple state
var _net_mat: ShaderMaterial
var _net_top_tape: MeshInstance3D
var _net_span: float = 9.0
var _net_base_y: float = 1.55
var _net_ripple_age: float = 5.0
var _net_ripple_strength: float = 0.0
var _net_ripple_dir: float = 1.0

# Reactive stadium LED perimeter & Live 3D Jumbo-Tron Broadcast Screen!
var _led_mats: Array[StandardMaterial3D] = []
var _led_base_color: Color = Color(0.20, 0.90, 0.72)
var _hype_color_a: Color = Color(1.0, 0.58, 0.14)
var _hype_color_b: Color = Color(1.0, 0.90, 0.30)
var _hype_timer: float = 0.0
var _arena_time: float = 0.0

var _jumbo_score_lbl: Label3D
var _jumbo_sub_lbl: Label3D
var _jumbo_banner_lbl: Label3D
var _jumbo_banner_timer: float = 0.0

# Animated Arena Environmental Details (Kyoto falling sakura petals + Cyber Dome spinning holo rings!)
var _sakura_petals: Array[MeshInstance3D] = []
var _sakura_seeds: Array[Vector4] = []
var _cyber_rings: Array[MeshInstance3D] = []


func step_crowd(real_dt: float, shuttle_pos: Vector3, rally_hits: int) -> void:
	step_arena(real_dt, shuttle_pos, rally_hits)


func step_arena(real_dt: float, shuttle_pos: Vector3, rally_hits: int) -> void:
	var dt := minf(real_dt, 0.05)
	_arena_time += dt

	if _crowd != null:
		_crowd.step_crowd(dt, shuttle_pos, rally_hits)

	if _umpire != null:
		_umpire.step_umpire(dt, shuttle_pos)

	# Step dynamic net mesh ripple & top tape physical bounce!
	if _net_ripple_age < 1.5 and _net_mat != null:
		_net_ripple_age += dt
		_net_mat.set_shader_parameter("impact_age", _net_ripple_age)
		if _net_top_tape != null:
			var wobble := sin(_net_ripple_age * 32.0) * exp(-_net_ripple_age * 5.0) * _net_ripple_strength
			_net_top_tape.position.z = wobble * 0.09 * _net_ripple_dir
			_net_top_tape.position.y = _net_base_y - 0.035 - absf(wobble) * 0.025
	elif _net_top_tape != null and absf(_net_top_tape.position.z) > 0.001:
		_net_top_tape.position.z = 0.0
		_net_top_tape.position.y = _net_base_y - 0.035

	# Pulse stadium LED boards & Jumbo-Tron frame on Smashes, Points & Hero Ultimates!
	if not _led_mats.is_empty():
		if _hype_timer > 0.0:
			_hype_timer = maxf(0.0, _hype_timer - dt)
			var flash := 0.5 + 0.5 * sin(_arena_time * 22.0)
			var col := _hype_color_a.lerp(_hype_color_b, flash)
			var energy := lerpf(1.4, 2.8, clampf(_hype_timer, 0.0, 1.0))
			for lm: StandardMaterial3D in _led_mats:
				lm.albedo_color = col
				lm.emission = col
				lm.emission_energy_multiplier = energy
		else:
			var breathe := 1.25 + 0.22 * sin(_arena_time * 2.4)
			for lm: StandardMaterial3D in _led_mats:
				lm.albedo_color = _led_base_color
				lm.emission = _led_base_color
				lm.emission_energy_multiplier = breathe

	# Animate Jumbo-Tron highlight banner fade
	if _jumbo_banner_timer > 0.0 and _jumbo_banner_lbl != null:
		_jumbo_banner_timer = maxf(0.0, _jumbo_banner_timer - dt)
		var pulse := 1.0 + sin(_arena_time * 18.0) * 0.06
		_jumbo_banner_lbl.scale = Vector3(pulse, pulse, 1.0)
		if _jumbo_banner_timer <= 0.0:
			_jumbo_banner_lbl.visible = false

	# Animate drifting Kyoto Sakura Shrine petals!
	if not _sakura_petals.is_empty():
		for i: int in range(_sakura_petals.size()):
			var pet := _sakura_petals[i]
			var sd := _sakura_seeds[i]
			var y := fposmod(sd.y - _arena_time * sd.w, 8.5) + 0.35
			var x := sd.x + sin(_arena_time * 1.3 + sd.z) * 1.15
			var z := sd.z + cos(_arena_time * 0.9 + sd.x) * 0.85
			pet.position = Vector3(x, y, z)
			pet.rotation = Vector3(_arena_time * 1.6 + sd.x, _arena_time * 2.1 + sd.z, sin(_arena_time * 2.4 + sd.y) * 0.8)

	# Animate Cyber Sky Dome floating holographic halo rings!
	if not _cyber_rings.is_empty():
		var spin_boost := 3.2 if _hype_timer > 0.0 else 1.0
		for i: int in range(_cyber_rings.size()):
			var rg := _cyber_rings[i]
			var dir := 1.0 if i % 2 == 0 else -1.0
			rg.rotate_y(dt * 0.42 * dir * spin_boost)
			rg.rotation.x = sin(_arena_time * 0.7 + float(i) * 1.6) * 0.06


func update_jumbotron(score_left: int, score_right: int, sub_text: String, banner_text: String = "", accent_col: Color = Color(0.24, 0.94, 1.0)) -> void:
	if _jumbo_score_lbl != null:
		_jumbo_score_lbl.text = "%02d  —  %02d" % [score_left, score_right]
	if _jumbo_sub_lbl != null:
		_jumbo_sub_lbl.text = sub_text
	if banner_text != "" and _jumbo_banner_lbl != null:
		_jumbo_banner_lbl.text = banner_text
		_jumbo_banner_lbl.modulate = accent_col
		_jumbo_banner_lbl.visible = true
		_jumbo_banner_timer = 2.4


func trigger_net_ripple(hit_pos: Vector3, intensity: float = 0.85, dir_z: float = 1.0) -> void:
	if _net_mat == null:
		return
	var u := clampf((hit_pos.x / maxf(_net_span, 1.0)) + 0.5, 0.05, 0.95)
	var net_bottom := _net_base_y - 0.06 - 0.76
	var v := clampf((hit_pos.y - net_bottom) / 0.76, 0.05, 0.95)
	_net_ripple_age = 0.0
	_net_ripple_strength = clampf(intensity, 0.25, 1.0)
	_net_ripple_dir = 1.0 if dir_z >= 0.0 else -1.0
	_net_mat.set_shader_parameter("impact_uv", Vector2(u, 1.0 - v))
	_net_mat.set_shader_parameter("impact_strength", _net_ripple_strength)
	_net_mat.set_shader_parameter("impact_age", 0.0)
	_net_mat.set_shader_parameter("impact_dir", _net_ripple_dir)


func trigger_arena_hype(primary: Color, accent: Color, duration: float = 0.9) -> void:
	_hype_color_a = primary
	_hype_color_b = accent
	_hype_timer = maxf(_hype_timer, duration)


func trigger_smash_hype() -> void:
	if _crowd != null:
		_crowd.trigger_smash_hype()


func trigger_point_cheer(winner_team: int, is_match_win: bool = false) -> void:
	if _crowd != null:
		_crowd.trigger_point_cheer(winner_team, is_match_win)


func trigger_umpire_signal(kind: StringName, team: int = 0, duration: float = 1.65) -> void:
	if _umpire != null:
		_umpire.trigger_signal(kind, team, duration)


func set_smooth_quality(enabled: bool) -> void:
	if _crowd != null:
		_crowd.smooth_mode = enabled


func rebuild(mode: MatchModeData, court_cfg: Dictionary, physics: BadmintonPhysics, viewer_team: int = 0) -> void:
	if _geometry_root != null:
		_geometry_root.queue_free()
	_led_mats.clear()
	_sakura_petals.clear()
	_sakura_seeds.clear()
	_cyber_rings.clear()
	_net_mat = null
	_net_top_tape = null
	_jumbo_score_lbl = null
	_jumbo_sub_lbl = null
	_jumbo_banner_lbl = null
	_jumbo_banner_timer = 0.0
	_hype_timer = 0.0

	_geometry_root = Node3D.new()
	_geometry_root.name = "CourtGeometry"
	add_child(_geometry_root)

	var cid := str(court_cfg.get("id", "indoor_maple"))
	var hw := mode.court_half_width
	var hl := mode.court_half_length
	var net_h := physics.net_height
	_net_base_y = net_h
	var lw := 0.075
	var yl := 0.018

	var surround_col := Color.html(str(court_cfg.get("surround_color", "#d4a46a")))
	var line_col := Color.html(str(court_cfg.get("line_color", "#ffffff")))

	# Wide polished arena surround floor (subtle sheen for grand stadium feel!)
	_add_box(Vector3(hw * 2.0 + 28.0, 0.30, hl * 2.0 + 30.0), Vector3(0.0, -0.15, 0.0), surround_col, 0.44 if cid != "sunset_beach" else 0.88)

	# Crisp BWF tournament court mat
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(hw * 2.0, hl * 2.0)
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "BadmintonCourtFloor"
	floor_inst.mesh = floor_mesh
	floor_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat_path := str(court_cfg.get("floor_material", "res://assets/materials/mat_court_badminton.tres"))
	if ResourceLoader.exists(mat_path):
		floor_inst.material_override = load(mat_path) as Material
	floor_inst.position = Vector3(0.0, 0.010, 0.0)
	_geometry_root.add_child(floor_inst)

	# Outer court dark accent apron border frame for broadcast tournament crispness
	if cid != "sunset_beach":
		var apron_col := Color(0.07, 0.14, 0.24) if cid != "tokyo_night" else Color(0.05, 0.08, 0.18)
		for sx: float in [-1.0, 1.0]:
			_add_box(Vector3(0.55, 0.010, hl * 2.0 + 1.1), Vector3(sx * (hw + 0.30), 0.008, 0.0), apron_col, 0.50)
		for sz: float in [-1.0, 1.0]:
			_add_box(Vector3(hw * 2.0 + 1.1, 0.010, 0.55), Vector3(0.0, 0.008, sz * (hl + 0.30)), apron_col, 0.50)

	# Official BWF Badminton Court Lines
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(lw, 0.008, hl * 2.0 + lw), Vector3(sx * hw, yl, 0.0), line_col, 0.42)
		_add_box(Vector3(lw * 0.75, 0.008, hl * 2.0), Vector3(sx * MatchModeData.SINGLES_HALF_WIDTH, yl, 0.0), line_col, 0.42)

	if not mode.is_doubles():
		var tram_w := MatchModeData.DOUBLES_HALF_WIDTH - MatchModeData.SINGLES_HALF_WIDTH
		var tram_cx := MatchModeData.SINGLES_HALF_WIDTH + tram_w * 0.5
		var tram_mat := StandardMaterial3D.new()
		tram_mat.albedo_color = Color(0.03, 0.08, 0.12, 0.30)
		tram_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tram_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for sx: float in [-1.0, 1.0]:
			var pm := PlaneMesh.new()
			pm.size = Vector2(tram_w - 0.04, hl * 2.0)
			var inst := MeshInstance3D.new()
			inst.mesh = pm
			inst.material_override = tram_mat
			inst.position = Vector3(sx * tram_cx, 0.014, 0.0)
			_geometry_root.add_child(inst)

	_build_serve_box_overlay()

	for sz: float in [-1.0, 1.0]:
		_add_box(Vector3(hw * 2.0 + lw, 0.008, lw), Vector3(0.0, yl, sz * hl), line_col, 0.42)
		_add_box(Vector3(hw * 2.0, 0.008, lw * 0.8), Vector3(0.0, yl, sz * 5.94), line_col, 0.42)
		_add_box(Vector3(hw * 2.0, 0.008, lw * 0.8), Vector3(0.0, yl, sz * 1.98), line_col, 0.42)
		_add_box(Vector3(lw * 0.75, 0.008, hl - 1.98), Vector3(0.0, yl, sz * (1.98 + (hl - 1.98) * 0.5)), line_col, 0.42)

	# Tournament Net Posts + Weighted Bases
	var post_x := hw + 0.16
	for sx: float in [-1.0, 1.0]:
		_add_cylinder(0.058, net_h + 0.10, Vector3(sx * post_x, (net_h + 0.10) * 0.5, 0.0), Color(0.14, 0.22, 0.36))
		_add_box(Vector3(0.24, 0.14, 0.36), Vector3(sx * (post_x + 0.06), 0.07, 0.0), Color(0.10, 0.14, 0.22), 0.45)

	# Interactive Rippling Badminton Net Mesh (24x6 subdivisions so waves visibly ripple on shuttle impact!)
	_net_span = hw * 2.0 + 0.28
	var net_body_h := 0.76
	_net_top_tape = _add_box(Vector3(_net_span, 0.075, 0.055), Vector3(0.0, net_h - 0.035, 0.0), Color(1.0, 1.0, 1.0), 0.32)
	_add_box(Vector3(_net_span, 0.028, 0.034), Vector3(0.0, net_h - net_body_h - 0.04, 0.0), Color(0.92, 0.94, 0.98), 0.48)

	var net_plane := PlaneMesh.new()
	net_plane.size = Vector2(_net_span, net_body_h)
	net_plane.subdivide_width = 24
	net_plane.subdivide_depth = 6
	net_plane.orientation = PlaneMesh.FACE_Z

	_net_mat = ShaderMaterial.new()
	_net_mat.shader = NET_RIPPLE_SHADER
	_net_mat.set_shader_parameter("net_texture", NET_ALPHA_TEX)
	_net_mat.set_shader_parameter("net_color", Color(0.09, 0.12, 0.18, 1.0) if cid != "tokyo_night" else Color(0.14, 0.28, 0.42, 1.0))
	_net_mat.set_shader_parameter("impact_strength", 0.0)
	_net_mat.set_shader_parameter("impact_age", 5.0)

	var net_inst := MeshInstance3D.new()
	net_inst.name = "BadmintonNetMesh"
	net_inst.mesh = net_plane
	net_inst.material_override = _net_mat
	net_inst.position = Vector3(0.0, net_h - 0.06 - net_body_h * 0.5, 0.0)
	_geometry_root.add_child(net_inst)

	# Umpire chair + Animated 3D Chibi BWF Official Umpire seated on top!
	var ref_stand := REF_STAND_SCENE.instantiate() as Node3D
	ref_stand.position = Vector3(-(post_x + 1.0), 0.0, 0.0)
	ref_stand.rotation.y = PI * 0.5
	_geometry_root.add_child(ref_stand)

	_umpire = Umpire3D.new()
	_umpire.name = "OfficialUmpire3D"
	_umpire.position = Vector3(0.0, 1.82, 0.04)
	ref_stand.add_child(_umpire)

	for sz: float in [-hl * 0.52, hl * 0.52]:
		var bench := BENCH_SCENE.instantiate() as Node3D
		bench.position = Vector3(hw + 1.85, 0.0, sz)
		bench.rotation.y = -PI * 0.5
		_geometry_root.add_child(bench)

	var far_sign := -1.0 if viewer_team == 0 else 1.0
	if cid == "sunset_beach":
		_build_beach_scenery(hw, hl, far_sign)
	elif cid == "kyoto_sakura":
		_build_kyoto_sakura_scenery(hw, hl, far_sign)
	elif cid == "cyber_dome":
		_build_cyber_dome_scenery(hw, hl, far_sign)
	else:
		_build_indoor_gym(hw, hl, cid == "tokyo_night", far_sign)

	_crowd = CrowdManager.new()
	_crowd.name = "StadiumCrowd"
	_geometry_root.add_child(_crowd)
	_crowd.build_for_court(mode, court_cfg, viewer_team)


func _build_indoor_gym(hw: float, hl: float, is_night: bool, far_sign: float = -1.0) -> void:
	var board_col := Color(0.09, 0.16, 0.30) if not is_night else Color(0.06, 0.10, 0.22)
	var trim_col := Color(0.20, 0.90, 0.72) if not is_night else Color(0.98, 0.24, 0.64)
	_led_base_color = trim_col
	var wall_low := Color(0.84, 0.68, 0.48) if not is_night else Color(0.11, 0.15, 0.26)
	var wall_high := Color(0.93, 0.92, 0.88) if not is_night else Color(0.08, 0.11, 0.20)
	var seat_a := Color(0.92, 0.34, 0.38) if not is_night else Color(0.16, 0.46, 0.84)
	var seat_b := Color(0.22, 0.58, 0.92) if not is_night else Color(0.86, 0.22, 0.56)

	var perim_x := hw + 3.15
	var perim_z := hl + 4.10
	var in_z := -far_sign # Direction from far wall back toward court center

	# Reactive Court-side LED Perimeter Sponsor Boards! (Placed on FAR side opposite camera so camera is 100% unobstructed!)
	_add_box(Vector3(perim_x * 2.2, 0.82, 0.24), Vector3(0.0, 0.41, far_sign * perim_z), board_col, 0.45)
	_add_led_strip(Vector3(perim_x * 2.2, 0.10, 0.28), Vector3(0.0, 0.83, far_sign * perim_z), trim_col, 1.55)
	_add_led_strip(Vector3(perim_x * 2.2, 0.06, 0.26), Vector3(0.0, 0.12, far_sign * perim_z), trim_col, 1.20)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(0.24, 0.82, perim_z * 2.2), Vector3(sx * perim_x, 0.41, 0.0), board_col, 0.45)
		_add_led_strip(Vector3(0.28, 0.10, perim_z * 2.2), Vector3(sx * perim_x, 0.83, 0.0), trim_col, 1.55)

	# Tiered Championship Bleachers behind far court & sides
	for tier: int in range(4):
		var ty := 0.55 + float(tier) * 0.68
		var tz := far_sign * (perim_z + 1.0 + float(tier) * 1.10)
		var sc := seat_a if tier % 2 == 0 else seat_b
		_add_box(Vector3(perim_x * 2.35, 0.62, 1.0), Vector3(0.0, ty * 0.5, tz), wall_low, 0.78)
		_add_box(Vector3(perim_x * 2.25, 0.16, 0.55), Vector3(0.0, ty + 0.22, tz + in_z * 0.14), sc, 0.52)

		var tx := perim_x + 1.0 + float(tier) * 1.10
		for sx: float in [-1.0, 1.0]:
			_add_box(Vector3(1.0, 0.62, perim_z * 2.1), Vector3(sx * tx, ty * 0.5, 0.0), wall_low, 0.78)
			_add_box(Vector3(0.55, 0.16, perim_z * 2.0), Vector3(sx * (tx - 0.14), ty + 0.22, 0.0), sc, 0.52)

	# Grand Enclosed Arena Walls (Far wall sits opposite viewer camera — NEVER blocks Team 0 or Team 1!)
	var far_z := far_sign * (perim_z + 5.8)
	_add_box(Vector3(perim_x * 4.5, 4.8, 0.4), Vector3(0.0, 2.4, far_z), wall_low, 0.80)
	_add_box(Vector3(perim_x * 4.5, 7.6, 0.4), Vector3(0.0, 8.4, far_z), wall_high, 0.86)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(0.4, 12.2, perim_z * 3.5), Vector3(sx * (perim_x + 5.6), 6.1, 0.0), wall_low, 0.82)

	# Centerpiece Grand Stadium Jumbo-Tron Display + Live 3D Broadcast Text facing viewer!
	_add_box(Vector3(8.6, 3.3, 0.42), Vector3(0.0, 7.1, far_z + in_z * 0.36), Color(0.05, 0.08, 0.15), 0.35)
	_add_led_strip(Vector3(8.9, 0.14, 0.48), Vector3(0.0, 8.78, far_z + in_z * 0.38), trim_col, 1.9)
	_add_led_strip(Vector3(8.9, 0.14, 0.48), Vector3(0.0, 5.42, far_z + in_z * 0.38), trim_col, 1.9)
	var j_screen_col := Color(0.05, 0.12, 0.24) if not is_night else Color(0.08, 0.04, 0.18)
	_add_emissive_box(Vector3(7.9, 2.7, 0.12), Vector3(0.0, 7.1, far_z + in_z * 0.55), j_screen_col, 0.95)
	_attach_jumbotron_labels(Vector3(0.0, 7.1, far_z + in_z * 0.66), 1.0, far_sign)

	# Upper Skylight / Stadium Gallery Windows flanking Jumbo-Tron
	var win_col := Color(0.92, 0.98, 1.0) if not is_night else Color(0.18, 0.88, 1.0)
	for wx: float in [-8.4, -5.8, 5.8, 8.4]:
		_add_emissive_box(Vector3(2.1, 2.0, 0.16), Vector3(wx, 7.0, far_z + in_z * 0.26), win_col, 1.45 if not is_night else 1.25)

	# Overhead Steel Stadium Roof Trusses & Glowing Floodlight Banks + Volumetric Light Shafts!
	var truss_col := Color(0.16, 0.21, 0.30)
	var beam_col := Color(0.94, 0.98, 1.0, 0.085) if not is_night else Color(0.32, 0.82, 1.0, 0.115)
	for rz: float in [far_sign * 9.2, far_sign * 3.0, -far_sign * 3.2]:
		_add_box(Vector3(perim_x * 3.4, 0.36, 0.36), Vector3(0.0, 11.4, rz), truss_col, 0.50)
		for lx: float in [-5.8, 0.0, 5.8]:
			_add_box(Vector3(1.5, 0.22, 0.65), Vector3(lx, 11.08, rz), Color(0.10, 0.14, 0.22), 0.40)
			_add_emissive_box(Vector3(1.3, 0.12, 0.50), Vector3(lx, 10.94, rz), Color(1.0, 0.98, 0.92) if not is_night else Color(0.68, 0.94, 1.0), 2.4)
			if absf(lx) > 1.0:
				_add_spotlight_beam(Vector3(lx, 10.9, rz), Vector3(lx * 0.42, 0.0, rz * 0.68), beam_col)

	# Extra Tokyo Neon Cyber-Pillars & Floating Halo Rings!
	if is_night:
		for sx: float in [-1.0, 1.0]:
			for pz: float in [far_sign * 9.5, far_sign * 3.5, -far_sign * 2.5]:
				_add_box(Vector3(0.45, 11.0, 0.45), Vector3(sx * (perim_x + 4.8), 5.5, pz), Color(0.08, 0.11, 0.20), 0.4)
				_add_led_strip(Vector3(0.14, 9.6, 0.50), Vector3(sx * (perim_x + 4.55), 5.5, pz), Color(0.18, 0.92, 1.0) if int(absf(pz)) % 2 == 1 else Color(0.98, 0.26, 0.66), 2.1)


func _build_beach_scenery(hw: float, hl: float, far_sign: float = -1.0) -> void:
	_led_base_color = Color(1.0, 0.78, 0.28)
	var in_z := -far_sign
	# Tropical turquoise ocean + shimmering sunlit horizon band on far side!
	_add_box(Vector3(160.0, 0.10, 75.0), Vector3(0.0, -0.18, far_sign * (hl + 44.0)), Color(0.06, 0.56, 0.80), 0.20)
	_add_box(Vector3(160.0, 0.12, 1.8), Vector3(0.0, -0.14, far_sign * (hl + 8.6)), Color(0.92, 0.97, 1.0), 0.40)
	_add_emissive_box(Vector3(44.0, 0.08, 18.0), Vector3(0.0, -0.12, far_sign * (hl + 36.0)), Color(1.0, 0.78, 0.42), 1.25)

	# Warm golden coastal sunbeams!
	_add_spotlight_beam(Vector3(-8.0, 11.5, far_sign * 10.0), Vector3(-1.5, 0.0, far_sign * 1.0), Color(1.0, 0.88, 0.62, 0.08))
	_add_spotlight_beam(Vector3(8.0, 11.5, far_sign * 10.0), Vector3(1.5, 0.0, far_sign * 1.0), Color(1.0, 0.88, 0.62, 0.08))

	# Beach festival perimeter string-light posts + Compact Coastal LED Scoreboard!
	var sb_z := far_sign * (hl + 4.8)
	_add_box(Vector3(5.8, 2.2, 0.32), Vector3(0.0, 2.4, sb_z), Color(0.06, 0.12, 0.22), 0.4)
	_add_led_strip(Vector3(6.0, 0.10, 0.36), Vector3(0.0, 3.52, sb_z), Color(1.0, 0.82, 0.30), 1.8)
	_attach_jumbotron_labels(Vector3(0.0, 2.4, sb_z + in_z * 0.22), 0.68, far_sign)
	var perim_x := hw + 3.4
	for sx: float in [-1.0, 1.0]:
		for pz: float in [-6.5, 0.0, 6.5]:
			_add_cylinder(0.07, 3.6, Vector3(sx * perim_x, 1.8, pz), Color(0.46, 0.28, 0.14))
			_add_led_strip(Vector3(0.24, 0.24, 0.24), Vector3(sx * perim_x, 3.65, pz), Color(1.0, 0.84, 0.36), 2.0)

	var palm_mat := StandardMaterial3D.new()
	palm_mat.albedo_texture = PALM_COLORMAP
	palm_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	palm_mat.roughness = 0.74
	for cfg in [
		[PALM_BEND_SCENE, Vector3(-(hw + 4.8), 0.0, far_sign * (hl + 3.4)), 0.5, 1.25],
		[PALM_BEND_SCENE, Vector3(hw + 4.8, 0.0, far_sign * (hl + 3.2)), -2.3, 1.25],
		[PALM_STRAIGHT_SCENE, Vector3(-(hw + 5.6), 0.0, -far_sign * 0.5), 1.0, 1.18],
		[PALM_STRAIGHT_SCENE, Vector3(hw + 5.6, 0.0, -far_sign * 0.8), -1.0, 1.18],
	]:
		var palm := (cfg[0] as PackedScene).instantiate() as Node3D
		palm.position = cfg[1] as Vector3
		palm.rotation.y = float(cfg[2])
		palm.scale = Vector3.ONE * float(cfg[3])
		_apply_mat(palm, palm_mat)
		_geometry_root.add_child(palm)


func _build_kyoto_sakura_scenery(hw: float, hl: float, far_sign: float = -1.0) -> void:
	# Kyoto Sakura Shrine: Vermilion Torii gate, glowing shoji lanterns, timber walls & pink blossom canopies!
	_led_base_color = Color(1.0, 0.56, 0.76)
	var perim_x := hw + 3.3
	var perim_z := hl + 4.2
	var in_z := -far_sign
	var vermilion := Color(0.84, 0.18, 0.16)
	var timber := Color(0.28, 0.16, 0.12)
	var lantern_col := Color(1.0, 0.84, 0.54)

	# Low wooden shrine courtyard railing + glowing pink LED strips
	_add_box(Vector3(perim_x * 2.3, 0.72, 0.24), Vector3(0.0, 0.36, far_sign * perim_z), timber, 0.65)
	_add_led_strip(Vector3(perim_x * 2.3, 0.09, 0.28), Vector3(0.0, 0.74, far_sign * perim_z), _led_base_color, 1.65)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(0.24, 0.72, perim_z * 2.2), Vector3(sx * perim_x, 0.36, 0.0), timber, 0.65)
		_add_led_strip(Vector3(0.28, 0.09, perim_z * 2.2), Vector3(sx * perim_x, 0.74, 0.0), _led_base_color, 1.65)

	# Iconic Grand Vermilion Torii Gate framing the far court!
	var torii_z := far_sign * (perim_z + 2.8)
	for sx: float in [-1.0, 1.0]:
		_add_cylinder(0.32, 7.2, Vector3(sx * 4.4, 3.6, torii_z), vermilion)
		_add_box(Vector3(0.95, 0.55, 0.95), Vector3(sx * 4.4, 0.27, torii_z), Color(0.14, 0.14, 0.18), 0.7)
	_add_box(Vector3(11.4, 0.48, 0.58), Vector3(0.0, 7.1, torii_z), vermilion, 0.45)
	_add_box(Vector3(12.2, 0.22, 0.70), Vector3(0.0, 7.45, torii_z), Color(0.12, 0.12, 0.16), 0.55)
	_add_box(Vector3(9.4, 0.34, 0.38), Vector3(0.0, 5.7, torii_z), vermilion, 0.45)
	_add_emissive_box(Vector3(1.15, 1.25, 0.24), Vector3(0.0, 6.4, torii_z + in_z * 0.18), Color(1.0, 0.84, 0.30), 1.45)

	# Glowing Shoji Paper Lanterns + Sakura Blossom Canopies flanking the arena!
	for sx: float in [-1.0, 1.0]:
		for pz: float in [far_sign * 8.5, far_sign * 2.5, -far_sign * 3.5]:
			_add_cylinder(0.10, 3.4, Vector3(sx * (perim_x + 1.4), 1.7, pz), timber)
			_add_emissive_box(Vector3(0.46, 0.68, 0.46), Vector3(sx * (perim_x + 1.4), 3.65, pz), lantern_col, 2.0)
			# Stylized lush pink sakura tree clusters!
			var canopy := SphereMesh.new()
			canopy.radius = 2.1; canopy.height = 3.2
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(1.0, 0.68, 0.84)
			cmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			var cinst := MeshInstance3D.new()
			cinst.mesh = canopy; cinst.material_override = cmat
			cinst.position = Vector3(sx * (perim_x + 3.6), 4.2, pz + far_sign * 1.2)
			_geometry_root.add_child(cinst)

	_add_spotlight_beam(Vector3(-6.0, 11.0, far_sign * 7.0), Vector3(-1.2, 0.0, far_sign * 1.0), Color(1.0, 0.78, 0.88, 0.085))
	_add_spotlight_beam(Vector3(6.0, 11.0, far_sign * 7.0), Vector3(1.2, 0.0, far_sign * 1.0), Color(1.0, 0.78, 0.88, 0.085))

	# Shrine Digital Scoreboard mounted cleanly below Torii upper beam!
	_add_box(Vector3(5.6, 2.1, 0.28), Vector3(0.0, 3.4, torii_z + in_z * 0.40), Color(0.08, 0.05, 0.12), 0.45)
	_add_led_strip(Vector3(5.8, 0.09, 0.32), Vector3(0.0, 4.46, torii_z + in_z * 0.42), _led_base_color, 1.8)
	_attach_jumbotron_labels(Vector3(0.0, 3.4, torii_z + in_z * 0.60), 0.66, far_sign)

	# 32 Drifting Pink Sakura Blossoms across the Shrine Courtyard!
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(0.16, 0.10)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(1.0, 0.74, 0.88, 0.92)
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.68, 0.86)
	pmat.emission_energy_multiplier = 0.55
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	for _p: int in range(32):
		var pi := MeshInstance3D.new()
		pi.mesh = pmesh
		pi.material_override = pmat
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sx := rng.randf_range(-(hw + 4.5), hw + 4.5)
		var sy := rng.randf_range(0.5, 8.5)
		var sz := rng.randf_range(-(hl + 4.0), hl + 3.0)
		var spd := rng.randf_range(0.55, 1.15)
		pi.position = Vector3(sx, sy, sz)
		_geometry_root.add_child(pi)
		_sakura_petals.append(pi)
		_sakura_seeds.append(Vector4(sx, sy, sz, spd))


func _build_cyber_dome_scenery(hw: float, hl: float, far_sign: float = -1.0) -> void:
	# Cyber Sky Dome: Futuristic sci-fi championship arena with floating spinning holo halo rings!
	_led_base_color = Color(0.24, 0.92, 1.0)
	_build_indoor_gym(hw, hl, true, far_sign)

	# Giant hovering animated holographic energy rings above center court!
	for ring_cfg in [[6.4, 9.6, Color(0.22, 0.92, 1.0)], [8.6, 10.6, Color(1.0, 0.78, 0.24)]]:
		var t := TorusMesh.new()
		t.inner_radius = float(ring_cfg[0])
		t.outer_radius = float(ring_cfg[0]) + 0.16
		t.rings = 48
		var m := StandardMaterial3D.new()
		var col: Color = ring_cfg[2]
		m.albedo_color = col
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 2.4
		_led_mats.append(m)
		var inst := MeshInstance3D.new()
		inst.mesh = t; inst.material_override = m
		inst.position = Vector3(0.0, float(ring_cfg[1]), 0.0)
		_geometry_root.add_child(inst)
		_cyber_rings.append(inst)


func _attach_jumbotron_labels(center_pos: Vector3, scale_factor: float, far_sign: float = -1.0) -> void:
	var lbl_yaw := 0.0 if far_sign < 0.0 else PI
	var in_z := -far_sign
	_jumbo_score_lbl = Label3D.new()
	_jumbo_score_lbl.text = "00  —  00"
	_jumbo_score_lbl.font = UIPalette.FONT_EXTRABOLD
	_jumbo_score_lbl.font_size = int(172 * scale_factor)
	_jumbo_score_lbl.outline_size = int(20 * scale_factor)
	_jumbo_score_lbl.outline_modulate = Color(0.02, 0.05, 0.12, 0.95)
	_jumbo_score_lbl.modulate = Color(0.96, 0.99, 1.0)
	_jumbo_score_lbl.position = center_pos + Vector3(0.0, 0.18 * scale_factor, 0.0)
	_jumbo_score_lbl.rotation.y = lbl_yaw
	_geometry_root.add_child(_jumbo_score_lbl)

	_jumbo_sub_lbl = Label3D.new()
	_jumbo_sub_lbl.text = "BADMINTON PRO ARENA"
	_jumbo_sub_lbl.font = UIPalette.FONT_BOLD
	_jumbo_sub_lbl.font_size = int(58 * scale_factor)
	_jumbo_sub_lbl.outline_size = int(10 * scale_factor)
	_jumbo_sub_lbl.modulate = Color(0.28, 0.94, 1.0)
	_jumbo_sub_lbl.position = center_pos + Vector3(0.0, -0.78 * scale_factor, 0.0)
	_jumbo_sub_lbl.rotation.y = lbl_yaw
	_geometry_root.add_child(_jumbo_sub_lbl)

	_jumbo_banner_lbl = Label3D.new()
	_jumbo_banner_lbl.text = ""
	_jumbo_banner_lbl.font = UIPalette.FONT_EXTRABOLD
	_jumbo_banner_lbl.font_size = int(76 * scale_factor)
	_jumbo_banner_lbl.outline_size = int(14 * scale_factor)
	_jumbo_banner_lbl.modulate = Color(1.0, 0.84, 0.24)
	_jumbo_banner_lbl.position = center_pos + Vector3(0.0, 0.98 * scale_factor, in_z * 0.02)
	_jumbo_banner_lbl.rotation.y = lbl_yaw
	_jumbo_banner_lbl.visible = false
	_geometry_root.add_child(_jumbo_banner_lbl)


func _add_spotlight_beam(from_pos: Vector3, to_pos: Vector3, col: Color) -> void:
	var vec := to_pos - from_pos
	var length := vec.length()
	if length < 0.5:
		return
	var cone := CylinderMesh.new()
	cone.top_radius = 0.45
	cone.bottom_radius = 2.85
	cone.height = length
	cone.radial_segments = 16
	cone.cap_top = false
	cone.cap_bottom = false

	var mat := ShaderMaterial.new()
	mat.shader = LIGHT_BEAM_SHADER
	mat.set_shader_parameter("beam_color", col)

	var inst := MeshInstance3D.new()
	inst.mesh = cone
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := (from_pos + to_pos) * 0.5
	var dir := vec.normalized()
	var y_axis := -dir # Cylinder +Y points toward from_pos (narrow top!)
	var ref := Vector3.RIGHT if absf(y_axis.x) < 0.9 else Vector3.FORWARD
	var x_axis := y_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	inst.transform = Transform3D(Basis(x_axis, y_axis, z_axis), mid)
	_geometry_root.add_child(inst)


func _add_led_strip(size: Vector3, pos: Vector3, col: Color, energy: float = 1.6) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	_led_mats.append(mat)
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = pos
	_geometry_root.add_child(inst)
	return inst


func _apply_mat(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for c in node.get_children():
		_apply_mat(c, mat)


func _add_box(size: Vector3, pos: Vector3, col: Color, rough: float = 0.8) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	if size.y <= 0.45 or absf(pos.x) > 5.0 or absf(pos.z) > 8.0:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = pos
	_geometry_root.add_child(inst)
	return inst


func _add_emissive_box(size: Vector3, pos: Vector3, col: Color, energy: float = 1.2) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = pos
	_geometry_root.add_child(inst)
	return inst


func _add_cylinder(radius: float, height: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.52
	var inst := MeshInstance3D.new()
	inst.mesh = m
	inst.material_override = mat
	inst.position = pos
	_geometry_root.add_child(inst)
	return inst


func _build_serve_box_overlay() -> void:
	_serve_box_root = Node3D.new()
	_serve_box_root.name = "ServeBoxHighlight"
	_serve_box_root.visible = false
	_geometry_root.add_child(_serve_box_root)

	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(1.0, 0.88, 0.22, 0.24)
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_serve_box_fill = MeshInstance3D.new()
	_serve_box_fill.mesh = PlaneMesh.new()
	_serve_box_fill.material_override = fill_mat
	_serve_box_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_serve_box_fill.position.y = 0.024
	_serve_box_root.add_child(_serve_box_fill)

	_serve_box_border_nodes.clear()
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.92, 0.26, 0.92)
	b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for _i: int in range(4):
		var bi := MeshInstance3D.new()
		bi.mesh = BoxMesh.new()
		bi.material_override = b_mat
		bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_serve_box_root.add_child(bi)
		_serve_box_border_nodes.append(bi)

	# Cyan/Mint legal standing service box outline on player's own side during SERVE!
	_stand_box_root = Node3D.new()
	_stand_box_root.name = "StandBoxHighlight"
	_stand_box_root.visible = false
	_geometry_root.add_child(_stand_box_root)

	var sfill_mat := StandardMaterial3D.new()
	sfill_mat.albedo_color = Color(0.16, 0.90, 0.88, 0.14)
	sfill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sfill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stand_box_fill = MeshInstance3D.new()
	_stand_box_fill.mesh = PlaneMesh.new()
	_stand_box_fill.material_override = sfill_mat
	_stand_box_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stand_box_fill.position.y = 0.022
	_stand_box_root.add_child(_stand_box_fill)

	_stand_box_border_nodes.clear()
	var sb_mat := StandardMaterial3D.new()
	sb_mat.albedo_color = Color(0.22, 0.96, 0.94, 0.86)
	sb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for _j: int in range(4):
		var sbi := MeshInstance3D.new()
		sbi.mesh = BoxMesh.new()
		sbi.material_override = sb_mat
		sbi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stand_box_root.add_child(sbi)
		_stand_box_border_nodes.append(sbi)


func set_serve_box_highlight(active: bool, box: Dictionary = {}, stand_box: Dictionary = {}) -> void:
	if _serve_box_root != null:
		_serve_box_root.visible = active and not box.is_empty()
		if _serve_box_root.visible:
			_apply_box_overlay(_serve_box_fill, _serve_box_border_nodes, box, 0.023, 0.026, 0.09)
	if _stand_box_root != null:
		_stand_box_root.visible = active and not stand_box.is_empty()
		if _stand_box_root.visible:
			_apply_box_overlay(_stand_box_fill, _stand_box_border_nodes, stand_box, 0.022, 0.025, 0.075)


func _apply_box_overlay(fill_node: MeshInstance3D, borders: Array[MeshInstance3D], box: Dictionary, y_fill: float, y_edge: float, t: float) -> void:
	var x_min := float(box["x_min"])
	var x_max := float(box["x_max"])
	var z_min := float(box["z_min"])
	var z_max := float(box["z_max"])
	var bw := absf(x_max - x_min)
	var bl := absf(z_max - z_min)
	var cx := (x_min + x_max) * 0.5
	var cz := (z_min + z_max) * 0.5

	(fill_node.mesh as PlaneMesh).size = Vector2(bw, bl)
	fill_node.position = Vector3(cx, y_fill, cz)

	var edges := [
		[Vector3(bw, 0.012, t), Vector3(cx, y_edge, z_min)],
		[Vector3(bw, 0.012, t), Vector3(cx, y_edge, z_max)],
		[Vector3(t, 0.012, bl), Vector3(x_min, y_edge, cz)],
		[Vector3(t, 0.012, bl), Vector3(x_max, y_edge, cz)],
	]
	for i: int in range(4):
		var bm := borders[i].mesh as BoxMesh
		bm.size = edges[i][0]
		borders[i].position = edges[i][1]

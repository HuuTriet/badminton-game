class_name CourtArena
extends Node3D

const REF_STAND_SCENE: PackedScene = preload("res://assets/models/courts/referee_stand.glb")
const BENCH_SCENE: PackedScene = preload("res://assets/models/courts/team_bench.glb")
const PALM_BEND_SCENE: PackedScene = preload("res://assets/models/courts/palm_bend.glb")
const PALM_STRAIGHT_SCENE: PackedScene = preload("res://assets/models/courts/palm_straight.glb")
const PALM_COLORMAP: Texture2D = preload("res://assets/models/courts/Textures/colormap.png")

var _geometry_root: Node3D
var _crowd: CrowdManager
var _serve_box_root: Node3D
var _serve_box_fill: MeshInstance3D
var _serve_box_border_nodes: Array[MeshInstance3D] = []


func step_crowd(real_dt: float, shuttle_pos: Vector3, rally_hits: int) -> void:
	if _crowd != null:
		_crowd.step_crowd(real_dt, shuttle_pos, rally_hits)


func trigger_smash_hype() -> void:
	if _crowd != null:
		_crowd.trigger_smash_hype()


func trigger_point_cheer(winner_team: int, is_match_win: bool = false) -> void:
	if _crowd != null:
		_crowd.trigger_point_cheer(winner_team, is_match_win)


func rebuild(mode: MatchModeData, court_cfg: Dictionary, physics: BadmintonPhysics) -> void:
	if _geometry_root != null:
		_geometry_root.queue_free()
	_geometry_root = Node3D.new()
	_geometry_root.name = "CourtGeometry"
	add_child(_geometry_root)

	var cid := str(court_cfg.get("id", "indoor_maple"))
	var hw := mode.court_half_width   # 3.05m along X!
	var hl := mode.court_half_length  # 6.70m along Z!
	var net_h := physics.net_height   # 1.55m BWF low net!
	var lw := 0.075
	var yl := 0.018

	var surround_col := Color.html(str(court_cfg.get("surround_color", "#d4a46a")))
	var line_col := Color.html(str(court_cfg.get("line_color", "#ffffff")))

	# Wide maple wood / sand surround
	_add_box(Vector3(hw * 2.0 + 24.0, 0.30, hl * 2.0 + 26.0), Vector3(0.0, -0.15, 0.0), surround_col, 0.72)

	# Crisp BWF tournament court mat (6.1m wide X x 13.4m long Z!)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(hw * 2.0, hl * 2.0)
	var floor_inst := MeshInstance3D.new()
	floor_inst.name = "BadmintonCourtFloor"
	floor_inst.mesh = floor_mesh
	var mat_path := str(court_cfg.get("floor_material", "res://assets/materials/mat_court_badminton.tres"))
	if ResourceLoader.exists(mat_path):
		floor_inst.material_override = load(mat_path) as Material
	floor_inst.position = Vector3(0.0, 0.010, 0.0)
	_geometry_root.add_child(floor_inst)

	# Official BWF Badminton Court Lines (behind-the-back orientation!)
	# Outer doubles sidelines (X = +-DOUBLES_HALF_WIDTH) & inner singles sidelines (X = +-SINGLES_HALF_WIDTH)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(lw, 0.008, hl * 2.0 + lw), Vector3(sx * hw, yl, 0.0), line_col, 0.45)
		_add_box(Vector3(lw * 0.75, 0.008, hl * 2.0), Vector3(sx * MatchModeData.SINGLES_HALF_WIDTH, yl, 0.0), line_col, 0.45)

	# In 1v1 Singles, subtly shade the out-of-bounds outer doubles tramlines (2.59..3.05m) so exact BWF boundaries read instantly!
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

	# Glowing BWF Diagonal Service Court Highlight overlay (shown during SERVE phase!)
	_build_serve_box_overlay()

	# Baselines (Z = +-6.7), Long doubles service lines (Z = +-5.94), Short service lines (Z = +-1.98)
	for sz: float in [-1.0, 1.0]:
		_add_box(Vector3(hw * 2.0 + lw, 0.008, lw), Vector3(0.0, yl, sz * hl), line_col, 0.45)
		_add_box(Vector3(hw * 2.0, 0.008, lw * 0.8), Vector3(0.0, yl, sz * 5.94), line_col, 0.45)
		_add_box(Vector3(hw * 2.0, 0.008, lw * 0.8), Vector3(0.0, yl, sz * 1.98), line_col, 0.45)
		# Center service line
		_add_box(Vector3(lw * 0.75, 0.008, hl - 1.98), Vector3(0.0, yl, sz * (1.98 + (hl - 1.98) * 0.5)), line_col, 0.45)

	# Net posts along X at Z = 0.0 (1.55m low BWF net — clear view of opponent!)
	var post_x := hw + 0.16
	_add_cylinder(0.055, net_h + 0.08, Vector3(-post_x, (net_h + 0.08) * 0.5, 0.0), Color(0.14, 0.22, 0.36))
	_add_cylinder(0.055, net_h + 0.08, Vector3(post_x, (net_h + 0.08) * 0.5, 0.0), Color(0.14, 0.22, 0.36))

	# Crisp bright white top tape + black badminton mesh net (76cm tall along X!)
	var net_span := hw * 2.0 + 0.28
	var net_body_h := 0.76
	_add_box(Vector3(net_span, 0.075, 0.055), Vector3(0.0, net_h - 0.035, 0.0), Color(1.0, 1.0, 1.0), 0.35)
	_add_box(Vector3(net_span, 0.030, 0.035), Vector3(0.0, net_h - net_body_h - 0.04, 0.0), Color(0.92, 0.94, 0.98), 0.5)

	var net_quad := QuadMesh.new()
	net_quad.size = Vector2(net_span, net_body_h)
	var net_inst := MeshInstance3D.new()
	net_inst.name = "BadmintonNetMesh"
	net_inst.mesh = net_quad
	var net_mat_path := str(court_cfg.get("net_material", "res://assets/materials/mat_net_mesh.tres"))
	if ResourceLoader.exists(net_mat_path):
		net_inst.material_override = load(net_mat_path) as Material
	net_inst.position = Vector3(0.0, net_h - 0.06 - net_body_h * 0.5, 0.0)
	_geometry_root.add_child(net_inst)

	# Umpire chair + side benches cleanly outside sidelines
	var ref_stand := REF_STAND_SCENE.instantiate() as Node3D
	ref_stand.position = Vector3(-(post_x + 1.0), 0.0, 0.0)
	ref_stand.rotation.y = PI * 0.5
	_geometry_root.add_child(ref_stand)

	for sz: float in [-hl * 0.52, hl * 0.52]:
		var bench := BENCH_SCENE.instantiate() as Node3D
		bench.position = Vector3(hw + 1.85, 0.0, sz)
		bench.rotation.y = -PI * 0.5
		_geometry_root.add_child(bench)

	if cid == "sunset_beach":
		_build_beach_scenery(hw, hl)
	else:
		_build_indoor_gym(hw, hl, cid == "tokyo_night")

	# Populate bleachers, sidelines & umpire stand with lively cheering Chibi spectators!
	_crowd = CrowdManager.new()
	_crowd.name = "StadiumCrowd"
	_geometry_root.add_child(_crowd)
	_crowd.build_for_court(mode, court_cfg)


func _build_indoor_gym(hw: float, hl: float, is_night: bool) -> void:
	var board_col := Color(0.10, 0.18, 0.32) if not is_night else Color(0.07, 0.12, 0.24)
	var trim_col := Color(0.20, 0.90, 0.72) if not is_night else Color(0.96, 0.26, 0.62)
	var wall_low := Color(0.84, 0.68, 0.48) if not is_night else Color(0.14, 0.18, 0.30)
	var wall_high := Color(0.95, 0.93, 0.89) if not is_night else Color(0.10, 0.14, 0.24)
	var seat_a := Color(0.92, 0.34, 0.38) if not is_night else Color(0.18, 0.44, 0.76)
	var seat_b := Color(0.22, 0.58, 0.92) if not is_night else Color(0.84, 0.24, 0.54)

	var perim_x := hw + 3.15
	var perim_z := hl + 4.10

	# Court-side sponsor boards
	_add_box(Vector3(perim_x * 2.2, 0.78, 0.22), Vector3(0.0, 0.39, -perim_z), board_col, 0.55)
	_add_emissive_box(Vector3(perim_x * 2.2, 0.07, 0.26), Vector3(0.0, 0.80, -perim_z), trim_col, 1.3)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(0.22, 0.78, perim_z * 2.2), Vector3(sx * perim_x, 0.39, 0.0), board_col, 0.55)
		_add_emissive_box(Vector3(0.26, 0.07, perim_z * 2.2), Vector3(sx * perim_x, 0.80, 0.0), trim_col, 1.3)

	# Tiered bleachers behind far court & sides
	for tier: int in range(4):
		var ty := 0.55 + float(tier) * 0.68
		var tz := -(perim_z + 1.0 + float(tier) * 1.10)
		var sc := seat_a if tier % 2 == 0 else seat_b
		_add_box(Vector3(perim_x * 2.3, 0.62, 1.0), Vector3(0.0, ty * 0.5, tz), wall_low, 0.78)
		_add_box(Vector3(perim_x * 2.2, 0.16, 0.55), Vector3(0.0, ty + 0.22, tz + 0.14), sc, 0.55)

		var tx := perim_x + 1.0 + float(tier) * 1.10
		for sx: float in [-1.0, 1.0]:
			_add_box(Vector3(1.0, 0.62, perim_z * 2.1), Vector3(sx * tx, ty * 0.5, 0.0), wall_low, 0.78)
			_add_box(Vector3(0.55, 0.16, perim_z * 2.0), Vector3(sx * (tx - 0.14), ty + 0.22, 0.0), sc, 0.55)

	# Enclosed sunlit gym back wall + side walls
	var far_z := -(perim_z + 5.8)
	_add_box(Vector3(perim_x * 4.4, 4.6, 0.4), Vector3(0.0, 2.3, far_z), wall_low, 0.80)
	_add_box(Vector3(perim_x * 4.4, 5.4, 0.4), Vector3(0.0, 7.2, far_z), wall_high, 0.86)
	for sx: float in [-1.0, 1.0]:
		_add_box(Vector3(0.4, 10.0, perim_z * 3.4), Vector3(sx * (perim_x + 5.6), 5.0, 0.0), wall_low, 0.82)

	var win_col := Color(0.90, 0.97, 1.0) if not is_night else Color(0.20, 0.86, 0.96)
	for wx: int in range(-3, 4):
		_add_emissive_box(Vector3(2.3, 1.8, 0.16), Vector3(float(wx) * 3.2, 6.6, far_z + 0.22), win_col, 1.15 if not is_night else 0.9)


func _build_beach_scenery(hw: float, hl: float) -> void:
	_add_box(Vector3(140.0, 0.10, 65.0), Vector3(0.0, -0.18, -(hl + 40.0)), Color(0.08, 0.58, 0.78), 0.28)
	_add_box(Vector3(140.0, 0.12, 1.6), Vector3(0.0, -0.14, -(hl + 8.6)), Color(0.88, 0.95, 0.98), 0.45)

	var palm_mat := StandardMaterial3D.new()
	palm_mat.albedo_texture = PALM_COLORMAP
	palm_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	palm_mat.roughness = 0.74
	for cfg in [
		[PALM_BEND_SCENE, Vector3(-(hw + 4.8), 0.0, -(hl + 3.4)), 0.5, 1.2],
		[PALM_BEND_SCENE, Vector3(hw + 4.8, 0.0, -(hl + 3.2)), -2.3, 1.2],
		[PALM_STRAIGHT_SCENE, Vector3(-(hw + 5.6), 0.0, 0.5), 1.0, 1.15],
		[PALM_STRAIGHT_SCENE, Vector3(hw + 5.6, 0.0, 0.8), -1.0, 1.15],
	]:
		var palm := (cfg[0] as PackedScene).instantiate() as Node3D
		palm.position = cfg[1] as Vector3
		palm.rotation.y = float(cfg[2])
		palm.scale = Vector3.ONE * float(cfg[3])
		_apply_mat(palm, palm_mat)
		_geometry_root.add_child(palm)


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
		_serve_box_root.add_child(bi)
		_serve_box_border_nodes.append(bi)


func set_serve_box_highlight(active: bool, box: Dictionary = {}) -> void:
	if _serve_box_root == null:
		return
	_serve_box_root.visible = active
	if not active or box.is_empty():
		return
	var x_min := float(box["x_min"])
	var x_max := float(box["x_max"])
	var z_min := float(box["z_min"])
	var z_max := float(box["z_max"])
	var bw := absf(x_max - x_min)
	var bl := absf(z_max - z_min)
	var cx := (x_min + x_max) * 0.5
	var cz := (z_min + z_max) * 0.5
	var t := 0.09

	(_serve_box_fill.mesh as PlaneMesh).size = Vector2(bw, bl)
	_serve_box_fill.position = Vector3(cx, 0.023, cz)

	var edges := [
		[Vector3(bw, 0.012, t), Vector3(cx, 0.026, z_min)],
		[Vector3(bw, 0.012, t), Vector3(cx, 0.026, z_max)],
		[Vector3(t, 0.012, bl), Vector3(x_min, 0.026, cz)],
		[Vector3(t, 0.012, bl), Vector3(x_max, 0.026, cz)],
	]
	for i: int in range(4):
		var bm := _serve_box_border_nodes[i].mesh as BoxMesh
		bm.size = edges[i][0]
		_serve_box_border_nodes[i].position = edges[i][1]

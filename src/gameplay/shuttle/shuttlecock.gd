class_name Shuttlecock
extends Node3D

signal grounded(ground_pos: Vector3)
signal net_clipped(pos: Vector3)

const SHUTTLE_MODEL: PackedScene = preload("res://assets/models/shuttle/shuttlecock.glb")
const CHIBI_TOON_SHADER: Shader = preload("res://assets/shaders/chibi_toon.gdshader")
const INK_OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")
const LANDING_SHADER: Shader = preload("res://assets/shaders/landing_ring.gdshader")
const TRAIL_MAX_POINTS: int = 26

var velocity: Vector3 = Vector3.ZERO
var active_in_flight: bool = false
var is_serve_toss: bool = false
var drag_scale: float = 1.0
var last_shot_kind: StringName = &"clear"
var predicted_landing: Vector3 = Vector3.ZERO
var time_to_land: float = 0.0
var predicted_in_bounds: bool = true

var _physics: BadmintonPhysics
var _visual: Node3D
var _smash_aura: MeshInstance3D
var _shadow_mesh: MeshInstance3D
var _landing_quad: MeshInstance3D
var _landing_mat: ShaderMaterial
var _trail_inst: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _core_trail_inst: MeshInstance3D
var _core_trail_mesh: ImmediateMesh
var _trail_points: Array[Vector3] = []
var _trail_color: Color = Color(1.0, 0.56, 0.20)


func configure(p_physics: BadmintonPhysics, racket_cfg: Dictionary) -> void:
	_physics = p_physics
	if _visual == null:
		_build_visuals()
	apply_trail_color(racket_cfg)


func apply_trail_color(racket_cfg: Dictionary) -> void:
	_trail_color = Color.html(str(racket_cfg.get("trail_color", "#ff7828")))


func _build_visuals() -> void:
	_visual = SHUTTLE_MODEL.instantiate() as Node3D
	_visual.name = "ShuttleModel"
	_visual.scale = Vector3.ONE * 0.90
	add_child(_visual)
	_apply_toon_outline(_visual)

	# Fiery comic meteor halo around shuttle during Smash shots (cel alpha so it stays blazing red-orange!)
	var aura_mesh := SphereMesh.new()
	aura_mesh.radius = 0.21
	aura_mesh.height = 0.42
	var aura_mat := StandardMaterial3D.new()
	aura_mat.albedo_color = Color(1.0, 0.34, 0.10, 0.72)
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smash_aura = MeshInstance3D.new()
	_smash_aura.mesh = aura_mesh
	_smash_aura.material_override = aura_mat
	_smash_aura.visible = false
	add_child(_smash_aura)

	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.20
	sh_cyl.bottom_radius = 0.20
	sh_cyl.height = 0.008
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.05, 0.08, 0.14, 0.42)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.mesh = sh_cyl
	_shadow_mesh.material_override = sh_mat
	_shadow_mesh.top_level = true
	add_child(_shadow_mesh)

	var plane := PlaneMesh.new()
	plane.size = Vector2(1.12, 1.12)
	_landing_mat = ShaderMaterial.new()
	_landing_mat.shader = LANDING_SHADER
	_landing_quad = MeshInstance3D.new()
	_landing_quad.mesh = plane
	_landing_quad.material_override = _landing_mat
	_landing_quad.top_level = true
	add_child(_landing_quad)

	_trail_mesh = ImmediateMesh.new()
	var t_mat := StandardMaterial3D.new()
	t_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	t_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	t_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	t_mat.vertex_color_use_as_albedo = true
	_trail_inst = MeshInstance3D.new()
	_trail_inst.mesh = _trail_mesh
	_trail_inst.material_override = t_mat
	_trail_inst.top_level = true
	_trail_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_inst)

	_core_trail_mesh = ImmediateMesh.new()
	var ct_mat := StandardMaterial3D.new()
	ct_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ct_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ct_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ct_mat.vertex_color_use_as_albedo = true
	_core_trail_inst = MeshInstance3D.new()
	_core_trail_inst.mesh = _core_trail_mesh
	_core_trail_inst.material_override = ct_mat
	_core_trail_inst.top_level = true
	_core_trail_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core_trail_inst)


func _apply_toon_outline(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var col := Color(1.0, 1.0, 1.0)
				if orig is StandardMaterial3D:
					col = (orig as StandardMaterial3D).albedo_color
				var outline := ShaderMaterial.new()
				outline.shader = INK_OUTLINE_SHADER
				outline.set_shader_parameter("outline_color", Color(0.07, 0.08, 0.11, 1.0))
				outline.set_shader_parameter("outline_width", 0.012)
				var m := ShaderMaterial.new()
				m.shader = CHIBI_TOON_SHADER
				m.set_shader_parameter("albedo_color", col)
				m.set_shader_parameter("use_texture", false)
				m.next_pass = outline
				mi.set_surface_override_material(s, m)
	for c in node.get_children():
		_apply_toon_outline(c)


func hold_at(pos: Vector3) -> void:
	active_in_flight = false
	is_serve_toss = false
	velocity = Vector3.ZERO
	drag_scale = 1.0
	last_shot_kind = &"clear"
	global_position = pos
	predicted_landing = Vector3(pos.x, 0.0, pos.z)
	time_to_land = 0.0
	_trail_points.clear()
	if _trail_mesh != null:
		_trail_mesh.clear_surfaces()
	if _core_trail_mesh != null:
		_core_trail_mesh.clear_surfaces()
	if _smash_aura != null:
		_smash_aura.visible = false
	if _visual != null:
		_visual.rotation = Vector3(-0.3, 0.0, 0.0)
	_update_helpers()
	_landing_quad.visible = false


func launch_serve_toss(toss_vel: Vector3) -> void:
	velocity = toss_vel
	active_in_flight = true
	is_serve_toss = true
	drag_scale = 0.65
	_trail_points.clear()
	if _smash_aura != null:
		_smash_aura.visible = false


func launch(new_vel: Vector3, shot_kind: StringName, p_drag_scale: float = 1.0) -> void:
	velocity = new_vel
	active_in_flight = true
	is_serve_toss = false
	last_shot_kind = shot_kind
	drag_scale = p_drag_scale
	_trail_points.clear()
	_trail_points.append(global_position)
	if _smash_aura != null:
		_smash_aura.visible = (shot_kind == &"smash")


func step_physics(dt: float, mode: MatchModeData, rules: MatchRules = null) -> void:
	if not active_in_flight:
		_update_helpers()
		return

	var r := _physics.shuttle_radius
	var prev_pos := global_position
	var kh := maxf(0.05, _physics.shuttle_drag_x * drag_scale)
	var ky := maxf(0.05, _physics.shuttle_drag_y * drag_scale)
	var v_term := -_physics.gravity / ky

	velocity.x *= exp(-kh * dt)
	velocity.z *= exp(-kh * dt)
	velocity.y = v_term + (velocity.y - v_term) * exp(-ky * dt)
	var next_pos := prev_pos + velocity * dt

	# Net collision at Z = 0.0 (height = 1.55m)
	var crossed_net := (prev_pos.z > 0.0 and next_pos.z <= 0.0) or (prev_pos.z < 0.0 and next_pos.z >= 0.0)
	var near_net_z := absf(next_pos.z) < (r + _physics.net_thickness * 0.5)
	if (crossed_net or near_net_z) and absf(next_pos.x) <= mode.court_half_width + 0.25:
		var net_top := _physics.net_height
		if next_pos.y < net_top - 0.14:
			var side_sign := 1.0 if prev_pos.z >= 0.0 else -1.0
			next_pos.z = side_sign * (r + _physics.net_thickness * 0.65)
			velocity.z = side_sign * maxf(0.7, absf(velocity.z) * 0.18)
			velocity.x *= 0.55
			velocity.y = minf(velocity.y * 0.35, 1.2)
			net_clipped.emit(next_pos)
		elif next_pos.y <= net_top + r * 0.55:
			velocity.y = maxf(velocity.y, 1.8)
			velocity.z *= 0.60
			next_pos.y = maxf(next_pos.y, net_top + r * 0.5)
			net_clipped.emit(next_pos)

	if next_pos.y <= r:
		next_pos.y = r
		global_position = next_pos
		active_in_flight = false
		velocity = Vector3.ZERO
		_landing_quad.visible = false
		_trail_points.clear()
		_trail_mesh.clear_surfaces()
		_core_trail_mesh.clear_surfaces()
		if _smash_aura != null:
			_smash_aura.visible = false
		_update_helpers()
		grounded.emit(Vector3(next_pos.x, 0.0, next_pos.z))
		return

	global_position = next_pos
	_trail_points.append(global_position)
	if _trail_points.size() > TRAIL_MAX_POINTS:
		_trail_points.pop_front()
	_rebuild_trail()

	if velocity.length_squared() > 0.08:
		var dir := velocity.normalized()
		if absf(dir.y) < 0.98:
			_visual.look_at(global_position + dir, Vector3.UP)
		else:
			_visual.look_at(global_position + dir, Vector3.RIGHT)

	var pred := ShuttleSolver.predict_landing(global_position, velocity, mode, _physics, drag_scale, rules)
	predicted_landing = pred["pos"]
	time_to_land = pred["time"]
	predicted_in_bounds = pred["in_bounds"]
	_update_helpers()


func _rebuild_trail() -> void:
	_trail_mesh.clear_surfaces()
	_core_trail_mesh.clear_surfaces()
	var n := _trail_points.size()
	if n < 2:
		return
	var cam := get_viewport().get_camera_3d()
	var cam_pos := cam.global_position if cam != null else Vector3(0.0, 5.4, 12.1)
	var is_smash := last_shot_kind == &"smash"
	var base_w := 0.30 if is_smash else 0.10
	var tail_col := Color(1.0, 0.24, 0.08) if is_smash else (Color(0.20, 0.94, 0.72) if last_shot_kind == &"drop" else Color(0.95, 0.98, 1.0).lerp(_trail_color, 0.30))
	var head_col := Color(1.0, 0.76, 0.18) if is_smash else tail_col

	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(n):
		var frac := float(i) / float(n - 1)
		var p := _trail_points[i]
		var tang := (_trail_points[min(i + 1, n - 1)] - _trail_points[max(i - 1, 0)]).normalized()
		var to_cam := (cam_pos - p).normalized()
		var side := tang.cross(to_cam)
		side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
		var hw := base_w * pow(frac, 0.85)
		var c := tail_col.lerp(head_col, frac)
		var col := Color(c.r, c.g, c.b, frac * frac * (0.94 if is_smash else 0.45))
		_trail_mesh.surface_set_color(col)
		_trail_mesh.surface_add_vertex(p - side * hw)
		_trail_mesh.surface_set_color(col)
		_trail_mesh.surface_add_vertex(p + side * hw)
	_trail_mesh.surface_end()

	# Hot dazzling white-gold inner core ribbon for blistering Smash visibility!
	if is_smash:
		_core_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in range(n):
			var frac := float(i) / float(n - 1)
			var p := _trail_points[i]
			var tang := (_trail_points[min(i + 1, n - 1)] - _trail_points[max(i - 1, 0)]).normalized()
			var to_cam := (cam_pos - p).normalized()
			var side := tang.cross(to_cam)
			side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
			var hw := 0.12 * frac
			var col := Color(1.0, 0.98, 0.82, frac * frac * 0.96)
			_core_trail_mesh.surface_set_color(col)
			_core_trail_mesh.surface_add_vertex(p - side * hw)
			_core_trail_mesh.surface_set_color(col)
			_core_trail_mesh.surface_add_vertex(p + side * hw)
		_core_trail_mesh.surface_end()


func _update_helpers() -> void:
	var h := maxf(0.0, global_position.y - _physics.shuttle_radius)
	var sh_sc := clampf(1.0 - h * 0.10, 0.35, 1.0)
	_shadow_mesh.global_position = Vector3(global_position.x, 0.020, global_position.z)
	_shadow_mesh.scale = Vector3(sh_sc, 1.0, sh_sc)

	_landing_quad.visible = active_in_flight and not is_serve_toss
	if _landing_quad.visible:
		_landing_quad.global_position = Vector3(predicted_landing.x, 0.026, predicted_landing.z)
		var col := Color(0.18, 0.94, 0.72, 0.95) if predicted_in_bounds else Color(0.98, 0.34, 0.30, 0.95)
		_landing_mat.set_shader_parameter("ring_color", col)
		_landing_mat.set_shader_parameter("progress", clampf(1.0 - (time_to_land / 1.15), 0.0, 1.0))

class_name PlayerUnit
extends Node3D

signal shuttle_struck(player: PlayerUnit, contact_pos: Vector3, new_velocity: Vector3, shot_kind: StringName, drag_scale: float, is_jump_smash: bool)
signal slowmo_requested(scale: float, real_duration: float, zoom_punch: float)
signal jump_smash_launched(player: PlayerUnit, ground_pos: Vector3)
signal jumped(player: PlayerUnit, ground_pos: Vector3, smash_window: bool)
signal landed(player: PlayerUnit)
signal swing_whiffed(player: PlayerUnit)

const DEFAULT_CHARACTER_MODEL: PackedScene = preload("res://assets/models/characters/athlete_yuna.glb")
const RACKET_MODEL: PackedScene = preload("res://assets/models/rackets/racket_pro.glb")
const RACKET_STRINGS_TEX: Texture2D = preload("res://assets/textures/racket_strings.png")
const CHIBI_TOON_SHADER: Shader = preload("res://assets/shaders/chibi_toon.gdshader")
const INK_OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")

const CHARACTER_SCALE: float = 1.06

# Realistic physical racket reach (arm + 0.78m racket = ~1.28m); farther up to 1.95m triggers a visible step-in lunge!
const PHYSICAL_REACH_XZ: float = 1.34
const PHYSICAL_REACH_Y: float = 1.62
const LUNGE_MAX_XZ: float = 2.02
const SWING_WINDUP_NORMAL: float = 0.065
const SWING_WINDUP_SMASH: float = 0.115
const SERVE_TOSS_DURATION: float = 0.16
const SWING_FOLLOW_DURATION: float = 0.26

# 100% identical fair stats for every character — no skills, pure timing & positioning!
var player_id: int = 0
var team: int = 0
var role_index: int = 0
var is_human: bool = false
var outfit_id: String = "blaze_red"

var vel_xz: Vector2 = Vector2.ZERO
var vel_y: float = 0.0
var is_grounded: bool = true
var hit_cooldown: float = 0.0

var _physics: BadmintonPhysics

# Exact Contact-Frame Swing State Machine (NONE -> WINDUP -> FOLLOW_THROUGH)
enum SwingState { NONE, SERVE_TOSS, WINDUP, FOLLOW }
var _swing_state: SwingState = SwingState.NONE
var _swing_elapsed: float = 0.0
var _swing_windup_dur: float = SWING_WINDUP_NORMAL
var _swing_kind: StringName = &"clear"
var _swing_aim_world: Vector2 = Vector2(0.0, -4.0)
var _swing_has_aim: bool = false
var _swing_is_jump_smash: bool = false
var _swing_backhand: bool = false
var _contact_local_target: Vector3 = Vector3(0.32, 0.92, -0.42)

# Visible step-in lunge so racket physically closes short gaps instead of phantom hits!
var _lunge_timer: float = 0.0
var _lunge_vel: Vector2 = Vector2.ZERO

var _visual_root: Node3D
var _chibi_rig: Node3D
var _head_pivot: Node3D
var _torso_pivot: Node3D
var _l_hand: Node3D
var _r_hand: Node3D
var _l_leg: Node3D
var _r_leg: Node3D
var _racket_mount: Node3D

var _face_mat: ShaderMaterial
var _face_tex_normal: Texture2D
var _face_tex_action: Texture2D
var _showing_action_face: bool = false
var _anim_time: float = 0.0
var _in_match_sim: bool = false

var _shadow_disc: MeshInstance3D
var _selection_ring: Node3D
var _aim_reticle: Node3D
var _aim_reticle_mat: StandardMaterial3D


func is_swing_backhand() -> bool:
	return _swing_backhand


func setup(p_id: int, p_team: int, p_role: int, human: bool, p_physics: BadmintonPhysics, outfit_cfg: Dictionary, racket_cfg: Dictionary) -> void:
	player_id = p_id
	team = p_team
	role_index = p_role
	is_human = human
	_physics = p_physics
	outfit_id = str(outfit_cfg.get("id", "blaze_red"))
	_build_visuals(outfit_cfg, racket_cfg)


func _process(delta: float) -> void:
	if _chibi_rig != null and not _in_match_sim:
		_anim_time += delta
		_animate_chibi(delta, 0.0, true)


func _hero_key() -> String:
	match outfit_id:
		"striker_blue":
			return "kai"
		"phantom_black":
			return "hana"
		"sakura_white":
			return "ren"
		_:
			return "yuna"


func _build_visuals(outfit_cfg: Dictionary, racket_cfg: Dictionary) -> void:
	if _visual_root != null:
		_visual_root.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "CharacterRigRoot"
	add_child(_visual_root)

	var model_path := str(outfit_cfg.get("model_path", "res://assets/models/characters/athlete_yuna.glb"))
	var model_scene: PackedScene = load(model_path) as PackedScene if ResourceLoader.exists(model_path) else DEFAULT_CHARACTER_MODEL
	_chibi_rig = model_scene.instantiate() as Node3D
	_chibi_rig.name = "ChibiAthlete"
	_chibi_rig.scale = Vector3.ONE * CHARACTER_SCALE
	_visual_root.add_child(_chibi_rig)

	_head_pivot = _find_node(_chibi_rig, "HeadPivot") as Node3D
	_torso_pivot = _find_node(_chibi_rig, "TorsoPivot") as Node3D
	_l_hand = _find_node(_chibi_rig, "LeftHandPivot") as Node3D
	_r_hand = _find_node(_chibi_rig, "RightHandPivot") as Node3D
	_l_leg = _find_node(_chibi_rig, "LeftLegPivot") as Node3D
	_r_leg = _find_node(_chibi_rig, "RightLegPivot") as Node3D

	var hk := _hero_key()
	var face_n := "res://assets/textures/face_%s.png" % hk
	var face_a := "res://assets/textures/face_%s_action.png" % hk
	var jersey_p := "res://assets/textures/jersey_%s.png" % hk
	_face_tex_normal = load(face_n) as Texture2D if ResourceLoader.exists(face_n) else null
	_face_tex_action = load(face_a) as Texture2D if ResourceLoader.exists(face_a) else _face_tex_normal
	var jersey_tex: Texture2D = load(jersey_p) as Texture2D if ResourceLoader.exists(jersey_p) else null

	_apply_chibi_materials(_chibi_rig, jersey_tex)

	if _r_hand != null:
		_racket_mount = Node3D.new()
		_racket_mount.name = "RacketMount"
		_racket_mount.position = Vector3(0.02, 0.03, -0.04)
		_r_hand.add_child(_racket_mount)

		var racket := RACKET_MODEL.instantiate() as Node3D
		racket.scale = Vector3.ONE * 0.96
		_racket_mount.add_child(racket)
		_apply_racket_materials(racket, racket_cfg)

	_animate_chibi(1.0, 0.0, true)

	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.42
	sh_cyl.bottom_radius = 0.42
	sh_cyl.height = 0.008
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.05, 0.08, 0.14, 0.36)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.mesh = sh_cyl
	_shadow_disc.material_override = sh_mat
	_shadow_disc.position = Vector3(0.0, 0.015, 0.0)
	add_child(_shadow_disc)

	_selection_ring = Node3D.new()
	_selection_ring.position = Vector3(0.0, 0.022, 0.0)
	add_child(_selection_ring)
	var ring_col := Color(0.20, 0.90, 1.0, 0.96) if is_human else (Color(0.24, 0.66, 1.0, 0.84) if team == 0 else Color(0.98, 0.36, 0.56, 0.88))

	var ink_t := TorusMesh.new()
	ink_t.inner_radius = 0.41
	ink_t.outer_radius = 0.55
	var ink_m := StandardMaterial3D.new()
	ink_m.albedo_color = Color(0.07, 0.08, 0.11, 0.92)
	ink_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ink_i := MeshInstance3D.new()
	ink_i.mesh = ink_t
	ink_i.material_override = ink_m
	ink_i.scale = Vector3(1.0, 0.10, 1.0)
	_selection_ring.add_child(ink_i)

	var sel_t := TorusMesh.new()
	sel_t.inner_radius = 0.44
	sel_t.outer_radius = 0.52
	var sel_m := StandardMaterial3D.new()
	sel_m.albedo_color = ring_col
	sel_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sel_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sel_i := MeshInstance3D.new()
	sel_i.mesh = sel_t
	sel_i.material_override = sel_m
	sel_i.scale = Vector3(1.0, 0.14, 1.0)
	sel_i.position.y = 0.004
	_selection_ring.add_child(sel_i)

	# Clean minimalist directional aim reticle on opponent's court (PC desktop only)
	if is_human and PlatformProfile.is_pc():
		_aim_reticle = Node3D.new()
		_aim_reticle.top_level = true
		add_child(_aim_reticle)

		var ret_ink_mat := StandardMaterial3D.new()
		ret_ink_mat.albedo_color = Color(0.06, 0.08, 0.12, 0.90)
		ret_ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ret_ink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		var ink_ring := TorusMesh.new()
		ink_ring.inner_radius = 0.24
		ink_ring.outer_radius = 0.39
		ink_ring.rings = 28
		var ri_inst := MeshInstance3D.new()
		ri_inst.mesh = ink_ring
		ri_inst.material_override = ret_ink_mat
		ri_inst.scale = Vector3(1.0, 0.10, 1.0)
		_aim_reticle.add_child(ri_inst)

		var ret_mat := StandardMaterial3D.new()
		ret_mat.albedo_color = Color(1.0, 0.90, 0.20, 0.96)
		ret_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ret_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_aim_reticle_mat = ret_mat

		var ring := TorusMesh.new()
		ring.inner_radius = 0.27
		ring.outer_radius = 0.35
		ring.rings = 28
		var r_inst := MeshInstance3D.new()
		r_inst.mesh = ring
		r_inst.material_override = ret_mat
		r_inst.scale = Vector3(1.0, 0.14, 1.0)
		r_inst.position.y = 0.004
		_aim_reticle.add_child(r_inst)

		var dot := CylinderMesh.new()
		dot.top_radius = 0.085
		dot.bottom_radius = 0.085
		dot.height = 0.012
		var d_inst := MeshInstance3D.new()
		d_inst.mesh = dot
		d_inst.material_override = ret_mat
		d_inst.position.y = 0.004
		_aim_reticle.add_child(d_inst)


func _find_node(root: Node, target: String) -> Node:
	if root.name == target:
		return root
	for c in root.get_children():
		var f := _find_node(c, target)
		if f != null:
			return f
	return null


func _make_chibi_mat(col: Color, tex: Texture2D = null, outline_w: float = 0.018) -> ShaderMaterial:
	var outline := ShaderMaterial.new()
	outline.shader = INK_OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", Color(0.075, 0.082, 0.115, 1.0))
	outline.set_shader_parameter("outline_width", outline_w)

	var mat := ShaderMaterial.new()
	mat.shader = CHIBI_TOON_SHADER
	mat.set_shader_parameter("albedo_color", col)
	if tex != null:
		mat.set_shader_parameter("albedo_texture", tex)
		mat.set_shader_parameter("use_texture", true)
	else:
		mat.set_shader_parameter("use_texture", false)
	mat.set_shader_parameter("shadow_tint", Color(0.76, 0.74, 0.84, 1.0))
	mat.next_pass = outline
	return mat


func _apply_chibi_materials(node: Node, jersey_tex: Texture2D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var mname := orig.resource_name if orig != null else ""
				var col := Color(1.0, 1.0, 1.0)
				if orig is StandardMaterial3D:
					col = (orig as StandardMaterial3D).albedo_color
				if mname == "ChibiFace":
					_face_mat = _make_chibi_mat(Color(1.0, 1.0, 1.0), _face_tex_normal, 0.020)
					mi.set_surface_override_material(s, _face_mat)
				elif mname == "ChibiJersey":
					mi.set_surface_override_material(s, _make_chibi_mat(Color(1.0, 1.0, 1.0), jersey_tex, 0.019))
				elif mname == "ChibiKneePad":
					mi.set_surface_override_material(s, _make_chibi_mat(col, null, 0.012))
				else:
					mi.set_surface_override_material(s, _make_chibi_mat(col, null, 0.018))
	for c in node.get_children():
		_apply_chibi_materials(c, jersey_tex)


func _apply_racket_materials(node: Node, racket_cfg: Dictionary) -> void:
	var frame_c := Color.html(str(racket_cfg.get("frame_color", "#f24a3a")))
	var accent_c := Color.html(str(racket_cfg.get("accent_color", "#ffd638")))
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				var mname := orig.resource_name if orig != null else ""
				if mname == "RacketStrings":
					var sm := _make_chibi_mat(Color(1.0, 1.0, 1.0), RACKET_STRINGS_TEX, 0.0)
					sm.next_pass = null
					mi.set_surface_override_material(s, sm)
				elif mname == "RacketFrame":
					mi.set_surface_override_material(s, _make_chibi_mat(frame_c, null, 0.012))
				elif mname == "RacketShaft":
					mi.set_surface_override_material(s, _make_chibi_mat(accent_c, null, 0.010))
				else:
					mi.set_surface_override_material(s, _make_chibi_mat(Color(0.14, 0.16, 0.22), null, 0.010))
	for c in node.get_children():
		_apply_racket_materials(c, racket_cfg)


func _set_expression(action_face: bool) -> void:
	if _face_mat == null or _showing_action_face == action_face:
		return
	_showing_action_face = action_face
	var tex := _face_tex_action if action_face else _face_tex_normal
	if tex != null:
		_face_mat.set_shader_parameter("albedo_texture", tex)


func _animate_chibi(dt: float, speed_abs: float, showcase_pose: bool = false) -> void:
	if _chibi_rig == null:
		return
	var k := 1.0 if dt >= 0.5 else (1.0 - exp(-28.0 * dt))
	var t := _anim_time
	var breath := sin(t * 3.0)

	var rig_scale := Vector3.ONE * CHARACTER_SCALE
	var head_rot := Vector3.ZERO
	var torso_rot := Vector3.ZERO
	var l_hand_pos := Vector3(-0.33, 0.58, -0.08)
	var r_hand_pos := Vector3(0.35, 0.62, -0.14)
	var racket_rot := Vector3(-0.42, 0.18, -0.25)
	var l_leg_rot := Vector3.ZERO
	var r_leg_rot := Vector3.ZERO
	var want_action := false

	var side_sign := -1.0 if _swing_backhand else 1.0

	if showcase_pose:
		var bounce := absf(sin(t * 2.6)) * 0.025
		rig_scale = Vector3(1.0 - bounce * 0.6, 1.0 + bounce, 1.0 - bounce * 0.6) * CHARACTER_SCALE
		head_rot = Vector3(0.03 * sin(t * 2.0), 0.07 * sin(t * 1.4), 0.05 * sin(t * 2.4))
		l_hand_pos = Vector3(-0.35, 0.56 + sin(t * 3.0) * 0.03, -0.08)
		r_hand_pos = Vector3(0.36, 0.66 + sin(t * 3.0 + 1.0) * 0.035, -0.16)
		racket_rot = Vector3(-0.26 + sin(t * 2.6) * 0.10, 0.25, -0.32)
		l_leg_rot = Vector3(0.05, 0.0, -0.04)
		r_leg_rot = Vector3(-0.05, 0.0, 0.04)
	elif _swing_state == SwingState.SERVE_TOSS:
		# Smooth underhand badminton serve toss: left hand lifts shuttle while right racket coils back!
		var p := clampf(_swing_elapsed / SERVE_TOSS_DURATION, 0.0, 1.0)
		want_action = true
		torso_rot = Vector3(-0.14, lerpf(-0.28, 0.18, p), 0.0)
		l_hand_pos = Vector3(-0.22, lerpf(0.72, 0.96, p), -0.38)
		r_hand_pos = Vector3(0.36, lerpf(0.38, 0.66, p), lerpf(0.28, -0.38, p))
		racket_rot = Vector3(lerpf(1.25, -0.78, p), 0.12, -0.22)
	elif _swing_state == SwingState.WINDUP:
		# Dynamic windup coiling back & tracking right toward exact shuttle contact height/side!
		var p := clampf(_swing_elapsed / maxf(0.01, _swing_windup_dur), 0.0, 1.0)
		want_action = true
		if _swing_kind == &"smash":
			# Heroic coiled mid-air Jump Smash arch -> whips right into exact shuttle contact!
			rig_scale = Vector3(lerpf(0.86, 0.94, p), lerpf(1.20, 1.08, p), lerpf(0.86, 0.94, p)) * CHARACTER_SCALE
			torso_rot = Vector3(lerpf(0.46, 0.08, p), lerpf(-0.56 * side_sign, -0.14 * side_sign, p), lerpf(-0.10 * side_sign, 0.0, p))
			r_hand_pos = Vector3(0.38 * side_sign, lerpf(1.36, _contact_local_target.y, p), lerpf(0.32, _contact_local_target.z, p))
			racket_rot = Vector3(lerpf(1.42, -0.45, p), 0.14 * side_sign, -0.20 * side_sign)
			l_hand_pos = Vector3(-0.34 * side_sign, lerpf(1.04, 0.86, p), -0.32)
			l_leg_rot = Vector3(-0.82, 0.0, -0.14)
			r_leg_rot = Vector3(-0.56, 0.0, 0.14)
		elif _swing_kind == &"drop":
			torso_rot = Vector3(-0.14, -0.22 * side_sign, 0.0)
			r_hand_pos = Vector3(lerpf(0.36 * side_sign, _contact_local_target.x, p), lerpf(0.96, _contact_local_target.y, p), lerpf(0.12, _contact_local_target.z, p))
			racket_rot = Vector3(lerpf(0.35, -0.82, p), 0.28 * side_sign, -0.18 * side_sign)
		else:
			torso_rot = Vector3(lerpf(0.18, -0.05, p), -0.30 * side_sign, 0.0)
			r_hand_pos = Vector3(lerpf(0.40 * side_sign, _contact_local_target.x, p), lerpf(0.60, _contact_local_target.y, p), lerpf(0.26, _contact_local_target.z, p))
			racket_rot = Vector3(lerpf(0.95, -0.65, p), 0.18 * side_sign, -0.22 * side_sign)
	elif _swing_state == SwingState.FOLLOW:
		# Crisp follow-through sweeping past the body right AFTER racket hits shuttle!
		var p := clampf(_swing_elapsed / SWING_FOLLOW_DURATION, 0.0, 1.0)
		want_action = true
		if _swing_kind == &"smash":
			# Violent whip follow-through slamming downward across the torso!
			rig_scale = Vector3(lerpf(1.12, 1.0, p), lerpf(0.88, 1.0, p), lerpf(1.12, 1.0, p)) * CHARACTER_SCALE
			torso_rot = Vector3(lerpf(-0.46, -0.08, p), lerpf(0.54 * side_sign, 0.0, p), 0.0)
			r_hand_pos = Vector3(lerpf(-0.22 * side_sign, 0.34, p), lerpf(0.38, 0.64, p), lerpf(-0.56, -0.18, p))
			racket_rot = Vector3(lerpf(-2.45, -0.45, p), 0.18, -0.44 * side_sign)
			l_hand_pos = Vector3(-0.42 * side_sign, 0.38, 0.22)
		elif _swing_kind == &"drop":
			torso_rot = Vector3(-0.20, 0.16 * side_sign, 0.0)
			r_hand_pos = Vector3(lerpf(0.10 * side_sign, 0.34, p), lerpf(0.74, 0.64, p), lerpf(-0.44, -0.18, p))
			racket_rot = Vector3(lerpf(-1.35, -0.42, p), 0.30, -0.22)
		else:
			torso_rot = Vector3(lerpf(-0.22, -0.08, p), lerpf(0.32 * side_sign, 0.0, p), 0.0)
			r_hand_pos = Vector3(lerpf(-0.08 * side_sign, 0.34, p), lerpf(1.06, 0.64, p), lerpf(-0.42, -0.18, p))
			racket_rot = Vector3(lerpf(-1.75, -0.42, p), 0.22, -0.24)
	elif not is_grounded:
		# Athletic coiled mid-air stance ready for manual LMB Jump Smash or RMB Jump Drop!
		want_action = true
		rig_scale = Vector3(0.90, 1.14, 0.90) * CHARACTER_SCALE
		torso_rot = Vector3(0.32, -0.34, 0.0)
		r_hand_pos = Vector3(0.36, 1.26, 0.20)
		racket_rot = Vector3(1.18, 0.16, -0.18)
		l_hand_pos = Vector3(-0.36, 0.98, -0.24)
		l_leg_rot = Vector3(-0.76, 0.0, -0.12)
		r_leg_rot = Vector3(-0.52, 0.0, 0.12)
	elif speed_abs > 0.35:
		var s := sin(t * 14.5)
		var hop := absf(s) * 0.045
		rig_scale = Vector3(1.0 - hop * 0.5, 1.0 + hop, 1.0 - hop * 0.5) * CHARACTER_SCALE
		torso_rot = Vector3(-0.16, -s * 0.10, 0.0)
		l_leg_rot = Vector3(s * 0.85, 0.0, 0.0)
		r_leg_rot = Vector3(-s * 0.85, 0.0, 0.0)
		l_hand_pos = Vector3(-0.35, 0.58 + hop, -0.08 - s * 0.18)
		r_hand_pos = Vector3(0.36, 0.66 + hop, -0.18 + s * 0.14)
		racket_rot = Vector3(-0.48 + s * 0.18, 0.22, -0.28)
	else:
		var b := sin(t * 4.0) * 0.02
		rig_scale = Vector3(1.0 + b, 1.0 - b, 1.0 + b) * CHARACTER_SCALE
		torso_rot = Vector3(-0.08, 0.0, 0.0)
		r_hand_pos = Vector3(0.34, 0.66 + breath * 0.025, -0.20)
		racket_rot = Vector3(-0.42 + breath * 0.06, 0.20, -0.26)

	_set_expression(want_action)
	_chibi_rig.scale = _chibi_rig.scale.lerp(rig_scale, k)
	if _head_pivot != null:
		_head_pivot.rotation = _head_pivot.rotation.lerp(head_rot, k)
	if _torso_pivot != null:
		_torso_pivot.rotation = _torso_pivot.rotation.lerp(torso_rot, k)
	if _l_hand != null:
		_l_hand.position = _l_hand.position.lerp(l_hand_pos, k)
	if _r_hand != null:
		_r_hand.position = _r_hand.position.lerp(r_hand_pos, k)
	if _racket_mount != null:
		_racket_mount.rotation = _racket_mount.rotation.lerp(racket_rot, k)
	if _l_leg != null:
		_l_leg.rotation = _l_leg.rotation.lerp(l_leg_rot, k)
	if _r_leg != null:
		_r_leg.rotation = _r_leg.rotation.lerp(r_leg_rot, k)


func reset_to(pos: Vector3) -> void:
	global_position = pos
	vel_xz = Vector2.ZERO
	vel_y = 0.0
	is_grounded = true
	hit_cooldown = 0.0
	_swing_state = SwingState.NONE
	_swing_elapsed = 0.0
	_lunge_timer = 0.0
	_lunge_vel = Vector2.ZERO
	_in_match_sim = true
	_visual_root.rotation = Vector3(0.0, 0.0 if team == 0 else PI, 0.0)
	_animate_chibi(1.0, 0.0, false)


func step_settle(dt: float) -> void:
	# Smoothly finish falling & follow-through animation during point celebration so nobody freezes mid-air!
	_anim_time += dt
	if not is_grounded:
		vel_y -= _physics.player_gravity * dt
		global_position.y += vel_y * dt
		if global_position.y <= 0.0:
			global_position.y = 0.0
			vel_y = 0.0
			is_grounded = true
			landed.emit(self)
	vel_xz = vel_xz.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * dt))
	global_position.x += vel_xz.x * dt
	global_position.z += vel_xz.y * dt
	var sh_sc := clampf(1.0 - global_position.y * 0.14, 0.45, 1.0)
	_shadow_disc.position.y = -global_position.y + 0.016
	_shadow_disc.scale = Vector3(sh_sc, 1.0, sh_sc)
	_selection_ring.position.y = -global_position.y + 0.022
	_animate_chibi(dt, vel_xz.length(), false)


func step_simulation(
	dt: float,
	input: InputFrame,
	shuttle: Shuttlecock,
	mode: MatchModeData,
	rules: MatchRules,
	is_server: bool
) -> void:
	_in_match_sim = true
	_anim_time += dt
	hit_cooldown = maxf(0.0, hit_cooldown - dt)

	# Show live aim reticle on opponent's court for human player (subtle orange-gold glow when shuttle is smashable!)
	if is_human and _aim_reticle != null:
		_aim_reticle.visible = input.has_aim
		if input.has_aim:
			_aim_reticle.global_position = Vector3(input.aim_world.x, 0.028, input.aim_world.y)
			var smash_ready := shuttle.active_in_flight and not shuttle.is_serve_toss and shuttle.global_position.y >= 1.28 and shuttle.global_position.z > -0.3
			var pulse := 1.0 + sin(_anim_time * (11.0 if smash_ready else 4.0)) * (0.11 if smash_ready else 0.04)
			_aim_reticle.scale = Vector3(pulse, 1.0, pulse)
			if _aim_reticle_mat != null:
				_aim_reticle_mat.albedo_color = Color(1.0, 0.46, 0.12, 0.98) if smash_ready else Color(1.0, 0.90, 0.22, 0.94)

	# Pure manual JUMP action (Space on PC): jumps cleanly ONLY — never auto-swings!
	if input.has_action(InputFrame.ACTION_JUMP) and is_grounded and _swing_state == SwingState.NONE:
		vel_y = _physics.jump_velocity * 0.94
		is_grounded = false
		var d_jump := Vector2(shuttle.global_position.x - global_position.x, shuttle.global_position.z - global_position.z).length()
		var smash_window := rules.phase == MatchRules.Phase.RALLY and shuttle.active_in_flight and not shuttle.is_serve_toss and d_jump <= 2.75 and shuttle.global_position.y >= 1.20
		jumped.emit(self, global_position, smash_window)
		if is_human and smash_window:
			slowmo_requested.emit(0.58, 0.34, 1.25)

	# Start swing ONLY on explicit strike click / shot input!
	# When airborne (after pressing Space): LMB = manual JUMP SMASH, RMB = deceptive Jump Drop Slice!
	var want_shot: StringName = &""
	var manual_air_strike := false
	if input.has_action(InputFrame.ACTION_SMASH):
		want_shot = &"smash"
	elif input.has_action(InputFrame.ACTION_DROP):
		want_shot = &"drop"
		manual_air_strike = not is_grounded
	elif input.has_action(InputFrame.ACTION_CLEAR):
		if not is_grounded:
			want_shot = &"smash"
			manual_air_strike = true
		else:
			want_shot = &"clear"

	if want_shot != &"" and _swing_state == SwingState.NONE and hit_cooldown <= 0.0:
		if rules.phase == MatchRules.Phase.SERVE and is_server:
			_begin_serve_toss(want_shot, input, shuttle)
		elif rules.phase == MatchRules.Phase.RALLY:
			_begin_rally_swing(want_shot, input, shuttle, manual_air_strike)

	# Movement (or active physical step-in lunge toward shuttle!)
	if _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - dt)
		vel_xz = _lunge_vel
	else:
		var mv := input.move_xz
		if mv.length() > 1.0:
			mv = mv.normalized()
		var target_vel := mv * _physics.move_speed
		var accel := 26.0 if is_grounded else 13.0
		vel_xz = vel_xz.lerp(target_vel, 1.0 - exp(-accel * dt))

	var was_grounded := is_grounded
	if not is_grounded:
		# Subtle athletic hang-time near jump apex so timing your mid-air LMB smash click feels awesome!
		var grav_mult := 0.68 if absf(vel_y) < 2.2 else 1.0
		vel_y -= _physics.player_gravity * grav_mult * dt

	global_position.x += vel_xz.x * dt
	global_position.z += vel_xz.y * dt
	global_position.y += vel_y * dt

	if global_position.y <= 0.0:
		global_position.y = 0.0
		vel_y = 0.0
		is_grounded = true
		if not was_grounded:
			landed.emit(self)

	var bound_x := mode.court_half_width + 0.85
	var bound_z_far := mode.court_half_length + 0.85
	var net_margin := 0.55
	global_position.x = clampf(global_position.x, -bound_x, bound_x)
	if team == 0:
		global_position.z = clampf(global_position.z, net_margin, bound_z_far)
	else:
		global_position.z = clampf(global_position.z, -bound_z_far, -net_margin)

	var base_yaw := 0.0 if team == 0 else PI
	var lean_yaw := base_yaw - clampf(vel_xz.x * 0.04, -0.35, 0.35) * (1.0 if team == 0 else -1.0)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, lean_yaw, 1.0 - exp(-14.0 * dt))

	var sh_sc := clampf(1.0 - global_position.y * 0.14, 0.45, 1.0)
	_shadow_disc.position.y = -global_position.y + 0.016
	_shadow_disc.scale = Vector3(sh_sc, 1.0, sh_sc)
	_selection_ring.position.y = -global_position.y + 0.022

	# Hold shuttle in left hand before serve toss starts
	if rules.phase == MatchRules.Phase.SERVE and is_server and _swing_state == SwingState.NONE:
		var fz := -1.0 if team == 0 else 1.0
		shuttle.hold_at(global_position + Vector3(-0.22 * (1.0 if team == 0 else -1.0), 0.96, fz * 0.44))

	# Advance exact contact-frame swing state machine!
	_step_swing_machine(dt, shuttle, mode, rules)
	_animate_chibi(dt, vel_xz.length(), false)


func _begin_serve_toss(shot_kind: StringName, input: InputFrame, shuttle: Shuttlecock) -> void:
	_swing_state = SwingState.SERVE_TOSS
	_swing_elapsed = 0.0
	_swing_kind = &"drop" if shot_kind == &"drop" else &"clear"
	_swing_aim_world = input.aim_world
	_swing_has_aim = input.has_aim
	_swing_backhand = false
	_swing_is_jump_smash = false
	# Toss shuttle gently off left hand so player visibly strikes it on the way down!
	var fz := -1.0 if team == 0 else 1.0
	shuttle.launch_serve_toss(Vector3(0.28 * (1.0 if team == 0 else -1.0), 1.95, fz * 0.26))
	if is_human:
		slowmo_requested.emit(0.62, 0.24, 0.30)


func _begin_rally_swing(shot_kind: StringName, input: InputFrame, shuttle: Shuttlecock, manual_air_strike: bool = false) -> void:
	_swing_state = SwingState.WINDUP
	_swing_elapsed = 0.0
	_swing_kind = shot_kind
	_swing_aim_world = input.aim_world
	_swing_has_aim = input.has_aim
	_swing_is_jump_smash = false

	# Determine Forehand (right) vs Backhand (left) relative to player facing!
	var local_sh := to_local(shuttle.global_position)
	var forward_sign := 1.0 if team == 0 else -1.0
	_swing_backhand = (local_sh.x * forward_sign) < -0.15
	_contact_local_target = Vector3(
		clampf(local_sh.x * forward_sign, -0.48, 0.48),
		clampf(shuttle.global_position.y - global_position.y, 0.45, 1.38),
		clampf(local_sh.z * forward_sign, -0.52, -0.22)
	)

	var d_vec := Vector2(shuttle.global_position.x - global_position.x, shuttle.global_position.z - global_position.z)
	var d_flat := d_vec.length()

	# If player manually jumped (Space) and clicked LMB in mid-air -> snappy instant-whip JUMP SMASH!
	if manual_air_strike and shot_kind == &"smash":
		_swing_is_jump_smash = true
		_swing_windup_dur = 0.048 if global_position.y >= 0.35 else 0.072
		if shuttle.active_in_flight and d_flat > PHYSICAL_REACH_XZ * 0.78 and d_flat <= LUNGE_MAX_XZ + 0.22:
			var step_dist := maxf(0.0, d_flat - 0.52)
			_lunge_timer = _swing_windup_dur
			_lunge_vel = d_vec.normalized() * (step_dist / _swing_windup_dur)
		return

	# Manual mid-air Jump Drop slice (Space -> RMB)
	if manual_air_strike and shot_kind == &"drop":
		_swing_windup_dur = 0.048
		return

	# If shuttle is within lunge range, physically step/leap right up to it so racket collides dead-center with cork!
	var smash_range := LUNGE_MAX_XZ + (0.20 if shot_kind == &"smash" else 0.0)
	if shuttle.active_in_flight and d_flat > PHYSICAL_REACH_XZ * 0.78 and d_flat <= smash_range:
		var step_dist := maxf(0.0, d_flat - 0.56)
		var step_dur := SWING_WINDUP_SMASH if shot_kind == &"smash" else 0.10
		_lunge_timer = step_dur
		_lunge_vel = d_vec.normalized() * (step_dist / step_dur)

	# Auto-leap Jump Smash path (used by AI bots & Mobile 1-tap SMASH pad)
	if shot_kind == &"smash" and shuttle.active_in_flight and d_flat <= smash_range and shuttle.global_position.y >= 1.25:
		var high_overhead := shuttle.global_position.y >= 1.55
		_swing_windup_dur = SWING_WINDUP_SMASH if high_overhead else 0.085
		_swing_is_jump_smash = true
		if is_grounded:
			vel_y = _physics.jump_velocity * (1.18 if high_overhead else 0.74)
			is_grounded = false
		jump_smash_launched.emit(self, global_position)
		if is_human:
			if high_overhead:
				slowmo_requested.emit(0.28, 0.44, 1.45)
			else:
				slowmo_requested.emit(0.34, 0.28, 1.05)
	else:
		_swing_windup_dur = SWING_WINDUP_NORMAL


func _step_swing_machine(dt: float, shuttle: Shuttlecock, mode: MatchModeData, rules: MatchRules) -> void:
	if _swing_state == SwingState.NONE:
		return

	_swing_elapsed += dt

	if _swing_state == SwingState.SERVE_TOSS:
		if _swing_elapsed >= SERVE_TOSS_DURATION:
			_execute_serve_contact(shuttle, mode, rules)
			_swing_state = SwingState.FOLLOW
			_swing_elapsed = 0.0
			hit_cooldown = _physics.hit_cooldown
		return

	if _swing_state == SwingState.WINDUP:
		# Track shuttle smoothly into exact contact point right before strings meet cork!
		if shuttle.active_in_flight:
			var local_sh := to_local(shuttle.global_position)
			var fs := 1.0 if team == 0 else -1.0
			_contact_local_target = Vector3(
				clampf(local_sh.x * fs, -0.48, 0.48),
				clampf(shuttle.global_position.y - global_position.y, 0.45, 1.38),
				clampf(local_sh.z * fs, -0.52, -0.22)
			)
		if _swing_elapsed >= _swing_windup_dur:
			_try_rally_contact(shuttle, mode, rules)
			_swing_state = SwingState.FOLLOW
			_swing_elapsed = 0.0
			hit_cooldown = _physics.hit_cooldown
		return

	if _swing_state == SwingState.FOLLOW:
		if _swing_elapsed >= SWING_FOLLOW_DURATION:
			_swing_state = SwingState.NONE
			_swing_elapsed = 0.0


func _resolve_target_xz(mode: MatchModeData, rules: MatchRules, shot_kind: StringName, is_serve: bool) -> Vector2:
	var fwd_z := -1.0 if team == 0 else 1.0
	var rally_w := mode.get_rally_half_width()
	var tx: float
	var tz: float

	if is_serve and not is_human and rules != null:
		# Bots serve strictly inside the official BWF diagonal service box!
		var box := rules.get_valid_serve_box()
		var margin_x := 0.32
		var margin_z := 0.35
		tx = randf_range(float(box["x_min"]) + margin_x, float(box["x_max"]) - margin_x)
		var z_lo := float(box["z_min"]) + margin_z
		var z_hi := float(box["z_max"]) - margin_z
		if shot_kind == &"drop":
			# Short legal serve just past the 1.98m short service line!
			tz = (z_hi - randf_range(0.15, 0.70)) if team == 0 else (z_lo + randf_range(0.15, 0.70))
		else:
			# Deep legal serve inside singles (6.70m) or doubles (5.94m) back service line!
			tz = (z_lo + randf_range(0.20, 0.85)) if team == 0 else (z_hi - randf_range(0.20, 0.85))
		return Vector2(tx, tz)

	if is_human and _swing_has_aim:
		if is_serve:
			# On serve, player's real mouse aim controls landing freely (can ace or fault if outside highlighted BWF box!)
			tx = clampf(_swing_aim_world.x, -MatchModeData.DOUBLES_HALF_WIDTH * 0.96, MatchModeData.DOUBLES_HALF_WIDTH * 0.96)
			var raw_sz := _swing_aim_world.y
			if shot_kind == &"drop":
				tz = clampf(raw_sz, -3.4, -1.65)
			else:
				tz = clampf(raw_sz, -MatchModeData.BACK_BOUNDARY_LINE * 0.96, -1.85)
			return Vector2(tx, tz)

		# Rally shot respects exact Singles (2.59m) vs Doubles (3.05m) sideline bounds!
		tx = clampf(_swing_aim_world.x, -rally_w * 0.94, rally_w * 0.94)
		var raw_z := _swing_aim_world.y
		if shot_kind == &"drop":
			tz = clampf(raw_z, -2.65, -1.05)
		elif shot_kind == &"smash":
			tz = clampf(raw_z, -5.5, -2.2)
		else:
			tz = clampf(minf(raw_z, -4.6), -mode.court_half_length * 0.94, -4.4)
		return Vector2(tx, tz)

	# Bot rally targeting strictly inside Singles (2.59m) vs Doubles (3.05m) sidelines!
	var cross := -signf(global_position.x) if absf(global_position.x) > 0.45 else (1.0 if randf() < 0.5 else -1.0)
	tx = cross * randf_range(0.55, rally_w * 0.84)
	if shot_kind == &"drop":
		tz = fwd_z * randf_range(1.15, 2.05)
	elif shot_kind == &"smash":
		tz = fwd_z * randf_range(2.5, 4.9)
	else:
		tz = fwd_z * randf_range(5.0, mode.court_half_length - 0.38)
	return Vector2(tx, tz)


func _execute_serve_contact(shuttle: Shuttlecock, mode: MatchModeData, rules: MatchRules) -> void:
	var target_xz := _resolve_target_xz(mode, rules, _swing_kind, true)
	var tf := 0.82 if _swing_kind == &"drop" else 1.24
	var contact_pos := shuttle.global_position
	var v := ShuttleSolver.solve_shot_velocity(contact_pos, Vector3(target_xz.x, 0.16, target_xz.y), tf, _physics)
	shuttle_struck.emit(self, contact_pos, v, _swing_kind, 1.0, false)


func _try_rally_contact(shuttle: Shuttlecock, mode: MatchModeData, rules: MatchRules) -> void:
	if rules.phase != MatchRules.Phase.RALLY or not shuttle.active_in_flight:
		swing_whiffed.emit(self)
		return

	# BWF Law 13.3.8: cannot double-hit shuttle your own team just struck!
	if rules.last_hitter_team == team:
		swing_whiffed.emit(self)
		return

	# BWF Law 11.4 (Doubles): on serve reception, only the diagonal receiver may return the serve!
	if mode.is_doubles() and rules.is_serve_flight and team != rules.serving_team and role_index != rules.receiving_role:
		swing_whiffed.emit(self)
		return

	# STRICT PHYSICAL RACKET CONTACT CHECK — no phantom telekinetic hits from across the court!
	var d_flat := Vector2(shuttle.global_position.x - global_position.x, shuttle.global_position.z - global_position.z).length()
	var racket_center_y := global_position.y + (1.52 if not is_grounded else 1.05)
	var dy := absf(shuttle.global_position.y - racket_center_y)
	var max_xz := PHYSICAL_REACH_XZ + (0.28 if _swing_is_jump_smash else 0.0)
	var max_y := PHYSICAL_REACH_Y + (0.35 if _swing_is_jump_smash else 0.0)
	if d_flat > max_xz or dy > max_y:
		swing_whiffed.emit(self)
		return

	var shot := _swing_kind
	var drag_sc := 1.0
	var tf := 1.20
	var target_y := 0.16
	var is_jump := _swing_is_jump_smash

	if shot == &"smash":
		var can_smash := (is_jump and shuttle.global_position.y >= 1.05) or shuttle.global_position.y >= 1.28
		if can_smash:
			# Blistering steep downward smash into the opponent's floor!
			tf = 0.27 if is_jump else 0.36
			drag_sc = 0.56 if is_jump else 0.74
			target_y = 0.08 if is_jump else 0.10
		else:
			shot = &"drive"
			is_jump = false
			tf = 0.56
	elif shot == &"drop":
		# Mid-air Jump Drop slices even sharper and tighter over the net tape!
		tf = 0.60 if not is_grounded else (0.70 if shuttle.global_position.y >= 1.6 else 0.84)
	else:
		tf = 1.22

	_swing_kind = shot
	var target_xz := _resolve_target_xz(mode, rules, shot, false)
	var contact_pos := shuttle.global_position
	var v := ShuttleSolver.solve_shot_velocity(contact_pos, Vector3(target_xz.x, target_y, target_xz.y), tf, _physics, drag_sc)

	# Net clearance check: smooth arc for clears/drops, razor-thin tape skim for high Jump Smashes!
	if absf(contact_pos.z) > 0.3:
		var t_net := clampf(absf(contact_pos.z) / maxf(absf(target_xz.y - contact_pos.z), 0.5), 0.1, 0.85) * tf
		var ky := _physics.shuttle_drag_y * drag_sc
		var v_term := -_physics.gravity / ky
		var y_net := contact_pos.y + ((v.y - v_term) / ky) * (1.0 - exp(-ky * t_net)) + v_term * t_net
		var min_clear := (_physics.net_height + 0.11) if shot == &"smash" else (_physics.net_height + 0.30)
		if (shot != &"smash" or contact_pos.y >= 1.65) and y_net < min_clear:
			var boost := (min_clear + 0.06 - y_net) * ky / maxf(1.0 - exp(-ky * t_net), 0.1)
			v.y += boost

	shuttle_struck.emit(self, contact_pos, v, shot, drag_sc, is_jump)

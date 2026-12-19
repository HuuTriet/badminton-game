class_name MenuBackdrop3D
extends Node3D

# Clean sunlit 3D Badminton Arena showcasing a randomly picked Chibi athlete + equipped racket!
const COURT_SCENE: PackedScene = preload("res://src/gameplay/court/court_arena.tscn")
const PLAYER_SCENE: PackedScene = preload("res://src/gameplay/player/player_unit.tscn")
const SHUTTLE_SCENE: PackedScene = preload("res://src/gameplay/shuttle/shuttlecock.tscn")

var _court: CourtArena
var _hero: PlayerUnit
var _shuttle: Shuttlecock
var _camera: Camera3D
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _mode: StringName = &"title"
var _time: float = 0.0
var _display_outfit_id: String = ""


func _ready() -> void:
	var pool: Array[String] = ["blaze_red", "striker_blue", "phantom_black", "sakura_white"]
	_display_outfit_id = pool[randi() % pool.size()]
	_setup_env()
	_court = COURT_SCENE.instantiate() as CourtArena
	add_child(_court)

	_shuttle = SHUTTLE_SCENE.instantiate() as Shuttlecock
	add_child(_shuttle)
	_shuttle.configure(CatalogDB.physics, CatalogDB.get_racket(ProfileStore.get_equipped_racket_id()))

	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.current = true
	add_child(_camera)
	refresh_loadout()


func set_framing(mode: StringName) -> void:
	_mode = mode
	_snap_framing()


func _snap_framing() -> void:
	if _hero != null:
		if _mode == &"locker":
			_hero.position = Vector3(-1.15, 0.0, 2.55)
			_hero.rotation.y = PI + 0.24
		else:
			_hero.position = Vector3(1.10, 0.0, 2.65)
			_hero.rotation.y = PI - 0.24
	if _camera != null:
		if _mode == &"locker":
			_camera.global_position = Vector3(0.05, 1.22, 5.85)
			_camera.look_at(Vector3(-0.30, 0.72, 2.55), Vector3.UP)
		else:
			_camera.global_position = Vector3(-0.42, 1.62, 6.20)
			_camera.look_at(Vector3(0.45, 0.80, 1.40), Vector3.UP)


func refresh_loadout() -> void:
	var mode_data := CatalogDB.build_mode_data(&"1v1")
	var court_cfg := CatalogDB.get_court(ProfileStore.get_equipped_court_id())
	var racket_cfg := CatalogDB.get_racket(ProfileStore.get_equipped_racket_id())
	var outfit_cfg := CatalogDB.get_outfit(_display_outfit_id)

	_apply_sky(str(court_cfg.get("id", "indoor_maple")), court_cfg)
	_court.rebuild(mode_data, court_cfg, CatalogDB.physics)
	_shuttle.apply_trail_color(racket_cfg)

	if _hero != null:
		_hero.queue_free()
	_hero = PLAYER_SCENE.instantiate() as PlayerUnit
	add_child(_hero)
	_hero.setup(0, 0, 0, false, CatalogDB.physics, outfit_cfg, racket_cfg)
	_snap_framing()


func _setup_env() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.58, 0.94)
	sky_mat.sky_horizon_color = Color(0.74, 0.88, 0.98)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.90, 0.93, 0.98)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78
	env.glow_enabled = false
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.97, 0.92)
	_sun.light_energy = 0.86
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
	add_child(_sun)


func _apply_sky(cid: String, court_cfg: Dictionary) -> void:
	var sm := _world_env.environment.sky.sky_material as ProceduralSkyMaterial
	if cid == "tokyo_night":
		sm.sky_top_color = Color(0.05, 0.08, 0.18)
		sm.sky_horizon_color = Color(0.14, 0.22, 0.42)
	elif cid == "sunset_beach":
		sm.sky_top_color = Color(0.24, 0.62, 0.98)
		sm.sky_horizon_color = Color(0.98, 0.80, 0.58)
	else:
		sm.sky_top_color = Color(0.26, 0.58, 0.94)
		sm.sky_horizon_color = Color(0.74, 0.88, 0.98)
	_world_env.environment.ambient_light_energy = float(court_cfg.get("ambient_energy", 0.44))
	_sun.light_energy = float(court_cfg.get("sun_energy", 0.86))


func _process(delta: float) -> void:
	_time += delta
	if _hero != null:
		if _mode == &"locker":
			_hero.position.x = lerpf(_hero.position.x, -1.15, 1.0 - exp(-8.0 * delta))
			_hero.rotation.y = PI + 0.24 + sin(_time * 0.65) * 0.24
		else:
			_hero.position.x = lerpf(_hero.position.x, 1.10, 1.0 - exp(-8.0 * delta))
			_hero.rotation.y = PI - 0.24 + sin(_time * 0.55) * 0.16

		var sp := _hero.position + Vector3(0.56, 1.12 + absf(sin(_time * 3.0)) * 0.26, 0.10)
		_shuttle.hold_at(sp)
		_shuttle.rotate_y(delta * 1.8)
		if _court != null:
			_court.step_crowd(delta, sp, 1)

	var desired_cam := Vector3(0.05, 1.22, 5.85) if _mode == &"locker" else Vector3(-0.42 + sin(_time * 0.30) * 0.18, 1.62, 6.20)
	var desired_look := Vector3(-0.30, 0.72, 2.55) if _mode == &"locker" else Vector3(0.45, 0.80, 1.40)
	_camera.global_position = _camera.global_position.lerp(desired_cam, 1.0 - exp(-6.0 * delta))
	_camera.look_at(desired_look, Vector3.UP)

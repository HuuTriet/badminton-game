extends Node

# Autoload: CatalogDB (hydrated from PostgreSQL catalog tables via GET /v1/catalog)
signal catalog_synced

const PHYSICS_PATH := "res://data/tuning/default_physics.tres"

var is_synced_from_sql: bool = false
var outfits: Dictionary = {}
var outfit_order: Array[String] = []
var rackets: Dictionary = {}
var racket_order: Array[String] = []
var courts: Dictionary = {}
var court_order: Array[String] = []
var modes: Dictionary = {}
var mode_order: Array[String] = []
var physics: BadmintonPhysics


func _ready() -> void:
	physics = load(PHYSICS_PATH) as BadmintonPhysics
	_load_fallback_defaults()


func sync_from_backend() -> bool:
	var res := await BackendClient.fetch_catalog()
	if not res["ok"]:
		is_synced_from_sql = false
		return false
	var payload: Dictionary = res["data"]
	_ingest_list(payload.get("outfits", []), outfits, outfit_order)
	_ingest_list(payload.get("rackets", []), rackets, racket_order)
	_ingest_list(payload.get("courts", []), courts, court_order)
	_ingest_list(payload.get("modes", []), modes, mode_order)
	is_synced_from_sql = true
	catalog_synced.emit()
	return true


func _ingest_list(items: Array, out_map: Dictionary, out_order: Array[String]) -> void:
	if items.is_empty():
		return
	out_map.clear()
	out_order.clear()
	for entry_v in items:
		if entry_v is Dictionary:
			var item := entry_v as Dictionary
			var id := str(item.get("id", ""))
			if id != "":
				out_map[id] = item
				out_order.append(id)


func _load_fallback_defaults() -> void:
	# Sunny Yuna is Lead Starter Hero #1 for Badminton Mobile!
	_ingest_list([
		{
			"id": "blaze_red", "display_name": "Sunny Yuna", "rarity": "starter", "price_coins": 0,
			"model_path": "res://assets/models/characters/athlete_yuna.glb",
			"preview_texture": "res://assets/textures/portrait_sunny_yuna.jpg",
		},
		{
			"id": "striker_blue", "display_name": "Striker Kai", "rarity": "starter", "price_coins": 0,
			"model_path": "res://assets/models/characters/athlete_kai.glb",
			"preview_texture": "res://assets/textures/portrait_striker_kai.jpg",
		},
		{
			"id": "phantom_black", "display_name": "Phantom Hana", "rarity": "rare", "price_coins": 250,
			"model_path": "res://assets/models/characters/athlete_hana.glb",
			"preview_texture": "res://assets/textures/portrait_phantom_hana.jpg",
		},
		{
			"id": "sakura_white", "display_name": "Iron Ren", "rarity": "epic", "price_coins": 400,
			"model_path": "res://assets/models/characters/athlete_ren.glb",
			"preview_texture": "res://assets/textures/portrait_iron_ren.jpg",
		},
	], outfits, outfit_order)

	_ingest_list([
		{
			"id": "solar_flame", "display_name": "Solar Flame Pro", "rarity": "starter", "price_coins": 0,
			"model_path": "res://assets/models/rackets/racket_pro.glb",
			"preview_texture": "res://assets/textures/preview_racket_solar.png",
			"frame_color": "#f24a3a", "accent_color": "#ffd638", "trail_color": "#ff7828",
		},
		{
			"id": "aero_swift", "display_name": "Aero Swift 100", "rarity": "starter", "price_coins": 0,
			"model_path": "res://assets/models/rackets/racket_pro.glb",
			"preview_texture": "res://assets/textures/preview_racket_aero.png",
			"frame_color": "#18aefc", "accent_color": "#f8fcff", "trail_color": "#28dcff",
		},
		{
			"id": "phantom_carbon", "display_name": "Phantom Carbon X", "rarity": "rare", "price_coins": 200,
			"model_path": "res://assets/models/rackets/racket_pro.glb",
			"preview_texture": "res://assets/textures/preview_racket_phantom.png",
			"frame_color": "#202836", "accent_color": "#18ecc0", "trail_color": "#1ceec4",
		},
		{
			"id": "dragon_gold", "display_name": "Dragon Gold 99", "rarity": "epic", "price_coins": 500,
			"model_path": "res://assets/models/rackets/racket_pro.glb",
			"preview_texture": "res://assets/textures/preview_racket_gold.png",
			"frame_color": "#f6bc22", "accent_color": "#fff4c0", "trail_color": "#ffd842",
		},
	], rackets, racket_order)

	_ingest_list([
		{
			"id": "indoor_maple", "display_name": "BWF Maple Arena", "rarity": "starter", "price_coins": 0,
			"floor_material": "res://assets/materials/mat_court_badminton.tres",
			"net_material": "res://assets/materials/mat_net_mesh.tres",
			"preview_texture": "res://assets/textures/court_badminton_green.png",
			"surround_color": "#d4a46a", "line_color": "#ffffff",
			"ambient_energy": 0.44, "sun_energy": 0.86,
		},
		{
			"id": "sunset_beach", "display_name": "Sunset Beach Open", "rarity": "starter", "price_coins": 0,
			"floor_material": "res://assets/materials/mat_court_beach.tres",
			"net_material": "res://assets/materials/mat_net_mesh.tres",
			"preview_texture": "res://assets/textures/court_beach_sand_albedo.png",
			"surround_color": "#c4944e", "line_color": "#ffffff",
			"ambient_energy": 0.40, "sun_energy": 0.78,
		},
		{
			"id": "tokyo_night", "display_name": "Tokyo Neon Hall", "rarity": "rare", "price_coins": 300,
			"floor_material": "res://assets/materials/mat_court_night.tres",
			"net_material": "res://assets/materials/mat_net_mesh.tres",
			"preview_texture": "res://assets/textures/court_tokyo_night_albedo.png",
			"surround_color": "#13223b", "line_color": "#42f0ff",
			"ambient_energy": 0.36, "sun_energy": 0.72,
		},
	], courts, court_order)

	_ingest_list([
		{"id": "1v1", "display_name": "1v1 Đơn", "players_per_team": 1, "court_half_length": 6.7, "court_half_width": 3.05, "points_to_win": 21, "win_by_margin": 2},
		{"id": "2v2", "display_name": "2v2 Đôi", "players_per_team": 2, "court_half_length": 6.7, "court_half_width": 3.05, "points_to_win": 21, "win_by_margin": 2},
	], modes, mode_order)


func get_outfit(id: String) -> Dictionary:
	return outfits.get(id, outfits.get("blaze_red", {}))


func get_racket(id: String) -> Dictionary:
	return rackets.get(id, rackets.get("solar_flame", {}))


func get_court(id: String) -> Dictionary:
	return courts.get(id, courts.get("indoor_maple", {}))


func build_mode_data(mode_id: StringName) -> MatchModeData:
	var raw: Dictionary = modes.get(String(mode_id), modes.get("1v1", {}))
	var m := MatchModeData.new()
	m.mode_id = StringName(str(raw.get("id", "1v1")))
	m.display_name = str(raw.get("display_name", "1v1 Đơn"))
	m.players_per_team = int(raw.get("players_per_team", 1))
	m.court_half_length = MatchModeData.BACK_BOUNDARY_LINE
	m.court_half_width = MatchModeData.DOUBLES_HALF_WIDTH
	# Always enforce official BWF 21-point / deuce / 30-cap / Best-of-3 rules!
	m.points_to_win = 21
	m.win_by_margin = 2
	m.max_point_cap = 30
	m.sets_to_win = 2
	return m

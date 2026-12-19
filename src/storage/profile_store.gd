extends Node

# Autoload: ProfileStore — backed by PostgreSQL 16 via FastAPI (:8001).
signal profile_updated
signal status_changed(status_text: String, online: bool)

var is_online: bool = false
var connection_status: String = "CONNECTING TO POSTGRESQL..."
var data: Dictionary = {
	"player_id": "",
	"display_name": "YunaPlayer",
	"level": 1,
	"xp": 0,
	"coins": 600,
	"mmr": 1000,
	"stats": {"matches_played": 0, "wins": 0, "losses": 0, "smashes": 0, "drops": 0},
	"equipped": {"outfit_id": "blaze_red", "racket_id": "solar_flame", "court_id": "indoor_maple"},
	"unlocked": {
		"outfits": ["blaze_red", "striker_blue"],
		"rackets": ["solar_flame", "aero_swift"],
		"courts": ["indoor_maple", "sunset_beach"],
	},
}

var _match_smashes: int = 0
var _match_drops: int = 0
var _match_start_unix: int = 0


func _ready() -> void:
	call_deferred("sync_from_server")


func sync_from_server() -> void:
	_set_status("CONNECTING TO DB...", false)
	var cat_ok := await CatalogDB.sync_from_backend()
	var auth_res := await BackendClient.authenticate_guest(UserSettings.device_id, str(data.get("display_name", "YunaPlayer")))
	if auth_res["ok"] and cat_ok:
		data = auth_res["data"].get("profile", data)
		_set_status("DB ONLINE (PostgreSQL 16 + Redis)", true)
		profile_updated.emit()
	else:
		_set_status("OFFLINE (Start Docker Compose)", false)
		profile_updated.emit()


func _set_status(text: String, online: bool) -> void:
	connection_status = text
	is_online = online
	status_changed.emit(text, online)


func get_equipped_outfit_id() -> String:
	return str(data.get("equipped", {}).get("outfit_id", "blaze_red"))


func get_equipped_racket_id() -> String:
	return str(data.get("equipped", {}).get("racket_id", "solar_flame"))


func get_equipped_court_id() -> String:
	return str(data.get("equipped", {}).get("court_id", "indoor_maple"))


func owns_item(category: String, item_id: String) -> bool:
	var list: Array = data.get("unlocked", {}).get(category, [])
	return list.has(item_id)


func unlock_and_equip(category: String, item_id: String, _price: int) -> void:
	if not is_online:
		return
	var res: Dictionary
	if owns_item(category, item_id):
		res = await BackendClient.equip_item(category, item_id)
	else:
		res = await BackendClient.purchase_item(category, item_id)
	if res["ok"]:
		data = res["data"]
		profile_updated.emit()


func reset_match_telemetry() -> void:
	_match_smashes = 0
	_match_drops = 0
	_match_start_unix = int(Time.get_unix_time_from_system())


func record_shot(kind: StringName) -> void:
	if kind == &"smash":
		_match_smashes += 1
	elif kind == &"drop":
		_match_drops += 1


func record_match_result(mode_id: String, court_id: String, score_a: int, score_b: int, won: bool) -> void:
	if not is_online:
		return
	var dur := maxi(1, int(Time.get_unix_time_from_system()) - _match_start_unix)
	var res := await BackendClient.report_match(mode_id, court_id, score_a, score_b, won, _match_smashes, _match_drops, dur)
	if res["ok"]:
		data = res["data"]
		profile_updated.emit()

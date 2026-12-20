extends Node

# Autoload: ProfileStore — backed by PostgreSQL 16 via FastAPI (:8001), with seamless local offline persistence & Achievements!
signal profile_updated
signal status_changed(status_text: String, online: bool)
signal achievement_unlocked(ach: Dictionary)

const OFFLINE_SAVE_PATH := "user://badminton_offline_profile.json"

const ACHIEVEMENT_DEFS: Array[Dictionary] = [
	{"id": "first_win", "title": "Chiến Thắng Đầu Tiên", "desc": "Giành chiến thắng trận cầu lông đầu tiên.", "reward_coins": 150, "icon": "🏅"},
	{"id": "smash_master", "title": "Vua Đập Cầu", "desc": "Thực hiện tổng cộng 10 cú Smash uy lực.", "reward_coins": 200, "icon": "💥"},
	{"id": "rally_king", "title": "Bền Bỉ Vô Song", "desc": "Đạt chuỗi 10 lần chạm cầu liên tiếp trong 1 pha cầu.", "reward_coins": 200, "icon": "🔥"},
	{"id": "skill_unleashed", "title": "Khai Phá Tuyệt Kỹ", "desc": "Tung ra 1 Tuyệt Kỹ Siêu Đẳng trong trận đấu.", "reward_coins": 150, "icon": "⚡"},
	{"id": "clutch_hero", "title": "Phản Đòn Đỉnh Cao", "desc": "Đỡ thành công Tuyệt Kỹ đối thủ trong trận đấu.", "reward_coins": 250, "icon": "🛡️"},
	{"id": "cup_champion", "title": "Nhà Vô Địch Grand Slam", "desc": "Đoạt Cúp Vô Địch Giải Đấu 8 Cao Thủ.", "reward_coins": 400, "icon": "🏆"},
	{"id": "online_warrior", "title": "Chiến Binh Online PvP", "desc": "Tham gia một trận đấu PvP trực tuyến 60Hz.", "reward_coins": 250, "icon": "🌐"},
	{"id": "speed_demon", "title": "Siêu Thanh 400 KM/H", "desc": "Thực hiện cú đập hoặc Tuyệt Kỹ đạt tốc độ từ 400 KM/H trở lên.", "reward_coins": 200, "icon": "🚀"},
	{"id": "clash_legend", "title": "Phản Tuyệt Kỹ Huyền Thoại", "desc": "Dùng Tuyệt Kỹ đánh phản trực tiếp Tuyệt Kỹ của đối thủ!", "reward_coins": 300, "icon": "⚔️"},
]


static func get_rank_tier(mmr: int) -> Dictionary:
	if mmr >= 1900:
		return {"name": "ĐẠI CAO THỦ", "badge": "👑 ĐẠI CAO THỦ", "color": Color(1.00, 0.78, 0.16)}
	if mmr >= 1650:
		return {"name": "KIM CƯƠNG", "badge": "💠 KIM CƯƠNG", "color": Color(0.56, 0.68, 1.00)}
	if mmr >= 1400:
		return {"name": "BẠCH KIM", "badge": "💎 BẠCH KIM", "color": Color(0.20, 0.94, 0.98)}
	if mmr >= 1200:
		return {"name": "VÀNG", "badge": "🥇 VÀNG", "color": Color(1.00, 0.84, 0.28)}
	if mmr >= 1050:
		return {"name": "BẠC", "badge": "🥈 BẠC", "color": Color(0.84, 0.90, 0.96)}
	return {"name": "ĐỒNG", "badge": "🥉 ĐỒNG", "color": Color(0.90, 0.58, 0.34)}

var is_online: bool = false
var connection_status: String = "CONNECTING TO POSTGRESQL..."
var data: Dictionary = {
	"player_id": "",
	"display_name": "YunaPlayer",
	"level": 1,
	"xp": 0,
	"coins": 1500,
	"mmr": 1000,
	"stats": {"matches_played": 0, "wins": 0, "losses": 0, "smashes": 0, "drops": 0, "trophies": 0, "peak_speed_kmh": 0},
	"achievements": {},
	"equipped": {"outfit_id": "blaze_red", "racket_id": "solar_flame", "court_id": "christmas_concert"},
	"unlocked": {
		"outfits": [
			"blaze_red", "striker_blue", "phantom_black", "sakura_white",
			"frost_yuki", "volt_raiden", "sakura_mei", "viper_jin", "nova_sora", "emperor_kuro",
		],
		"rackets": [
			"solar_flame", "aero_swift", "phantom_carbon", "dragon_gold",
			"glacier_edge", "plasma_volt", "sakura_bloom", "imperial_phoenix",
		],
		"courts": [
			"christmas_concert", "indoor_maple", "sunset_beach", "tokyo_night", "kyoto_sakura", "cyber_dome",
		],
	},
}

var _match_smashes: int = 0
var _match_drops: int = 0
var _match_start_unix: int = 0


func _ready() -> void:
	_load_offline_profile()
	_ensure_expanded_defaults()
	call_deferred("sync_from_server")


func _ensure_expanded_defaults() -> void:
	if not data.has("achievements") or not (data["achievements"] is Dictionary):
		data["achievements"] = {}
	var stats: Dictionary = data.get("stats", {})
	if not stats.has("trophies"):
		stats["trophies"] = 0
	if not stats.has("peak_speed_kmh"):
		stats["peak_speed_kmh"] = 0
	data["stats"] = stats
	# Guarantee all 10 Heroes & 5 Arenas are immediately playable offline while preserving earned coins/stats!
	var unlocked: Dictionary = data.get("unlocked", {})
	var o_list: Array = unlocked.get("outfits", [])
	for oid: String in HeroSkillDB.HERO_ORDER:
		if not o_list.has(oid):
			o_list.append(oid)
	unlocked["outfits"] = o_list
	var c_list: Array = unlocked.get("courts", [])
	for cid: String in ["christmas_concert", "indoor_maple", "sunset_beach", "tokyo_night", "kyoto_sakura", "cyber_dome"]:
		if not c_list.has(cid):
			c_list.append(cid)
	unlocked["courts"] = c_list
	# One-time Winter Concert Edition showcase: auto-equip Christmas Concert Dome on first v2.4 boot!
	if not bool(data.get("xmas_concert_featured_v24", false)):
		data["xmas_concert_featured_v24"] = true
		var eq_c: Dictionary = data.get("equipped", {})
		eq_c["court_id"] = "christmas_concert"
		data["equipped"] = eq_c
	var r_list: Array = unlocked.get("rackets", [])
	for rid: String in ["solar_flame", "aero_swift", "glacier_edge", "plasma_volt", "sakura_bloom", "imperial_phoenix"]:
		if not r_list.has(rid):
			r_list.append(rid)
	unlocked["rackets"] = r_list
	data["unlocked"] = unlocked


func _load_offline_profile() -> void:
	if not FileAccess.file_exists(OFFLINE_SAVE_PATH):
		return
	var f := FileAccess.open(OFFLINE_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text().strip_edges()
	if txt == "":
		return
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d := parsed as Dictionary
		for k: String in ["display_name", "level", "xp", "coins", "mmr", "stats", "achievements", "equipped", "unlocked", "xmas_concert_featured_v24"]:
			if d.has(k):
				data[k] = d[k]


func _save_offline_profile() -> void:
	var tmp_path := OFFLINE_SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(OFFLINE_SAVE_PATH))


func sync_from_server() -> void:
	_set_status("CONNECTING TO CLOUD...", false)
	var auth_res := await BackendClient.authenticate_guest(UserSettings.device_id, str(data.get("display_name", "YunaPlayer")))
	if auth_res["ok"]:
		var srv_profile: Dictionary = auth_res["data"].get("profile", {})
		# Preserve higher local progression & merge smoothly with Cloud MMR/Leaderboard!
		data["player_id"] = str(srv_profile.get("player_id", data.get("player_id", "")))
		if int(srv_profile.get("mmr", 1000)) > int(data.get("mmr", 1000)):
			data["mmr"] = int(srv_profile["mmr"])
		_ensure_expanded_defaults()
		_save_offline_profile()
		_set_status("ONLINE CLOUD SYNC", true)
		profile_updated.emit()
	else:
		_set_status("OFFLINE (Chế độ lưu máy)", false)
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


func unlock_and_equip(category: String, item_id: String, price: int) -> void:
	# Always apply immediately & synchronously so Lobby Hero Switcher & Online Loadout Sync NEVER lag by 1 click!
	var was_owned := owns_item(category, item_id)
	var unlocked: Dictionary = data.get("unlocked", {})
	var list: Array = unlocked.get(category, [])
	if not list.has(item_id):
		var cur_coins := int(data.get("coins", 0))
		if cur_coins < price:
			return
		data["coins"] = cur_coins - price
		list.append(item_id)
		unlocked[category] = list
		data["unlocked"] = unlocked

	var eq: Dictionary = data.get("equipped", {})
	match category:
		"outfits":
			eq["outfit_id"] = item_id
		"rackets":
			eq["racket_id"] = item_id
		"courts":
			eq["court_id"] = item_id
	data["equipped"] = eq
	_save_offline_profile()
	profile_updated.emit()

	if is_online:
		_sync_locker_to_backend(category, item_id, was_owned)


func _sync_locker_to_backend(category: String, item_id: String, was_owned: bool) -> void:
	if was_owned:
		await BackendClient.equip_item(category, item_id)
	else:
		await BackendClient.purchase_item(category, item_id)


func unlock_achievement(ach_id: String) -> bool:
	var achs: Dictionary = data.get("achievements", {})
	if bool(achs.get(ach_id, false)):
		return false
	for def: Dictionary in ACHIEVEMENT_DEFS:
		if str(def["id"]) == ach_id:
			achs[ach_id] = true
			data["achievements"] = achs
			var reward := int(def.get("reward_coins", 100))
			data["coins"] = int(data.get("coins", 0)) + reward
			_save_offline_profile()
			achievement_unlocked.emit(def)
			profile_updated.emit()
			return true
	return false


func get_achievements_status() -> Array[Dictionary]:
	var achs: Dictionary = data.get("achievements", {})
	var out: Array[Dictionary] = []
	for def: Dictionary in ACHIEVEMENT_DEFS:
		var row := def.duplicate(true)
		row["unlocked"] = bool(achs.get(str(def["id"]), false))
		out.append(row)
	return out


func set_display_name(new_name: String) -> void:
	var clean := new_name.strip_edges().substr(0, 18)
	if clean == "":
		return
	data["display_name"] = clean
	_save_offline_profile()
	profile_updated.emit()
	var om := get_node_or_null("/root/OnlineManager")
	if om != null and om.has_method("sync_profile_name"):
		om.sync_profile_name(clean)
	if is_online:
		BackendClient.authenticate_guest(UserSettings.device_id, clean)


func record_peak_speed(kmh: int) -> void:
	var stats: Dictionary = data.get("stats", {})
	if kmh > int(stats.get("peak_speed_kmh", 0)):
		stats["peak_speed_kmh"] = kmh
		data["stats"] = stats
		_save_offline_profile()
	if kmh >= 400:
		unlock_achievement("speed_demon")


func grant_bonus_rewards(coins_gain: int, xp_gain: int, won_trophy: bool = false) -> void:
	data["coins"] = int(data.get("coins", 0)) + coins_gain
	data["xp"] = int(data.get("xp", 0)) + xp_gain
	data["level"] = 1 + int(data["xp"]) / 200
	if won_trophy:
		var stats: Dictionary = data.get("stats", {})
		stats["trophies"] = int(stats.get("trophies", 0)) + 1
		data["stats"] = stats
	_save_offline_profile()
	profile_updated.emit()


func reset_match_telemetry() -> void:
	_match_smashes = 0
	_match_drops = 0
	_match_start_unix = int(Time.get_unix_time_from_system())


func record_shot(kind: StringName) -> void:
	if kind == &"smash":
		_match_smashes += 1
		var stats: Dictionary = data.get("stats", {})
		stats["smashes"] = int(stats.get("smashes", 0)) + 1
		data["stats"] = stats
		if int(stats["smashes"]) >= 10:
			unlock_achievement("smash_master")
	elif kind == &"drop":
		_match_drops += 1
		var stats: Dictionary = data.get("stats", {})
		stats["drops"] = int(stats.get("drops", 0)) + 1
		data["stats"] = stats


func record_match_result(mode_id: String, court_id: String, score_a: int, score_b: int, won: bool) -> void:
	if won:
		unlock_achievement("first_win")
	if is_online:
		var dur := maxi(1, int(Time.get_unix_time_from_system()) - _match_start_unix)
		var res := await BackendClient.report_match(mode_id, court_id, score_a, score_b, won, _match_smashes, _match_drops, dur)
		if res["ok"] and res["data"] is Dictionary:
			# Merge server progression WITHOUT wiping local equipped hero/racket/court, custom name, unlocked items, trophies, or achievements!
			var srv := res["data"] as Dictionary
			data["level"] = maxi(int(data.get("level", 1)), int(srv.get("level", 1)))
			data["xp"] = maxi(int(data.get("xp", 0)), int(srv.get("xp", 0)))
			data["coins"] = maxi(int(data.get("coins", 0)), int(srv.get("coins", 0)))
			data["mmr"] = int(srv.get("mmr", data.get("mmr", 1000)))
			var local_stats: Dictionary = data.get("stats", {})
			var srv_stats: Dictionary = srv.get("stats", {}) if srv.get("stats", {}) is Dictionary else {}
			local_stats["matches_played"] = maxi(int(local_stats.get("matches_played", 0)) + 1, int(srv_stats.get("matches_played", 0)))
			local_stats["wins"] = maxi(int(local_stats.get("wins", 0)) + (1 if won else 0), int(srv_stats.get("wins", 0)))
			local_stats["losses"] = maxi(int(local_stats.get("losses", 0)) + (0 if won else 1), int(srv_stats.get("losses", 0)))
			local_stats["smashes"] = maxi(int(local_stats.get("smashes", 0)), int(srv_stats.get("smashes", 0)))
			local_stats["drops"] = maxi(int(local_stats.get("drops", 0)), int(srv_stats.get("drops", 0)))
			data["stats"] = local_stats
			_ensure_expanded_defaults()
			_save_offline_profile()
			profile_updated.emit()
			return

	var stats: Dictionary = data.get("stats", {})
	stats["matches_played"] = int(stats.get("matches_played", 0)) + 1
	if won:
		stats["wins"] = int(stats.get("wins", 0)) + 1
	else:
		stats["losses"] = int(stats.get("losses", 0)) + 1
	data["stats"] = stats

	var coins_gain := 75 if won else 25
	var xp_gain := 95 if won else 35
	data["coins"] = int(data.get("coins", 0)) + coins_gain
	data["xp"] = int(data.get("xp", 0)) + xp_gain
	data["level"] = 1 + int(data["xp"]) / 200
	data["mmr"] = maxi(0, int(data.get("mmr", 1000)) + (24 if won else -14))
	_save_offline_profile()
	profile_updated.emit()

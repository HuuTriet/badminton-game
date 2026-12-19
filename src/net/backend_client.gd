extends Node

# Autoload: BackendClient (FastAPI + PostgreSQL 16 + Redis on :8001)
var access_token: String = ""
var last_error: String = ""


func is_authenticated() -> bool:
	return access_token != ""


func authenticate_guest(device_id: String, display_name: String) -> Dictionary:
	var res := await _request_json(HTTPClient.METHOD_POST, "/v1/auth/guest", {
		"device_id": device_id,
		"display_name": display_name,
	}, false)
	if res["ok"]:
		access_token = str(res["data"].get("access_token", ""))
	return res


func fetch_catalog() -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/v1/catalog", {}, false)


func fetch_leaderboard(mode_id: String = "1v1", limit: int = 10) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_GET, "/v1/leaderboard?mode_id=%s&limit=%d" % [mode_id, limit], {}, false)


func purchase_item(category: String, item_id: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/v1/locker/purchase", {
		"category": category,
		"item_id": item_id,
	}, true)


func equip_item(category: String, item_id: String) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/v1/locker/equip", {
		"category": category,
		"item_id": item_id,
	}, true)


func report_match(mode_id: String, court_id: String, score_a: int, score_b: int, won: bool, smashes: int, drops: int, duration_sec: int) -> Dictionary:
	return await _request_json(HTTPClient.METHOD_POST, "/v1/matches/report", {
		"mode_id": mode_id,
		"court_id": court_id,
		"score_team_a": score_a,
		"score_team_b": score_b,
		"won": won,
		"smashes": smashes,
		"drops": drops,
		"duration_sec": duration_sec,
	}, true)


func _request_json(method: int, path: String, body: Dictionary, auth_required: bool) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 4.0
	add_child(http)

	var url := UserSettings.api_base_url.trim_suffix("/") + path
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if auth_required and access_token != "":
		headers.append("Authorization: Bearer " + access_token)

	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		last_error = "HTTP start error %d" % err
		return {"ok": false, "code": 0, "error": last_error, "data": {}}

	var completed: Array = await http.request_completed
	http.queue_free()

	var result: int = completed[0]
	var status_code: int = completed[1]
	var raw_bytes: PackedByteArray = completed[3]
	if result != HTTPRequest.RESULT_SUCCESS:
		last_error = "Backend unreachable (%d)" % result
		return {"ok": false, "code": 0, "error": last_error, "data": {}}

	var parsed: Variant = JSON.parse_string(raw_bytes.get_string_from_utf8())
	var data: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	if status_code >= 200 and status_code < 300:
		last_error = ""
		return {"ok": true, "code": status_code, "error": "", "data": data}

	last_error = str(data.get("detail", "HTTP %d" % status_code))
	return {"ok": false, "code": status_code, "error": last_error, "data": data}

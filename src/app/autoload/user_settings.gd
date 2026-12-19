extends Node

signal settings_changed

const SETTINGS_PATH := "user://badminton_settings.cfg"

var last_mode_id: StringName = &"1v1"
var sfx_enabled: bool = true
var master_volume: float = 0.65
var sfx_volume: float = 0.85
var crowd_volume: float = 0.60
var haptics_enabled: bool = true
var api_base_url: String = "http://127.0.0.1:8001"
var device_id: String = ""


func _ready() -> void:
	load_settings()
	if device_id == "":
		device_id = _generate_device_id()
		save_settings()


func _generate_device_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "bm-dev-%08x-%08x" % [rng.randi(), Time.get_unix_time_from_system()]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	last_mode_id = StringName(str(cfg.get_value("prefs", "last_mode_id", "1v1")))
	sfx_enabled = bool(cfg.get_value("prefs", "sfx_enabled", true))
	master_volume = clampf(float(cfg.get_value("prefs", "master_volume", 0.65)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("prefs", "sfx_volume", 0.85)), 0.0, 1.0)
	crowd_volume = clampf(float(cfg.get_value("prefs", "crowd_volume", 0.60)), 0.0, 1.0)
	haptics_enabled = bool(cfg.get_value("prefs", "haptics_enabled", true))
	api_base_url = str(cfg.get_value("net", "api_base_url", "http://127.0.0.1:8001"))
	device_id = str(cfg.get_value("auth", "device_id", ""))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("prefs", "last_mode_id", String(last_mode_id))
	cfg.set_value("prefs", "sfx_enabled", sfx_enabled)
	cfg.set_value("prefs", "master_volume", master_volume)
	cfg.set_value("prefs", "sfx_volume", sfx_volume)
	cfg.set_value("prefs", "crowd_volume", crowd_volume)
	cfg.set_value("prefs", "haptics_enabled", haptics_enabled)
	cfg.set_value("net", "api_base_url", api_base_url)
	cfg.set_value("auth", "device_id", device_id)
	cfg.save(SETTINGS_PATH)
	settings_changed.emit()

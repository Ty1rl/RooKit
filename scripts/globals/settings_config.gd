extends Node

const SETTINGS_PATH = "user://settings.cfg"

var master_volume: float = 1.0
var master_muted: bool = false
var preview_popped_out: bool = false


func _ready() -> void:
	_load_settings()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_master_volume()
	_save_settings()


func set_master_muted(value: bool) -> void:
	master_muted = value
	_apply_master_volume()
	_save_settings()


func set_preview_popped_out(value: bool) -> void:
	if preview_popped_out == value:
		return
	
	preview_popped_out = value
	_save_settings()


func save_window(key: String, window: Window) -> void:
	if window.mode == Window.MODE_MINIMIZED:
		return
	
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(key, "rect", Rect2i(window.position, window.size))
	config.set_value(key, "mode", window.mode)
	config.save(SETTINGS_PATH)


func load_window(key: String, window: Window) -> bool:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK or not config.has_section(key):
		return false
	
	var rect: Rect2i = config.get_value(key, "rect")
	window.size = rect.size
	# Skip the position if that monitor is no longer there.
	if DisplayServer.get_screen_from_rect(rect) != -1:
		window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
		window.position = rect.position
	window.mode = config.get_value(key, "mode")
	return true


func _apply_master_volume() -> void:
	var bus_index := AudioServer.get_bus_index("Master")
	if bus_index >= 0:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(master_volume))
		AudioServer.set_bus_mute(bus_index, master_muted)


func _save_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		config = ConfigFile.new()
	
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "master_muted", master_muted)
	config.set_value("video", "preview_popped_out", preview_popped_out)
	
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Failed to save settings!")


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		master_volume = clampf(float(config.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
		master_muted = config.get_value("audio", "master_muted", false)
		preview_popped_out = config.get_value("video", "preview_popped_out", false)
	
	_apply_master_volume()

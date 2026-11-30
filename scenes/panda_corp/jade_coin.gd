class_name JadeCoin
extends Node

signal updated(gained: float, total: float)

@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var step: float = 0.01
@export var rate: int = 60

const CONFIG_PATH = "user://jade_coin.cfg"
const SAVE_PATH = "user://jade_coin.dat"
const TEMP_SAVE_PATH = "user://jade_coin.tmp"

const SAVE_VERSION = 1
const MAX_HISTORY := 60

var gained: float = 0
var total: float = 0

var user_balances: Dictionary[String, float] = {} # Twitch ID -> coins
var history := PackedVector2Array()


func _ready() -> void:
	_load()
	_poll_loop.call_deferred()


func get_user_balance(user_id: String) -> float:
	return user_balances.get(user_id, 0.0)


func _poll_loop() -> void:
	while is_inside_tree():
		_update()
		await get_tree().create_timer(rate).timeout


func _update() -> void:
	var tick_gain := snappedf(step * punch_clock.count, step)
	gained += snappedf(tick_gain, step)
	total += snappedf(tick_gain, step)
	
	for user_id in punch_clock.users_clocked_in:
		var balance = user_balances.get(user_id, 0.0) 
		user_balances[user_id] = snappedf(balance + tick_gain, step)
	
	history.append(Vector2(Time.get_ticks_msec(), total))
	if history.size() > MAX_HISTORY:
		history.remove_at(0)
	
	updated.emit(gained, total)
	_save()


func _save() -> void:
	var data := {
		"version": SAVE_VERSION,
		"total": total,
		"user_balances": user_balances
	}
	
	var file := FileAccess.open_compressed(TEMP_SAVE_PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		push_error("JadeCoin: Failed to open save file.")
		return
	
	var success := file.store_var(data, false)
	file.close()
	
	if not success:
		push_error("JadeCoin: Failed to write save data.")
		return
	
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMP_SAVE_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		push_error("JadeCoin: Failed to replace save file.")
		return


func _load() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open_compressed(SAVE_PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file == null:
			push_error("JadeCoin: Failed to open save file.")
			return
		
		var data: Variant = file.get_var(false)
		file.close()
		
		if not data is Dictionary:
			push_error("JadeCoin: Invalid save data.")
			return
		
		if int(data.get("version", 0)) != SAVE_VERSION:
			push_error("JadeCoin: Invalid save version.")
			return
		
		total = snappedf(float(data.get("total", 0.0)), step)
		
		var saved_users: Variant = data.get("user_balances", {})
		
		if saved_users is Dictionary:
			for user_id in saved_users:
				user_balances[str(user_id)] = snappedf(float(saved_users[user_id]), step)
		
		return
	
	# Migrate the old ConfigFile if no binary save exists.
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		total = snappedf(float(config.get_value("jade_coin", "total", 0.0)), step)
		_save()

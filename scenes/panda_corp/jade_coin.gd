class_name JadeCoin
extends Node

signal updated(gained: float, total: float)

@export var gift_subscription_event: TwitchEventListener
@export var bits_used_event: TwitchEventListener
@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var step: int = 1
@export var rate: int = 60

const CONFIG_PATH = "user://jade_coin.cfg"
const SAVE_PATH = "user://jade_coin.dat"
const TEMP_SAVE_PATH = "user://jade_coin.tmp"

const SAVE_VERSION = 1
const MAX_HISTORY := 60

var gained: int = 0
var total: int = 0

var user_balances: Dictionary[String, int] = {} # Twitch ID -> coins
var history := PackedVector2Array()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _ready() -> void:
	_load()
	
	gift_subscription_event.typed_data_received.connect(_on_gift_subscription)
	bits_used_event.typed_data_received.connect(_on_bits_used)
	punch_clock.clock_in.connect(_on_clock_in)
	
	_poll_loop.call_deferred()


func get_user_balance(user_id: String) -> float:
	return user_balances.get(user_id, 0.0)


func is_subscribed(user_id: String) -> bool:
	var broadcaster: TwitchUser = await TwitchService.instance.get_current_user()
	
	var opt := TwitchGetBroadcasterSubscriptions.Opt.new()
	opt.user_id = [user_id]
	
	var response: TwitchGetBroadcasterSubscriptions.Response = await TwitchAPI.instance.get_broadcaster_subscriptions(opt, broadcaster.id)
	
	if response != null and not response.data.is_empty():
		#var sub_info = response.data[0]
		return true
		
	return false


func _on_gift_subscription(data: Variant) -> void:
	var event := data as TwitchESChannelSubscriptionGift.Event
	if event.is_anonymous:
		return
	
	var user_id: String = event.user_id
	var subscribed: bool = await is_subscribed(user_id)
	var balance = user_balances.get(user_id, 0.0)
	
	var gain := (5 * event.total) * (2 if subscribed else 1)
	user_balances[user_id] = balance + gain


func _on_bits_used(data: Variant) -> void:
	var event := data as TwitchESChannelBitsUse.Event
	
	var user_id: String = event.user_id
	var subscribed: bool = await is_subscribed(user_id)
	var balance = user_balances.get(user_id, 0.0)
	
	@warning_ignore("integer_division")
	var gain := (1 * ((event.bits / 100) % 10)) * (2 if subscribed else 1) # 1 per 100 bits
	user_balances[user_id] = balance + gain
	print(str(event.bits) + " " + str(gain))


func _on_clock_in(user_id: String, _username: String, subscribed: bool, _count: String) -> void:
	var balance = user_balances.get(user_id, 0.0) 
	user_balances[user_id] = balance + (step * 2 if subscribed else step)
	
	gained += step
	total += step
	
	updated.emit(gained, total)


func _poll_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(rate).timeout
		_update()


func _update() -> void:
	@warning_ignore("integer_division")
	var tick_gain := step + ((punch_clock.count / 100) % 10) # +1 per 100 clocked in
	
	gained += tick_gain
	total += tick_gain
	
	for user_id in punch_clock.users_clocked_in:
		var subscribed = punch_clock.users_clocked_in.get(user_id)
		var balance = user_balances.get(user_id, 0.0)
		user_balances[user_id] = balance + (tick_gain * 2 if subscribed else tick_gain)
	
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
		
		total = int(data.get("total", 0.0))
		
		var saved_users: Variant = data.get("user_balances", {})
		
		if saved_users is Dictionary:
			for user_id in saved_users:
				user_balances[str(user_id)] = int(saved_users[user_id])
		
		return
	
	# Migrate the old ConfigFile if no binary save exists.
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		total = int(config.get_value("jade_coin", "total", 0.0))
		_save()

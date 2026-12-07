class_name JadeCoin
extends Node
## 1 coin for clocking in
## 1 coin per hour while clocked in, +1 per 100 clocked in
## 5 coins per gifted sub
## 1 coin per 100 bits given
## Subs 2x all values. 5 year Subs get 3x, 10 Year 4x, 15 Year 5x, etc. 

## The BigNumber objects passed here are the live internal ones.
## Listeners should not mutate it and not store a reference.
signal updated(gained: BigNumber, total: BigNumber)

@export var gift_subscription_event: TwitchEventListener
@export var bits_used_event: TwitchEventListener
@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var step: int = 1
@export var update_rate: int = 60

const CONFIG_PATH = "user://jade_coin.cfg"
const SAVE_PATH = "user://jade_coin.dat"
const TEMP_SAVE_PATH = "user://jade_coin.tmp"

const SAVE_VERSION = 2 # v2: BigNumbers saved as [mantissa, exponent]. v1 plain ints.
const MAX_HISTORY := 60

var gained: BigNumber = _zero()
var total: BigNumber = _zero()

var user_balances: Dictionary[String, BigNumber] = {} # Twitch ID -> coins


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _ready() -> void:
	_load()
	
	gift_subscription_event.typed_data_received.connect(_on_gift_subscription)
	bits_used_event.typed_data_received.connect(_on_bits_used)
	punch_clock.clock_in.connect(_on_clock_in)
	
	_update_loop.call_deferred()


## Returns the live balance object. Don't mutate or store reference to it.
func get_user_balance(user_id: String) -> BigNumber:
	var balance: BigNumber = user_balances.get(user_id)
	return balance if balance != null else _zero()


func _on_gift_subscription(data: Variant) -> void:
	var event := data as TwitchESChannelSubscriptionGift.Event
	if event.is_anonymous:
		return
	
	var user_id: String = event.user_id
	var multiplier := _get_multiplier(user_id)
	
	var gain := (5 * event.total)
	_credit_user(user_id, gain * multiplier)
	_add_gain(gain)


func _on_bits_used(data: Variant) -> void:
	var event := data as TwitchESChannelBitsUse.Event
	
	var user_id: String = event.user_id
	var multiplier := _get_multiplier(user_id)
	
	@warning_ignore("integer_division")
	var gain := event.bits / 100  # 1 per 100 bits
	_credit_user(user_id, gain * multiplier)
	_add_gain(gain)


func _on_clock_in(user_id: String, _username: String, _subscribed: bool, _count: String) -> void:
	var multiplier := _get_multiplier(user_id)
	_credit_user(user_id, step * multiplier)
	_add_gain(step)


func _update_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(update_rate, true, false, true).timeout
		_update()


func _update() -> void:
	@warning_ignore("integer_division")
	var tick_gain := step + punch_clock.count / 100 # +1 per 100 clocked in
	
	gained.plus_equals(tick_gain)
	total.plus_equals(tick_gain)
	
	for user_id in punch_clock.users_clocked_in:
		var multiplier := _get_multiplier(user_id)
		_credit_user(user_id, tick_gain * multiplier)
	
	updated.emit(gained, total)
	_save()


## Non-sub 1x, sub 2x, 5yr 3x, 10yr 4x, 15yr 5x...
func _get_multiplier(user_id: String) -> int:
	var months: int = punch_clock.users_clocked_in.get(user_id, -1)
	if months < 0:
		return 1
	@warning_ignore("integer_division")
	return 2 + months / 60


## BigNumber.new() defaults to 1.0e0, NOT zero.
static func _zero() -> BigNumber:
	var n := BigNumber.new()
	n.mantissa = 0.0
	n.exponent = 0
	return n


func _credit_user(user_id: String, amount: int) -> void:
	var balance: BigNumber = user_balances.get(user_id)
	if balance == null:
		balance = _zero()
		user_balances[user_id] = balance
	balance.plus_equals(amount)


func _add_gain(amount: int) -> void:
	gained.plus_equals(amount)
	total.plus_equals(amount)
	updated.emit(gained, total)


## store_var can't serialize objects, so save the raw parts.
static func _pack(n: BigNumber) -> Array:
	return [n.mantissa, n.exponent]


## Accepts [mantissa, exponent] (v2) or a plain int/float (v1 saves, old config).
static func _unpack(value: Variant) -> BigNumber:
	var n := _zero()
	if value is Array and value.size() == 2:
		n.mantissa = float(value[0])
		n.exponent = int(value[1])
		n.normalize()
	elif value is int or value is float:
		n.plus_equals(value)
	return n


func _save() -> void:
	var packed_balances := {}
	for user_id in user_balances:
		packed_balances[user_id] = _pack(user_balances[user_id])
	
	var data := {
		"version": SAVE_VERSION,
		"total": _pack(total),
		"user_balances": packed_balances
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
		
		var version := int(data.get("version", 0))
		if version < 1 or version > SAVE_VERSION:
			push_error("JadeCoin: Invalid save version.")
			return
		
		total = _unpack(data.get("total", 0))
		
		var saved_users: Variant = data.get("user_balances", {})
		
		if saved_users is Dictionary:
			for user_id in saved_users:
				user_balances[str(user_id)] = _unpack(saved_users[user_id])
		
		return
	
	# Migrate the old ConfigFile if no binary save exists.
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		total = _unpack(config.get_value("jade_coin", "total", 0.0))
		_save()

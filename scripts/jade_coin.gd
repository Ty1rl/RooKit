class_name JadeCoin
extends Node
## 1 coin for clocking in
## 1 coin per hour while clocked in, +1 per 100 clocked in
## 5 coins per gifted sub
## 1 coin per 100 bits given
## Subs 2x all values. 5 year Subs get 3x, 10 Year 4x, 15 Year 5x, etc. 

## The Big objects passed here are the live internal ones.
## Listeners should not mutate it and not store a reference.
signal total_updated(total: Big, gained: Big)
signal user_balance_updated(balance: Big, gained: int)

@export var gift_subscription_event: TwitchEventListener
@export var bits_used_event: TwitchEventListener
@export var stream_status: StreamStatus
@export var punch_clock: PunchClock
@export var update_rate: int = 3600
@export var autosave_rate: int = 360

const CONFIG_PATH := "user://jade_coin.cfg"
const SAVE_PATH := "user://jade_coin.dat"
const TEMP_SAVE_PATH := "user://jade_coin.tmp"

const SAVE_VERSION := 3 ## v3: adds user_history. v2: Big saved as [mantissa, exponent]. v1 plain ints.
const MAX_USER_HISTORY := 2 ## Balance snapshots kept per user. 2 is the minimum.

const SHORT_SCALE_SUFFIXES: Array[String] = [
	"K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid",
	"Sxd", "Spd", "Ocd", "Nod", "Vg", "Uvg", "Dvg", "Tvg", "Qavg", "Qivg", "Sxvg", "Spvg", "Ocvg", "Novg",
	"Tg", "Utg", "Dtg", "Ttg", "Qatg", "Qitg", "Sxtg", "Sptg", "Octg", "Notg", "Qag", "Uqag", "Dqag", "Tqag",
	"Qaqag", "Qiqag", "Sxqag", "Spqag", "Ocqag", "Noqag", "Qig", "Uqig", "Dqig", "Tqig", "Qaqig", "Qiqig", "Sxqig"
]

var gained: Big = Big.new(0)
var total: Big = Big.new(0)

var user_balances: Dictionary[String, Big] = {} ## user_id -> coins
var user_history: Dictionary[String, PackedFloat64Array] = {} ## user_id -> balance snapshots flattened as [mantissa, exponent,...]

var _tick_timer := Timer.new() ## Runs only while live, restarts fresh each stream.


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


func _ready() -> void:
	for i in range(SHORT_SCALE_SUFFIXES.size()):
		Big.suffixes_aa[i + 1] = SHORT_SCALE_SUFFIXES[i]
	
	_load()
	
	gift_subscription_event.typed_data_received.connect(_on_gift_subscription)
	bits_used_event.typed_data_received.connect(_on_bits_used)
	punch_clock.clock_in.connect(_on_clock_in)
	stream_status.stream_online.connect(_on_stream_online)
	stream_status.stream_offline.connect(_on_stream_offline)
	
	_tick_timer.wait_time = update_rate
	_tick_timer.ignore_time_scale = true
	_tick_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_tick_timer.timeout.connect(_on_tick)
	add_child(_tick_timer)
	if stream_status.is_live:
		_tick_timer.start()
	
	_autosave_loop.call_deferred()


## Returns the live balance object. Don't mutate or store reference to it.
func get_user_balance(user_id: String) -> Big:
	var balance: Big = user_balances.get(user_id)
	return balance if balance != null else Big.new(0)


## Coins gained during the most recent clock-in.
func get_current_gain(user_id: String) -> Big:
	var latest := _snapshot_at(user_id, 0)
	return get_user_balance(user_id).minus(latest) if latest else Big.new(0)


## Coins gained since the previous clock-in.
func get_previous_gain(user_id: String) -> Big:
	var previous := _snapshot_at(user_id, 1)
	return _snapshot_at(user_id, 0).minus(previous) if previous else Big.new(0)


func _on_stream_online() -> void:
	_tick_timer.start()


func _on_stream_offline() -> void:
	_tick_timer.stop()
	_save()


func _on_gift_subscription(data: Variant) -> void:
	if not stream_status.is_live:
		return
	var event := data as TwitchESChannelSubscriptionGift.Event
	if not event.is_anonymous:
		var gain := _credit_user(event.user_id, 5 * event.total)
		_update_total(gain)


func _on_bits_used(data: Variant) -> void:
	if not stream_status.is_live:
		return
	var event := data as TwitchESChannelBitsUse.Event
	@warning_ignore("integer_division")
	var gain := _credit_user(event.user_id, event.bits / 100) # 1 per 100 bits
	_update_total(gain)


func _on_clock_in(user_id: String, _username: String, _subscribed: bool, _count: String) -> void:
	if not stream_status.is_live:
		return
	_record_history(user_id)
	var gain := _credit_user(user_id, 1)
	_update_total(gain)


func _on_tick() -> void:
	@warning_ignore("integer_division")
	var tick_gain := 1 + punch_clock.count / 100 # +1 per 100 clocked in
	
	var gain: int = 0
	for user_id in punch_clock.users_clocked_in:
		gain += _credit_user(user_id, tick_gain)
	
	_update_total(gain)


func _autosave_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(autosave_rate, true, false, true).timeout
		_save()


func _credit_user(user_id: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var balance: Big = user_balances.get(user_id)
	var gain: int = amount * _multiplier(user_id)
	if balance == null:
		balance = Big.new(0)
		user_balances[user_id] = balance
	balance.plusEquals(gain)
	user_balance_updated.emit(balance, gain)
	return gain


func _update_total(amount: int) -> void:
	if amount <= 0:
		return
	gained.plusEquals(amount)
	total.plusEquals(amount)
	total_updated.emit(total, gained)


## Non-sub 1x, sub 2x, 5yr 3x, 10yr 4x, 15yr 5x...
func _multiplier(user_id: String) -> int:
	var months: int = punch_clock.users_clocked_in.get(user_id, -1)
	@warning_ignore("integer_division")
	return 1 if months < 0 else 2 + months / 60


## Convert history snapshot to a new Big.
func _snapshot_at(user_id: String, index: int) -> Big:
	var history: PackedFloat64Array = user_history.get(user_id, PackedFloat64Array())
	var i := index * 2
	if i + 1 >= history.size():
		return null
	return Big.new(history[i], int(history[i + 1]))


## Pushes a snapshot of the user's balance to the front of their history, dropping the oldest beyond MAX_USER_HISTORY.
func _record_history(user_id: String) -> void:
	var balance := get_user_balance(user_id)
	var history: PackedFloat64Array = user_history.get(user_id, PackedFloat64Array())
	if history.size() >= MAX_USER_HISTORY * 2:
		history.resize(MAX_USER_HISTORY * 2 - 2)
	history.insert(0, float(balance.exponent))
	history.insert(0, balance.mantissa)
	user_history[user_id] = history


## store_var can't serialize objects, so save the raw parts.
static func _pack(n: Big) -> Array:
	return [n.mantissa, n.exponent]


## Accepts [mantissa, exponent] (v2) or a plain int/float (v1 saves, old config).
static func _unpack(value: Variant) -> Big:
	if value is Array and value.size() == 2:
		return Big.new(float(value[0]), int(value[1]))
	if value is int or value is float:
		return Big.new(value)
	return Big.new(0)


func _save() -> void:
	var packed_balances := {}
	for user_id in user_balances:
		packed_balances[user_id] = _pack(user_balances[user_id])
	
	var data := {
		"version": SAVE_VERSION,
		"total": _pack(total),
		"user_balances": packed_balances,
		"user_history": user_history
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
		
		var saved_history: Variant = data.get("user_history", {})
		if saved_history is Dictionary:
			for user_id in saved_history:
				if saved_history[user_id] is PackedFloat64Array:
					user_history[str(user_id)] = saved_history[user_id]
		
		return
	
	# Migrate the old ConfigFile if no binary save exists.
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		total = _unpack(config.get_value("jade_coin", "total", 0.0))
		_save()

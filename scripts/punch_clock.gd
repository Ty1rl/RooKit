class_name PunchClock
extends Node

signal clock_in(user_id: String, username: String, subscribed: bool, count: String)

@export var twitch_chat: TwitchChat
@export var stream_status: StreamStatus
@export var trigger_string: String = "rooSit"
@export_group("Debug")
@export var debug_fill := false
@export var debug_fill_rate: float = 1.0

var users_clocked_in: Dictionary[String, int] = {} # user_id, months subscribed

var count: int = 0

var _num_regex := RegEx.new()


func _ready() -> void:
	_num_regex.compile("(?<!^)(?=(\\d{3})+$)")
	twitch_chat.message_received.connect(_on_chat_message_received)
	stream_status.stream_online.connect(_on_stream_online)
	
	if debug_fill:
		_debug_loop()


func _on_stream_online() -> void:
	users_clocked_in.clear()
	count = 0


func _on_chat_message_received(chat_message: TwitchChatMessage) -> void:
	if not stream_status.is_live:
		return
	
	if trigger_string not in chat_message.message.text:
		return
	
	if _clocked_in(chat_message):
		return
	
	count += 1
	
	var user_id := chat_message.chatter_user_id
	var subscribed := _is_subed(chat_message)
	var formated_username := await format_username(chat_message)
	var formated_count := format_count(count)
	
	clock_in.emit(user_id, formated_username, subscribed, formated_count)


func format_count(value: int) -> String:
	var text := str(value)
	text = _num_regex.sub(text, ",", true)
	return "[b]" + text + "[/b]"


func format_username(chat_message: TwitchChatMessage) -> String:
	# Get all badges from the user that sends the message
	var badges_dict : Dictionary = await chat_message.get_badges(TwitchMediaLoader.instance)
	var badges : Array[SpriteFrames] = []
	badges.assign(badges_dict.values())
	
	# Start creating the message to show
	var formated_username : String = ""
	# The sprite effect needs unique ids for every sprite that it manages
	var badge_id : int = 0
	# Add all badges to the message
	for badge: SpriteFrames in badges:
		formated_username += "[sprite id='b-%s']%s[/sprite]" % [badge_id, badge.resource_path]
		badge_id += 1
	# Add the user with its color to the message
	formated_username += "[color=%s]%s[/color] " % [chat_message.get_color(), chat_message.chatter_user_name]
	return formated_username


func _clocked_in(chat_message: TwitchChatMessage) -> bool:
	var user_id: String = chat_message.chatter_user_id
	if users_clocked_in.has(user_id):
		return true
	
	users_clocked_in[user_id] = _sub_months(chat_message)
	return false


func _is_subed(chat_message: TwitchChatMessage) -> bool:
	for badge in chat_message.badges:
		if badge.set_id == "subscriber" or badge.set_id == "founder":
			return true
	return false


func _sub_teir(chat_message: TwitchChatMessage) -> int:
	for badge in chat_message.badges:
		if badge.set_id == "subscriber" or badge.set_id == "founder":
			var sub_teir: String = badge.id
			return int(sub_teir)
	return -1


func _sub_months(chat_message: TwitchChatMessage) -> int:
	for badge in chat_message.badges:
		if badge.set_id == "subscriber" or badge.set_id == "founder":
			return int(badge.info)
	return -1


func _debug_loop():
	const _test_names: Array = ["12345", "123456789", "123456789_12345", "123456789_123456789", "123456789_123456789_12345"]
	
	while is_inside_tree():
		await get_tree().create_timer(debug_fill_rate, true, false, true).timeout
		if not stream_status.is_live:
			continue
		count += 1
		var formated_count := format_count(count)
		clock_in.emit("0", _test_names.pick_random(), false, formated_count)

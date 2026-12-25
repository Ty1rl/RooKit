class_name  StreamStatus
extends Node

signal stream_online
signal stream_offline
signal stream_stats_updated(stats: Dictionary)
signal api_status_changed(connected: bool)

@export var main: Node
@export var stream_online_event: TwitchEventListener
@export var stream_offline_event: TwitchEventListener
@export var poll_rate: int = 60
@export_group("Debug")
@export var overwrite_user_id: String
@export var force_live := false

const OFFLINE_STATS := {
	"is_live": false,
	"viewer_count": 0,
	"title": "",
	"game_name": "",
	"started_at": "",
	"stream_id": ""
}
const MAX_HISTORY := 60
const MAX_MISMATCHES := 3 ## Polls in a row that must disagree with is_live before overrides it

var viewer_history := PackedVector2Array()
var current_user_id: String
var is_live := false
var api_connected := false

var _twitch_api: TwitchAPI
var _poll_timer := Timer.new()
var _mismatches := 0


func _ready() -> void:
	stream_online_event.typed_data_received.connect(_on_stream_online)
	stream_offline_event.typed_data_received.connect(_on_stream_offline)
	
	await main.twitch_connected
	
	var service = TwitchService.instance
	_twitch_api = service.api
	
	var user: TwitchUser = await service.get_current_user()
	if user == null:
		push_error("StreamStatus: Could not retrieve Twitch user.")
		return
	
	current_user_id = user.id
	
	if not overwrite_user_id.is_empty():
		current_user_id = overwrite_user_id
	
	_poll_timer.wait_time = poll_rate
	_poll_timer.ignore_time_scale = true
	_poll_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_poll_timer.timeout.connect(_poll)
	add_child(_poll_timer)
	
	var live = await refresh_stream_stats() # Catch stream if already live
	if live == true or force_live:
		_on_stream_online(null)
	
	_poll_timer.start()


func _poll() -> void:
	var live = await refresh_stream_stats()
	if live == null or live == is_live or force_live:
		_mismatches = 0
		return
	
	_mismatches += 1
	if _mismatches < MAX_MISMATCHES:
		return
	
	if live:
		_on_stream_online(null)
	else:
		_on_stream_offline(null)


## Returns true if live, false if offline, null if the request failed
func refresh_stream_stats() -> Variant:
	var response = await _twitch_api.request("/streams?user_id=%s" % current_user_id, HTTPClient.METHOD_GET)
	if response.error or response.response_code != 200:
		printerr("StreamStatus: Twitch API request failed: %s" % response.response_code)
		_set_api_connected(false)
		return null
	
	var payload = JSON.parse_string(response.response_data.get_string_from_utf8())
	if typeof(payload) != TYPE_DICTIONARY:
		printerr("StreamStatus: Invalid Twitch API response.")
		_set_api_connected(false)
		return null
	
	_set_api_connected(true)
	
	var streams: Array = payload.get("data", [])
	var stream: Dictionary = streams[0] if not streams.is_empty() else {}
	var stats := {
		"is_live": is_live,
		"viewer_count": int(stream.get("viewer_count", 0)),
		"title": stream.get("title", ""),
		"game_name": stream.get("game_name", ""),
		"started_at": stream.get("started_at", ""),
		"stream_id": stream.get("id", "")
	}
	
	if not stream.is_empty():
		viewer_history.append(Vector2(Time.get_ticks_msec() / (1000.0 * poll_rate), stats["viewer_count"]))
		if viewer_history.size() > MAX_HISTORY:
			viewer_history.remove_at(0)
	
	stream_stats_updated.emit(stats)
	return not stream.is_empty()


func _set_api_connected(connected: bool) -> void:
	if api_connected == connected:
		return
	api_connected = connected
	api_status_changed.emit(connected)


func get_current_viewer_count(user_id: String) -> int:
	var opt := TwitchGetStreams.Opt.new()
	opt.user_id = [user_id]
	
	var response: TwitchGetStreams.Response = await TwitchAPI.instance.get_streams(opt)
	if response == null or response.data.is_empty():
		return 0
		
	return response.data[0].viewer_count


func _on_stream_online(_data: Variant) -> void:
	_mismatches = 0
	if is_live:
		return
	is_live = true
	viewer_history.clear()
	stream_online.emit()
	_poll_timer.start()
	refresh_stream_stats()


func _on_stream_offline(_data: Variant) -> void:
	_mismatches = 0
	if not is_live:
		return
	is_live = false
	stream_offline.emit()
	stream_stats_updated.emit(OFFLINE_STATS.duplicate())

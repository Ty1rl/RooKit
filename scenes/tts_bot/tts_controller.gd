extends Control

const PLAY = preload("uid://d0qo8rjhqjwv3")
const PAUSE = preload("uid://dwiemhkxefpb6")


@export var tts_bot: TTSBot
@export var upcoming_count := 1
@export var history_count := 1

@onready var play_button: Button = %PlayButton
@onready var history_label: RichTextLabel = %HistoryLabel
@onready var pending_label: RichTextLabel = %PendingLabel

var _queue: TTSQueue


func _ready() -> void:
	if not tts_bot:
		printerr("TTSController: tts bot not set")
		return
	
	_queue = tts_bot.queue
	
	_queue.changed.connect(_refresh)
	_refresh()
	
	_queue.set_paused(true)


func _refresh() -> void:
	pending_label.text = "Next:\n" + _format(_queue.get_pending(upcoming_count))
	history_label.text = "Previous:\n" + _format(_queue.get_history(history_count))


func _format(messages: Array) -> String:
	var lines := PackedStringArray()
	for m: TTSMessage in messages:
		lines.append("%s: %s" % [m.username, m.text])
	return "-" if lines.is_empty() else "\n".join(lines)


func _on_stop_button_pressed() -> void:
	_queue.skip()
	play_button.button_pressed = false


func _on_play_button_toggled(toggled_on: bool) -> void:
	_queue.set_paused(!toggled_on)
	
	if toggled_on:
		play_button.icon = PAUSE
	else:
		play_button.icon = PLAY


func _on_skip_button_pressed() -> void:
	_queue.skip()

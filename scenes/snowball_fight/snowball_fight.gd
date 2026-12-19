extends Node3D

const UNIT = preload("uid://b4261qhujyn3j")

@export var red_trigger: String = "rooSnowR"
@export var blue_trigger: String = "rooSnowL"
@export var twitch_chat: TwitchChat
@export var director: GameDirector
@export var fill_with_bots := false

@onready var red_queue: PathQueue3D = %RedQueue
@onready var blue_queue: PathQueue3D = %BlueQueue
@onready var sfx_player: AudioStreamPlayer = %SFXPlayer
@onready var score_label: RichTextLabel = %ScoreLabel
@onready var winner_label: RichTextLabel = %WinnerLabel
@onready var countdown_label: RichTextLabel = %CountdownLabel
@onready var start_button: Button = %StartButton

@onready var _mode := director.mode as TeamsMode

var _in_round: bool = false
var _users_joined: Dictionary[String, bool] = {} # user_id, filler


func _ready() -> void:
	twitch_chat.message_received.connect(_on_chat_message_received)
	
	if _mode is RealtimeMode:
		_mode.roster_changed.connect(_update_score)
	
	if fill_with_bots:
		_fill_bots()


func _on_chat_message_received(chat_message: TwitchChatMessage) -> void:
	var team := _team_from_text(chat_message.message.text)
	if team == -1:
		return
	
	var user_id := chat_message.chatter_user_id
	if _joined(user_id):
		return
	
	var username := chat_message.chatter_user_name
	_mode.join(team, username, user_id)
	match team:
		TeamsMode.RED: red_queue.enqueue(UNIT, 30, {"username": username, "team": team})
		TeamsMode.BLUE: blue_queue.enqueue(UNIT, 30, {"username": username, "team": team})
	
	_update_score()


func _on_speed_slider_value_changed(value: float) -> void:
	director.play_speed = value


func _on_start_button_pressed() -> void:
	director.advance()


func _on_auto_check_box_toggled(toggled_on: bool) -> void:
	director.auto_advance = toggled_on
	start_button.disabled = toggled_on


func _on_game_director_round_started(_round_number: int) -> void:
	winner_label.visible = false
	countdown_label.visible = false
	_in_round = true
	_update_score()


func _on_game_director_break_started(seconds: float) -> void:
	_countdown_popup(seconds)


func _on_game_director_round_ended(winning_team: int) -> void:
	_update_score()
	_in_round = false
	_winner_popup(winning_team)
	_reset_joined()


func _on_game_board_unit_spawned(unit: Unit) -> void:
	match unit.team:
		TeamsMode.RED: red_queue.despawn_front(1)
		TeamsMode.BLUE: blue_queue.despawn_front(1)


func _team_from_text(text: String) -> int:
	for word in text.split(" ", false):
		if word == red_trigger:
			return TeamsMode.RED
		if word == blue_trigger:
			return TeamsMode.BLUE
	return -1


func _joined(user_id: String) -> bool:
	if _users_joined.has(user_id):
		return true
	
	_users_joined[user_id] = true
	return false


func _winner_popup(winning_team: int) -> void:
	winner_label.visible = true
	
	sfx_player.pitch_scale = randf_range(0.5, 1.5)
	sfx_player.play()
	
	if winning_team == TeamsMode.RED:
		winner_label.text = "[rainbow][shake][b][i]%s[/i][/b][/shake][/rainbow]" % "Red Wins!"
	elif winning_team == TeamsMode.BLUE:
		winner_label.text = "[rainbow][shake][b][i]%s[/i][/b][/shake][/rainbow]" % "Blue Wins!"
	else:
		winner_label.text = "[rainbow][shake][b][i]%s[/i][/b][/shake][/rainbow]" % "Draw!"
	
	if _mode is not RealtimeMode:
		await get_tree().create_timer(1.5).timeout
		winner_label.visible = false


func _countdown_popup(seconds: float) -> void:
	countdown_label.visible = true
	var tween := create_tween()
	var left := seconds
	while left > 0.0:
		var number := ceili(left)
		tween.tween_callback(func() -> void:
			countdown_label.text = "[b][i]%d[/i][/b]" % number
			countdown_label.pivot_offset = countdown_label.size / 2.0
			countdown_label.scale = Vector2.ONE * 1.3
			countdown_label.create_tween().tween_property(countdown_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)
		tween.tween_interval(left - (number - 1)) # time until the next whole number
		left = number - 1
	
	tween.tween_callback(countdown_label.hide)


func _update_score() -> void:
	if director.round_number == 0: # lobby before the first round only
		score_label.text = "[b]%d - %d[/b]" % [_mode.queued_count(TeamsMode.BLUE), _mode.queued_count(TeamsMode.RED)]
	elif not _in_round: # hold final score between rounds
		return
	elif _mode is RealtimeMode:
		score_label.text = "[b]%d - %d[/b]" % [_mode.remaining(TeamsMode.BLUE), _mode.remaining(TeamsMode.RED)]
	else:
		score_label.text = "[b]%d - %d[/b]" % [director.scores.get(TeamsMode.BLUE, 0), director.scores.get(TeamsMode.RED, 0)]


## Anyone who already deployed can re-join. Anyone still queued keeps their place and stays blocked.
func _reset_joined() -> void:
	_users_joined.clear()
	for user_id: String in _mode.queued_ids():
		_users_joined[user_id] = true
	if fill_with_bots:
		_fill_bots()


func _reset() -> void:
	red_queue.despawn_front(_mode.pending(TeamsMode.RED).size())
	blue_queue.despawn_front(_mode.pending(TeamsMode.BLUE).size())
	_mode.clear_lobby()
	_users_joined.clear()
	if fill_with_bots:
		_fill_bots()


func _fill_bots() -> void:
	for i in _mode.units_per_team * 80:
		_mode.join(TeamsMode.RED, "red_%d" % i,  "red_%d" % i)
		red_queue.enqueue(UNIT, 30, {"username": "red_%d" % i, "team": TeamsMode.RED})
	
	for i in _mode.units_per_team * 40:
		_mode.join(TeamsMode.BLUE, "blue_%d" % i, "blue_%d" % i)
		blue_queue.enqueue(UNIT, 30, {"username": "blue_%d" % i, "team": TeamsMode.BLUE})
	
	_update_score()

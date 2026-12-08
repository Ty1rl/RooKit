extends Node3D

@export var director: GameDirector
@export var fill_with_bots := false

@onready var _red_pending_label: RichTextLabel = %RedPendingLabel
@onready var _blue_pending_label: RichTextLabel = %BluePendingLabel
@onready var red_remaining_label: RichTextLabel = %RedRemainingLabel
@onready var blue_remaining_label: RichTextLabel = %BlueRemainingLabel
@onready var score_label: RichTextLabel = %ScoreLabel
@onready var winner_label: RichTextLabel = %WinnerLabel
@onready var sfx_player: AudioStreamPlayer = %SFXPlayer

@onready var _mode := director.mode as TeamsMode

var _red_wins: int = 0
var _blue_wins: int = 0


func _ready() -> void:
	if fill_with_bots:
		director.round_started.connect(_fill_bots.unbind(1))
		_fill_bots()


func _on_red_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.RED, from_username, info.user_id, args)
	_update_pending()


func _on_blue_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.BLUE, from_username, info.user_id, args)
	_update_pending()


func _on_start_button_pressed() -> void:
	director.force_round()


func _on_speed_slider_value_changed(value: float) -> void:
	director.play_speed = value


func _on_game_director_round_started(_round_number: int) -> void:
	_update_pending()


func _on_game_director_round_ended(winner_team: int) -> void:
	match winner_team:
		TeamsMode.RED: _red_wins += 1
		TeamsMode.BLUE: _blue_wins += 1
	
	score_label.text = "[b]%d - %d[/b]" % [_blue_wins, _red_wins]
	_winner_popup(winner_team)
	
	if _red_wins < _blue_wins:
		_mode.first_turn = TeamsMode.FirstTurn.FIXED
		_mode.first_team = TeamsMode.RED
	else:
		_mode.first_turn = TeamsMode.FirstTurn.FIXED
		_mode.first_team = TeamsMode.BLUE


func _winner_popup(winner_team: int) -> void:
	winner_label.visible = true
	
	sfx_player.pitch_scale = randf_range(0.5, 1.5)
	sfx_player.play()
	
	if winner_team == TeamsMode.RED:
		_red_wins += 1
		winner_label.text = "[rainbow][shake][b][i]%s[/i][/b][/shake][/rainbow]" % "Red Wins!"
	else:
		_blue_wins += 1
		winner_label.text = "[rainbow][shake][b][i]%s[/i][/b][/shake][/rainbow]" % "Blue Wins!"
	
	await get_tree().create_timer(1.5).timeout
	winner_label.visible = false


func _update_pending() -> void:
	var red_pending := _mode._lobby[TeamsMode.RED]
	var blue_pending := _mode._lobby[TeamsMode.BLUE]
	
	_red_pending_label.text = ""
	for user_id in red_pending.keys().slice(0, 8):
		var request: TeamsMode.Request = red_pending.get(user_id)
		_red_pending_label.text += "[b]%s[/b]\n" % request.username
	
	_blue_pending_label.text = ""
	for user_id in blue_pending.keys().slice(0, 8):
		var request: TeamsMode.Request = blue_pending.get(user_id)
		_blue_pending_label.text += "[b]%s[/b]\n" % request.username
	
	red_remaining_label.text = "[b]+%d[/b]\n" % (red_pending.size() - 8) if red_pending.size() > 8 else ""
	blue_remaining_label.text = "[b]+%d[/b]\n" % (blue_pending.size() - 8) if blue_pending.size() > 8 else ""


func _fill_bots() -> void:
	for i in _mode.units_per_team * 4:
		_mode.join(TeamsMode.RED, "red_%d" % i,  "red_%d" % i)
		_mode.join(TeamsMode.BLUE, "blue_%d" % i, "blue_%d" % i)

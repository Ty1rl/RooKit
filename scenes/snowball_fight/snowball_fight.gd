extends Node3D

const UNIT = preload("uid://b4261qhujyn3j")

@export var director: GameDirector
@export var fill_with_bots := false

@onready var red_queue: PathQueue3D = %RedQueue
@onready var blue_queue: PathQueue3D = %BlueQueue
@onready var _red_pending_label: RichTextLabel = %RedPendingLabel
@onready var _blue_pending_label: RichTextLabel = %BluePendingLabel
@onready var red_remaining_label: RichTextLabel = %RedRemainingLabel
@onready var blue_remaining_label: RichTextLabel = %BlueRemainingLabel
@onready var score_label: RichTextLabel = %ScoreLabel
@onready var winner_label: RichTextLabel = %WinnerLabel
@onready var sfx_player: AudioStreamPlayer = %SFXPlayer

@onready var _mode := director.mode as TeamsMode


func _ready() -> void:
	if _mode is RealtimeMode:
		_mode.roster_changed.connect(_on_roster_changed)
	
	if fill_with_bots:
		director.round_started.connect(_fill_bots.unbind(1))
		_fill_bots()


func _on_red_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.RED, from_username, info.user_id, args)
	red_queue.enqueue(UNIT, 30, {"username": from_username, "team": TeamsMode.RED})
	_update_pending()


func _on_blue_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.BLUE, from_username, info.user_id, args)
	blue_queue.enqueue(UNIT, 30, {"username": from_username, "team": TeamsMode.BLUE})
	_update_pending()


func _on_speed_slider_value_changed(value: float) -> void:
	director.play_speed = value


func _on_game_director_round_started(_round_number: int) -> void:
	_update_pending()


func _on_game_director_round_ended(winning_team: int) -> void:
	score_label.text = "[b]%d - %d[/b]" % [director.scores.get(TeamsMode.BLUE), director.scores.get(TeamsMode.RED)]
	_winner_popup(winning_team)


func _on_game_board_unit_killed(_killer: Unit, victim: Unit) -> void:
	match victim.team:
		TeamsMode.RED: red_queue.despawn_front(1)
		TeamsMode.BLUE: blue_queue.despawn_front(1)


func _on_roster_changed() -> void:
	_update_pending()
	score_label.text = "[b]%d - %d[/b]" % [_mode.remaining(TeamsMode.BLUE), _mode.remaining(TeamsMode.RED)]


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


func _update_pending() -> void:
	var red_pending := _mode.pending(TeamsMode.RED)
	var blue_pending := _mode.pending(TeamsMode.BLUE)
	
	_red_pending_label.text = ""
	for request: TeamsMode.Request in red_pending.slice(0, 8):
		_red_pending_label.text += "[b]%s[/b]\n" % request.username
	
	_blue_pending_label.text = ""
	for request: TeamsMode.Request in blue_pending.slice(0, 8):
		_blue_pending_label.text += "[b]%s[/b]\n" % request.username
	
	red_remaining_label.text = "[b]+%d[/b]\n" % (red_pending.size() - 8) if red_pending.size() > 8 else ""
	blue_remaining_label.text = "[b]+%d[/b]\n" % (blue_pending.size() - 8) if blue_pending.size() > 8 else ""


func _fill_bots() -> void:
	for i in _mode.units_per_team * 40:
		red_queue.enqueue(UNIT, 30, {"username": "red_%d" % i, "team": TeamsMode.RED})
		blue_queue.enqueue(UNIT, 30, {"username": "red_%d" % i, "team": TeamsMode.BLUE})
		_mode.join(TeamsMode.RED, "red_%d" % i,  "red_%d" % i)
		_mode.join(TeamsMode.BLUE, "blue_%d" % i, "blue_%d" % i)

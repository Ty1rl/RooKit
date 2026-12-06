extends Node3D

@export var director: GameDirector
@export var fill_with_bots := false

@onready var _mode := director.mode as TeamsMode


func _ready() -> void:
	if fill_with_bots:
		director.round_started.connect(_fill_bots.unbind(1))
		_fill_bots()


func _on_red_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.RED, from_username, info.user_id, args)


func _on_blue_team_command_received(from_username: String, info: TwitchCommandInfo, args: PackedStringArray) -> void:
	_mode.join(TeamsMode.BLUE, from_username, info.user_id, args)


func _on_start_button_pressed() -> void:
	director.force_round()


func _fill_bots() -> void:
	for i in _mode.units_per_team:
		_mode.join(TeamsMode.RED, "red_%d" % i, "red_%d" % i)
		_mode.join(TeamsMode.BLUE, "blue_%d" % i, "blue_%d" % i)

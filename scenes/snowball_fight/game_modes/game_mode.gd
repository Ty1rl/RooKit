@abstract
class_name GameMode
extends Resource
## Base class for match behavior. Extend it and override spawn_units() and act().

@export var rounds := 3
@export var points_per_kill := 1
@export var points_per_round_win := 10


## Create the round's units. Use board.add_child, board.add_unit, set Unit.team and return them.
func spawn_units(_board: GameBoard) -> Array[Unit]:
	return []


## Called every tick for each living unit. This is the behavior all units follow.
func act(_unit: Unit) -> void:
	pass


## Called every tick with the living units while the round is running.
## By default every unit acts at once. Override for turn-based rules.
func tick(alive: Array[Unit]) -> void:
	for unit in alive:
		act(unit)


func is_round_over(alive: Array[Unit]) -> bool:
	return _teams_of(alive).size() <= 1


## Unit.NO_TEAM for a draw.
func winner(alive: Array[Unit]) -> int:
	var teams := _teams_of(alive)
	return teams[0] if teams.size() == 1 else Unit.NO_TEAM


func _teams_of(units: Array[Unit]) -> Array[int]:
	var teams: Array[int] = []
	for unit in units:
		if not teams.has(unit.team):
			teams.append(unit.team)
	
	return teams

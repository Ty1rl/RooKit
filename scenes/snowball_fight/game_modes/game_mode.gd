@abstract
class_name GameMode
extends Resource
## Base class for match behavior. Extend it and override spawn_units() and tick().

@export var rounds := 3 ## 0 = unlimited
@export var points_per_kill := 1
@export var points_per_round_win := 10


## Create the round's units with GameBoard.spawn_unit() and return them.
@abstract func spawn_units(board: GameBoard) -> Array[Unit]


## Called every director tick with the living units while the round is running.
@abstract func tick(alive: Array[Unit]) -> void


## Return false to hold the next round, e.g. while waiting for players.
func can_start_round(_force := false) -> bool:
	return true


func is_round_over(alive: Array[Unit]) -> bool:
	return _teams_of(alive).size() <= 1


## Points the round's winner earns.
func round_points(_team: int, _alive: Array[Unit]) -> int:
	return points_per_round_win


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

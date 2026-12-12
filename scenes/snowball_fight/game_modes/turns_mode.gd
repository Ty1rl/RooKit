class_name TurnsMode
extends TeamsMode
## Two teams deploy on opposite sides of the board and take turns, one unit at a time.
## A turn is an attack on the nearest enemy followed by a move toward the nearest enemy.
## The next turn starts on the next director tick, so seconds_per_tick acts as a poll interval.

enum TurnStyle {
	ALTERNATING, ## Teams swap after every unit.
	VOLLEY, ## One team's units all go, then the other's.
}
enum FirstTurn {FIXED, ALTERNATE, RANDOM}

signal turn_started(unit: Unit, target: Unit)
signal turn_ended(unit: Unit)
signal active_team_changed(team: int)
signal first_team_chosen(team: int)

@export_group("Turns")
@export var turn_style := TurnStyle.ALTERNATING
@export var first_turn := FirstTurn.ALTERNATE
@export_range(0, 1) var first_team := BLUE

var _unit: Unit ## Whose turn it is. May be freed if it died mid-turn, so check is_instance_valid().
var _in_turn := false
var _steps: Array[Callable] = [] ## What is left of this turn. A step returns true once it has put the unit to work.
var _queue: Array = [] ## Units still to act this cycle. Untyped because entries can be freed.
var _active_team := Unit.NO_TEAM
var _first_team := BLUE
var _rounds_started := 0


func spawn_units(board: GameBoard) -> Array[Unit]:
	_reset(board)
	
	var units: Array[Unit] = []
	for team: int in [BLUE, RED]:
		units.append_array(_spawn_team(board, team))
	for unit in units:
		unit.state_changed.connect(_on_unit_state_changed.bind(unit))
	return units


func tick(alive: Array[Unit]) -> void:
	if _in_turn:
		return
	
	var unit := _next_unit(alive)
	if unit:
		_begin_turn(unit)


func _spawn_team(board: GameBoard, team: int) -> Array[Unit]:
	var lobby := _lobby[team]
	var requests: Array[Request] = []
	for user_id: String in lobby.keys().slice(0, units_per_team):
		requests.append(lobby[user_id])
		lobby.erase(user_id)
	
	var rows := _layout(board, team)
	var free: Array[Vector2i] = []
	for row in rows:
		free.append_array(row)
	
	var units: Array[Unit] = []
	for rank in 3:  # exact cells win contested spots over row-only requests, then anywhere
		for request in requests:
			if request.rank() != rank or free.is_empty():
				continue
			var cell := _pick_cell(board.grid, rows, free, request)
			free.erase(cell)
			units.append(board.spawn_unit(unit_scene, cell, team, request.username))
	
	if units.size() < requests.size():
		push_warning("TurnsMode: team %d zone has no room for %d units." % [team, requests.size() - units.size()])
	return units


## The requested cell, else the nearest free one. Row-only picks a random free cell in the row.
func _pick_cell(grid: HexGrid, rows: Array[Array], free: Array[Vector2i], request: Request) -> Vector2i:
	if request.row.is_empty():
		return free.pick_random()
	
	var last := rows.size() - 1
	var row: Array = rows[{"f": 0, "m": last >> 1, "b": last}[request.row]]
	if request.column >= 1 and request.column <= row.size():
		var wanted: Vector2i = row[request.column - 1]
		return wanted if free.has(wanted) else grid.closest(free, wanted)
	
	var open := row.filter(free.has)
	return open.pick_random() if not open.is_empty() else grid.closest(free, row[row.size() >> 1])


func _reset(board: GameBoard) -> void:
	board.friendly_fire = friendly_fire
	_in_turn = false
	_unit = null
	_steps.clear()
	_queue.clear()
	_active_team = Unit.NO_TEAM
	_first_team = _pick_first_team()
	_rounds_started += 1
	first_team_chosen.emit(_first_team)


func _pick_first_team() -> int:
	match first_turn:
		FirstTurn.ALTERNATE:
			return (first_team + _rounds_started) % 2
		FirstTurn.RANDOM:
			return randi() % 2
		_:
			return first_team % 2


func _next_unit(alive: Array[Unit]) -> Unit:
	for _pass in 2:  # a second pass refills the queue if every queued unit has died
		if _queue.is_empty():
			_refill_queue(alive)
		while not _queue.is_empty():
			var candidate: Variant = _queue.pop_front()
			if is_instance_valid(candidate) and candidate.is_standing():
				return candidate
	
	return null


## Queues every living unit once, in the order given by turn_style and the round's first team.
func _refill_queue(alive: Array[Unit]) -> void:
	var by_team: Array[Array] = [[], []]
	for unit in alive:  # spawn order
		by_team[unit.team].append(unit)
	
	var order: Array[int] = [_first_team, 1 - _first_team]
	match turn_style:
		TurnStyle.VOLLEY:
			for team in order:
				_queue.append_array(by_team[team])
		TurnStyle.ALTERNATING:
			for i in maxi(by_team[BLUE].size(), by_team[RED].size()):
				for team in order:
					if i < by_team[team].size():
						_queue.append(by_team[team][i])


func _begin_turn(unit: Unit) -> void:
	_unit = unit
	_in_turn = true
	
	if unit.team != _active_team:
		_active_team = unit.team
		active_team_changed.emit(unit.team)
	
	var target := unit.board.nearest_enemy(unit)
	turn_started.emit(unit, target)
	_steps = [_attack.bind(unit), _move.bind(unit)]
	_advance()


## Runs the next step once the unit is free again. Called whenever the unit goes idle or dies.
func _advance() -> void:
	if not _in_turn:
		return
	
	if not is_instance_valid(_unit) or _unit.state == Unit.State.DEAD:
		_end_turn()
	elif _unit.can_act():
		while not _steps.is_empty():
			if _steps.pop_front().call():
				return  # wait for the unit to finish it
		_end_turn()


func _end_turn() -> void:
	var unit: Unit = _unit if is_instance_valid(_unit) else null
	_in_turn = false
	_unit = null
	turn_ended.emit(unit)


func _on_unit_state_changed(_from: Unit.State, to: Unit.State, unit: Unit) -> void:
	if unit == _unit and (to == Unit.State.IDLE or to == Unit.State.DEAD):
		_advance.call_deferred()

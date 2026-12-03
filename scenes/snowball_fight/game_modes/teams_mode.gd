class_name TeamsMode
extends GameMode
## Teams deploy on separate sides of the board and take turns, one unit at a time.
## Each turn a unit attacks the nearest enemy, waits for the hit, then hops toward its nearest enemy.
## The next turn starts on the next director tick, so seconds_per_tick acts as a poll interval.

enum DeployAxis {LEFT_RIGHT, TOP_BOTTOM}
enum TurnStyle {
	ALTERNATING, ## Each team throws one unit at a time.
	VOLLEY ## Each team's units throw all at once.
	}
enum FirstTurn {FIXED, ALTERNATE, RANDOM}
enum Phase {NONE, ATTACK, MOVE}

signal turn_started(unit: Unit, target: Unit)
signal turn_ended(unit: Unit) ## unit is null if it died during its own turn.
signal active_team_changed(team: int)
signal first_team_chosen(team: int)

@export var unit_scene: PackedScene
@export_range(2, 4) var team_count := 2
@export_range(1, 16) var units_per_team := 8
@export_group("Deployment")
@export var deploy_axis := DeployAxis.LEFT_RIGHT
@export_range(0, 4) var deploy_gap := 1
@export_group("Turns")
@export var turn_style := TurnStyle.ALTERNATING
@export var first_turn := FirstTurn.ALTERNATE
@export var first_team := 0
@export_range(0, 6) var move_range := 1
@export_group("Rules")
@export var friendly_fire := false

var _phase := Phase.NONE
var _unit: Unit  ## Whose turn it is. May be freed if it died mid-turn, so check is_instance_valid().
var _impact_pending := false
var _queue: Array = []  ## Units still to act this cycle. Untyped because entries can be freed.
var _team_order: Array[int] = []
var _active_team := Unit.NO_TEAM
var _opening := true
var _rounds_started := 0


func spawn_units(board: GameBoard) -> Array[Unit]:
	_reset(board)
	
	var units: Array[Unit] = []
	for team in team_count:
		var cells := _zone_cells(board, team)
		cells.shuffle()
		if cells.size() < units_per_team:
			push_warning("TeamsMode: team %d zone only has %d cells for %d units." % [team, cells.size(), units_per_team])
		
		for i in mini(units_per_team, cells.size()):
			var unit: Unit = unit_scene.instantiate()
			unit.team = team
			board.add_child(unit)
			board.add_unit(unit, cells[i])
			units.append(unit)
	
	return units


func tick(alive: Array[Unit]) -> void:
	if _phase != Phase.NONE:  # Wait till all units had a turn
		return
	
	var unit := _next_unit(alive)
	if unit:
		_start_turn(unit)


## Hops up to move_range cells to the empty cell closest to the nearest enemy.
## Only moves if that gets strictly closer. Returns false if the unit did not move.
func move_toward_nearest_enemy(unit: Unit) -> bool:
	var target := unit.board.nearest_enemy(unit)
	if target == null:
		return false
	
	var grid := unit.board.grid
	var best_distance := grid.distance(unit.hex, target.hex)
	var best: Array[Vector2i] = []
	for cell in unit.board.empty_hexes():
		if grid.distance(unit.hex, cell) > move_range:
			continue
		var d := grid.distance(cell, target.hex)
		if d < best_distance:
			best_distance = d
			best = [cell]
		elif d == best_distance and not best.is_empty():
			best.append(cell)
	
	return not best.is_empty() and unit.move_to(best.pick_random())


func _reset(board: GameBoard) -> void:
	board.friendly_fire = friendly_fire
	if not board.cell_hit.is_connected(_on_cell_hit):
		board.cell_hit.connect(_on_cell_hit)
	
	_phase = Phase.NONE
	_unit = null
	_impact_pending = false
	_queue.clear()
	_active_team = Unit.NO_TEAM
	_opening = true
	
	var start := _pick_first_team()
	_rounds_started += 1
	_team_order.clear()
	for i in team_count:
		_team_order.append((start + i) % team_count)
	first_team_chosen.emit(start)


func _pick_first_team() -> int:
	match first_turn:
		FirstTurn.ALTERNATE:
			return (first_team + _rounds_started) % team_count
		FirstTurn.RANDOM:
			return randi() % team_count
		_:
			return first_team % team_count


## Empty cells in the team's strip of the board.
func _zone_cells(board: GameBoard, team: int) -> Array[Vector2i]:
	var left_right := deploy_axis == DeployAxis.LEFT_RIGHT
	var length := board.grid.columns if left_right else board.grid.rows
	
	@warning_ignore("integer_division")
	var low := length * team / team_count
	@warning_ignore("integer_division")
	var high := length * (team + 1) / team_count
	
	if team > 0:
		low += deploy_gap
	if team < team_count - 1:
		high -= deploy_gap
	
	var cells: Array[Vector2i] = []
	for hex in board.empty_hexes():
		var line := (hex.x + (hex.y >> 1)) if left_right else hex.y  # offset column, same as HexGrid.is_valid
		if line >= low and line < high:
			cells.append(hex)
	
	return cells


func _next_unit(alive: Array[Unit]) -> Unit:
	for _pass in 2:  # a second pass refills the queue if every queued unit has died
		if _queue.is_empty():
			_refill_queue(alive)
		while not _queue.is_empty():
			var candidate: Variant = _queue.pop_front()
			if is_instance_valid(candidate) and candidate.is_standing():
				return candidate
	
	return null


## Queues every living unit once, in the order given by turn_style and the round's team order.
func _refill_queue(alive: Array[Unit]) -> void:
	var sorted := alive.duplicate()
	sorted.sort_custom(func(a: Unit, b: Unit) -> bool: return a.get_instance_id() < b.get_instance_id())
	
	var by_team: Dictionary[int, Array] = {}
	for unit: Unit in sorted:
		if not by_team.has(unit.team):
			by_team[unit.team] = []
		by_team[unit.team].append(unit)
	
	match turn_style:
		TurnStyle.VOLLEY:
			for team in _team_order:
				var units: Array = by_team.get(team, [])
				_queue.append_array(units)
		TurnStyle.ALTERNATING:
			var longest := 0
			for units: Array in by_team.values():
				longest = maxi(longest, units.size())
			for i in longest:
				for team in _team_order:
					var units: Array = by_team.get(team, [])
					if i < units.size():
						_queue.append(units[i])
	
	_opening = false


func _start_turn(unit: Unit) -> void:
	_unit = unit
	_phase = Phase.ATTACK
	
	if unit.team != _active_team:
		_active_team = unit.team
		active_team_changed.emit(unit.team)
	
	var target := unit.board.nearest_enemy(unit)
	turn_started.emit(unit, target)
	
	unit.state_changed.connect(_on_unit_state_changed)
	if not _attack(unit, target):
		_advance()  # nothing to attack, so go straight to moving


## Melee if an enemy is adjacent, otherwise throw. Returns false if neither was possible.
func _attack(unit: Unit, target: Unit) -> bool:
	if unit.melee and unit.melee.strike_adjacent():
		return true
	if target and unit.attack.throw_at(target.hex):
		_impact_pending = true
		return true
	return false


func _on_unit_state_changed(_from: Unit.State, to: Unit.State) -> void:
	if to == Unit.State.IDLE or to == Unit.State.DEAD:
		_advance.call_deferred()


## Only one projectile is ever in flight, so the first landing after a throw is that throw's.
func _on_cell_hit(_hex: Vector2i, _occupant: Unit) -> void:
	if _impact_pending:
		_impact_pending = false
		_advance.call_deferred()


## Moves the turn along whenever something it was waiting on has happened.
func _advance() -> void:
	if _phase == Phase.NONE:
		return
	if not is_instance_valid(_unit) or _unit.state == Unit.State.DEAD:
		_end_turn()
		return
	
	match _phase:
		Phase.ATTACK:
			if _impact_pending or not _unit.can_act():
				return  # still waiting for the projectile or the recovery
			_phase = Phase.MOVE
			if move_range <= 0 or not move_toward_nearest_enemy(_unit):
				_end_turn()
		Phase.MOVE:
			if _unit.can_act():
				_end_turn()


func _end_turn() -> void:
	var unit: Unit = _unit if is_instance_valid(_unit) else null
	if unit and unit.state_changed.is_connected(_on_unit_state_changed):
		unit.state_changed.disconnect(_on_unit_state_changed)
	
	_phase = Phase.NONE
	_unit = null
	_impact_pending = false
	turn_ended.emit(unit)

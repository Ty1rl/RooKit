class_name TeamsMode
extends GameMode
## Two teams deploy on opposite sides of the board and take turns, one unit at a time.
## A turn is an attack on the nearest enemy followed by a move toward the nearest enemy.
## The next turn starts on the next director tick, so seconds_per_tick acts as a poll interval.
##TODO Split this class up

const BLUE := 0
const RED := 1

enum DeployAxis {LEFT_RIGHT, TOP_BOTTOM}
enum TurnStyle {
	ALTERNATING, ## Teams swap after every unit.
	VOLLEY, ## One team's units all go, then the other's.
}
enum FirstTurn {FIXED, ALTERNATE, RANDOM}

signal turn_started(unit: Unit, target: Unit)
signal turn_ended(unit: Unit) ## unit is null if it died during its own turn.
signal active_team_changed(team: int)
signal first_team_chosen(team: int)

@export var unit_scene: PackedScene
@export_range(1, 16) var units_per_team := 8
@export_range(1, 16) var min_units_per_team := 8 ## Both teams need this many queued to auto-start.
@export var friendly_fire := false
@export_group("Deployment")
@export var deploy_axis := DeployAxis.LEFT_RIGHT
@export_range(0, 4) var deploy_gap := 1 ## Lines kept clear on each side of the midline.
@export_group("Turns")
@export var turn_style := TurnStyle.ALTERNATING
@export var first_turn := FirstTurn.ALTERNATE
@export_range(0, 1) var first_team := BLUE
@export_range(0, 6) var move_range := 1

var _lobby: Array[Dictionary] = [{}, {}] ## Per team, user_id -> Request in join order.
var _unit: Unit ## Whose turn it is. May be freed if it died mid-turn, so check is_instance_valid().
var _in_turn := false
var _steps: Array[Callable] = [] ## What is left of this turn. A step returns true once it has put the unit to work.
var _queue: Array = [] ## Units still to act this cycle. Untyped because entries can be freed.
var _active_team := Unit.NO_TEAM
var _first_team := BLUE
var _rounds_started := 0


## A chatter's place in the lobby. Row is "f", "m", "b" or "" for anywhere.
## Column 1 is the first cell in the row's order, "" is anywhere in the row.
class Request:
	var username := ""
	var row := ""
	var column := -1
	
	## 0 = exact cell, 1 = row only, 2 = anywhere. Lower ranks are placed first.
	func rank() -> int:
		if row.is_empty():
			return 2
		return 1 if column == -1 else 0


## Queues a chatter for the next round. Joining again replaces their old entry, even on the other team.
## args are the chat command arguments: a row letter and optional column, as "f5" or "f 5".
func join(team: int, username: String, user_id: String, args := PackedStringArray()) -> void:
	var request := Request.new()
	request.username = username
	
	if not args.is_empty():
		var text := args[0].to_lower()
		
		if text.length() > 0 and text.substr(0, 1) in ["f", "m", "b"]:
			request.row = text.substr(0, 1)
			
			var column_text := text.substr(1)
			if column_text.is_empty() and args.size() > 1:
				column_text = args[1]
			
			if column_text.is_valid_int():
				var column := int(column_text)
				if column >= 1 and column <= 8:
					request.column = column
	
	_lobby[team][user_id] = request
	
	if team == BLUE and _lobby[RED].has(user_id):
		_lobby[RED].erase(user_id)
	elif team == RED and _lobby[BLUE].has(user_id):
		_lobby[BLUE].erase(user_id)


func can_start_round(force := false) -> bool:
	var blue := mini(_lobby[BLUE].size(), units_per_team)
	var red := mini(_lobby[RED].size(), units_per_team)
	if force:
		return blue > 0 and red > 0
	return blue == red and blue >= mini(min_units_per_team, units_per_team)


func spawn_units(board: GameBoard) -> Array[Unit]:
	_reset(board)
	
	var units: Array[Unit] = []
	for team: int in [BLUE, RED]:
		units.append_array(_spawn_team(board, team))
	return units


func tick(alive: Array[Unit]) -> void:
	if _in_turn:
		return
	
	var unit := _next_unit(alive)
	if unit:
		_begin_turn(unit)

#region Deployment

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
			var unit := board.spawn_unit(unit_scene, cell, team, request.username)
			unit.state_changed.connect(_on_unit_state_changed.bind(unit))
			units.append(unit)
	
	if units.size() < requests.size():
		push_warning("TeamsMode: team %d zone has no room for %d units." % [team, requests.size() - units.size()])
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


## The team's zone as lines across the deploy axis. Index 0 is the line nearest the enemy.
## Within a line cells run bottom to top on screen for LEFT_RIGHT, right to left for TOP_BOTTOM.
func _layout(board: GameBoard, team: int) -> Array[Array]:
	var bounds := _zone_bounds(board.grid, team)
	var lines: Dictionary[int, Array] = {}
	for cell in board.grid.all_hexes():
		var line := _line_of(cell)
		if line >= bounds.x and line < bounds.y:
			lines.get_or_add(line, []).append(cell)
	
	var order := lines.keys()
	order.sort()
	if team == BLUE:
		order.reverse()  # blue deploys on the low side, so its front is the highest line
	
	var vertical := deploy_axis == DeployAxis.LEFT_RIGHT
	var result: Array[Array] = []
	for line: int in order:
		var cells: Array = lines[line]
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var pa := _screen(board, a)
			var pb := _screen(board, b)
			return pa.y > pb.y if vertical else pa.x > pb.x
		)
		result.append(cells)
	return result


func _line_of(cell: Vector2i) -> int:
	return (cell.x + (cell.y >> 1)) if deploy_axis == DeployAxis.LEFT_RIGHT else cell.y  # offset column, as HexGrid.is_valid


## Lines [x, y) of the team's strip. deploy_gap is kept clear on each side of the midline.
func _zone_bounds(grid: HexGrid, team: int) -> Vector2i:
	var length := grid.columns if deploy_axis == DeployAxis.LEFT_RIGHT else grid.rows
	var middle := length >> 1
	return Vector2i(0, middle - deploy_gap) if team == BLUE else Vector2i(middle + deploy_gap, length)


## Where the cell appears on screen. Falls back to world X/Z if there is no camera.
func _screen(board: GameBoard, cell: Vector2i) -> Vector2:
	var world := board.to_global(board.grid.hex_to_local(cell))
	var camera := board.get_viewport().get_camera_3d()
	return camera.unproject_position(world) if camera else Vector2(world.x, world.z)

#endregion
#region Turns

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
	_steps = [_attack.bind(target), _move]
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


## First attack in range wins. Returns false if none could fire.
func _attack(target: Unit) -> bool:
	return target != null and _unit.attacks.any(func(attack: Attack) -> bool: return attack.perform(target.hex))


## Moves up to move_range cells to the open cell closest to the nearest enemy.
## Only moves if that gets strictly closer. Returns false if the unit did not move.
func _move() -> bool:
	var board := _unit.board
	var target := board.nearest_enemy(_unit)
	if move_range <= 0 or target == null:
		return false
	
	var open: Array[Vector2i] = []
	for cell in board.grid.within(_unit.hex, move_range):
		if board.is_empty(cell):
			open.append(cell)
	if open.is_empty():
		return false
	
	var best := board.grid.closest(open, target.hex)
	return board.grid.distance(best, target.hex) < board.grid.distance(_unit.hex, target.hex) and _unit.move_to(best)


func _on_unit_state_changed(_from: Unit.State, to: Unit.State, unit: Unit) -> void:
	if unit == _unit and (to == Unit.State.IDLE or to == Unit.State.DEAD):
		_advance.call_deferred()

#endregion

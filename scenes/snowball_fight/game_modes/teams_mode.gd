@abstract
class_name TeamsMode
extends GameMode
## Base for modes where two teams fill from a chat lobby and deploy on opposite sides of the board.

const BLUE := 0
const RED := 1

enum DeployAxis {LEFT_RIGHT, TOP_BOTTOM}

@export var unit_scene: PackedScene
@export_range(1, 16) var units_per_team := 8
@export_range(1, 16) var min_units_per_team := 8 ## Both teams need this many queued to auto-start.
@export var friendly_fire := false
@export_range(0, 6) var move_range := 1
@export_group("Deployment")
@export var deploy_axis := DeployAxis.LEFT_RIGHT
@export_range(0, 4) var deploy_gap := 1 ## Lines kept clear on each side of the midline.

var _lobby: Array[Dictionary] = [{}, {}] ## Per team, user_id -> Request in join order.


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


## The team's queued requests in join order.
func pending(team: int) -> Array[Request]:
	var result: Array[Request] = []
	result.assign(_lobby[team].values())
	return result


func queued_count(team: int) -> int:
	return _lobby[team].size()


## user_ids currently queued on either team.
func queued_ids() -> Array:
	return _lobby[BLUE].keys() + _lobby[RED].keys()


func clear_lobby() -> void:
	for queue in _lobby:
		queue.clear()


func can_start_round(force := false) -> bool:
	var blue := mini(_lobby[BLUE].size(), units_per_team)
	var red := mini(_lobby[RED].size(), units_per_team)
	if force:
		return blue > 0 and red > 0
	return mini(blue, red) >= mini(min_units_per_team, units_per_team)

#region Layout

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
			var pa := board.grid.hex_to_local(a)
			var pb := board.grid.hex_to_local(b)
			return pa.z > pb.z if vertical else pa.x > pb.x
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

#endregion
#region Actions

## First attack that can fire at its best target in range. Returns false if none could.
func _attack(unit: Unit) -> bool:
	for attack in unit.attacks:
		var target := unit.board.best_target(unit, attack.max_range)
		if target and attack.perform(target.hex):
			return true
	return false


## Moves up to move_range cells to the open cell closest to the best target.
## Only moves if that gets strictly closer. Returns false if the unit did not move.
func _move(unit: Unit) -> bool:
	var board := unit.board
	var target := board.best_target(unit)
	if move_range <= 0 or target == null:
		return false
	
	var open: Array[Vector2i] = []
	for cell in board.grid.within(unit.hex, move_range):
		if board.is_empty(cell):
			open.append(cell)
	if open.is_empty():
		return false
	
	var best := board.grid.closest(open, target.hex)
	return board.grid.distance(best, target.hex) < board.grid.distance(unit.hex, target.hex) and unit.move_to(best)

#endregion

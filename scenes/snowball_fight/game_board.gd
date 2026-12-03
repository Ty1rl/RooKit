class_name GameBoard
extends Node3D
## Owns the grid layout and tracks which Unit occupies each cell.

## occupant is null for an empty cell.
signal cell_hit(hex: Vector2i, occupant: Unit)

@export var grid := HexGrid.new()

var friendly_fire := true

var _occupants: Dictionary[Vector2i, Unit] = {}


func is_empty(hex: Vector2i) -> bool:
	return grid.is_valid(hex) and not _occupants.has(hex)


func empty_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for hex in grid.all_hexes():
		if not _occupants.has(hex):
			result.append(hex)
	
	return result


## Registers a unit on an empty cell. The cell is freed automatically when the unit leaves the tree.
func add_unit(unit: Unit, hex: Vector2i) -> bool:
	if not is_empty(hex):
		return false
	
	_occupants[hex] = unit
	unit.hex = hex
	unit.position = grid.hex_to_local(hex)
	unit.tree_exiting.connect(_on_unit_exiting.bind(unit), CONNECT_ONE_SHOT)
	
	return true


## Frees the unit's current cell and reserves a new one. The unit animates itself.
func move_unit(unit: Unit, hex: Vector2i) -> bool:
	if not is_empty(hex):
		return false
	
	_occupants.erase(unit.hex)
	_occupants[hex] = unit
	unit.hex = hex
	return true


## Units that are alive.
func units() -> Array[Unit]:
	var result: Array[Unit] = []
	for unit: Unit in _occupants.values():
		if unit.state != Unit.State.DEAD:
			result.append(unit)
	
	return result


## Immediately frees every unit and projectile.
func clear() -> void:
	for child in get_children():
		if child is Unit or child is Projectile:
			child.free()


## Nearest other standing unit by hex distance. Null if no other units. Ties are broken randomly.
func nearest_unit(to: Unit, enemies_only := false) -> Unit:
	var candidates := _occupants.values()
	candidates.shuffle()
	
	var nearest: Unit
	var best := INF
	
	for unit: Unit in candidates:
		if unit == to or not unit.is_standing():
			continue
		if enemies_only and unit.team == to.team:
			continue
		var d := grid.distance(to.hex, unit.hex)
		if d < best:
			nearest = unit
			best = d
	
	return nearest


## Nearest standing unit on a different team. Null if there are none.
func nearest_enemy(to: Unit) -> Unit:
	return nearest_unit(to, true)


## Damages whoever is standing on the cell right now if any and reports the hit.
## A unit still travelling to the cell has reserved it but is not hit.
func hit_cell(hex: Vector2i, damage: int, attacker_team := Unit.NO_TEAM) -> void:
	var occupant: Unit = _occupants.get(hex)
	if occupant and not occupant.is_standing():
		occupant = null
	if occupant and not friendly_fire and occupant.team == attacker_team:
		occupant = null  # lands harmlessly, reported as an empty cell
	if occupant:
		occupant.take_damage(damage, attacker_team)
	cell_hit.emit(hex, occupant)


func _on_unit_exiting(unit: Unit) -> void:
	_occupants.erase(unit.hex)

class_name GameBoard
extends Node3D
## Owns the grid layout, creates units and tracks which Unit occupies each cell.

## occupant is null for an empty cell.
signal cell_hit(hex: Vector2i, occupant: Unit)
signal unit_spawned(unit: Unit)
signal unit_killed(killer: String, victim: String)

@export var grid := HexGrid.new()

@onready var audio: AudioStreamPlayer = $BoardAudio

var friendly_fire := true

var _occupants: Dictionary[Vector2i, Unit] = {}


func is_empty(hex: Vector2i) -> bool:
	return grid.is_valid(hex) and not _occupants.has(hex)


func get_occupant(hex: Vector2i) -> Unit:
	return _occupants.get(hex)


## Instantiates a unit on an empty cell, or returns null if the cell is taken.
## The cell is freed automatically when the unit leaves the tree.
func spawn_unit(scene: PackedScene, hex: Vector2i, team: int, username: String) -> Unit:
	if not is_empty(hex):
		return null
	
	var unit: Unit = scene.instantiate()
	unit.board = self
	unit.team = team
	unit.username = username
	unit.hex = hex
	unit.position = grid.hex_to_local(hex)
	unit.tree_exiting.connect(_on_unit_exiting.bind(unit), CONNECT_ONE_SHOT)
	_occupants[hex] = unit
	add_child(unit)
	unit_spawned.emit(unit)
	return unit


## Frees the unit's current cell and reserves a new one. The unit animates itself.
func move_unit(unit: Unit, hex: Vector2i) -> bool:
	if not is_empty(hex):
		return false
	
	_occupants.erase(unit.hex)
	_occupants[hex] = unit
	unit.hex = hex
	return true


## Units that are alive, in spawn order.
func units() -> Array[Unit]:
	var result: Array[Unit] = []
	for child in get_children():
		var unit := child as Unit
		if unit and unit.state != Unit.State.DEAD:
			result.append(unit)
	
	return result


## Immediately frees every unit and projectile.
func clear() -> void:
	for child in get_children():
		if child is Unit or child is Projectile:
			child.free()


## The standing enemy with the lowest distance minus aggro within max_range cells (0 = unlimited).
## Null if there is none. Ties are broken randomly.
func best_target(unit: Unit, max_range := 0) -> Unit:
	var best: Unit = null
	var best_score := INF
	var ties := 1
	for candidate: Unit in _occupants.values():
		if candidate.team == unit.team or not candidate.is_standing():
			continue
		var distance := grid.distance(unit.hex, candidate.hex)
		if max_range > 0 and distance > max_range:
			continue
		var score := distance - candidate.aggro
		if score < best_score:
			best = candidate
			best_score = score
			ties = 1
		elif score == best_score:
			ties += 1
			if randi() % ties == 0:
				best = candidate
	return best


## Nearest other standing unit by hex distance. Null if there are none. Ties are broken randomly.
func nearest_unit(to: Unit, enemies_only := false) -> Unit:
	var cells: Array[Vector2i] = []
	for unit: Unit in _occupants.values():
		if unit != to and unit.is_standing() and not (enemies_only and unit.team == to.team):
			cells.append(unit.hex)
	
	return _occupants[grid.closest(cells, to.hex)] if not cells.is_empty() else null


## Nearest standing unit on a different team. Null if there are none.
func nearest_enemy(to: Unit) -> Unit:
	return nearest_unit(to, true)


## Damages whoever is standing on the cell right now if any and reports the hit.
## A unit still travelling to the cell has reserved it but is not hit.
func hit_cell(hex: Vector2i, damage: int, attacker_team := Unit.NO_TEAM, attacker: Unit = null) -> void:
	var occupant: Unit = _occupants.get(hex)
	
	if occupant and (not occupant.is_standing() or (not friendly_fire and occupant.team == attacker_team)):
		occupant = null  # lands harmlessly, reported as an empty cell
	if occupant and occupant.dodge():
		occupant = null  # dodged, same as a harmless landing
	if occupant:
		occupant.take_damage(damage, attacker_team, attacker)
	
	if occupant == null:
		audio.pitch_scale = randf_range(0.5, 1.5)
		audio.play()
		
	cell_hit.emit(hex, occupant)


func _on_unit_exiting(unit: Unit) -> void:
	_occupants.erase(unit.hex)

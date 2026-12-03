class_name FreeForAllMode
extends GameMode
## Every unit is its own team.
## Each tick every unit attacks the nearest unit. Melee if it is adjacent otherwise a throw.
## then hops to a random empty cell.
## Last unit standing wins the round.

@export var unit_scene: PackedScene
@export var unit_count := 4
# Keep these below the director's seconds_per_tick.
@export var max_throw_delay := 0.5
@export var max_move_delay := 0.5


func spawn_units(board: GameBoard) -> Array[Unit]:
	var cells := board.empty_hexes()
	cells.shuffle()
	
	var units: Array[Unit] = []
	for team in unit_count:
		var unit: Unit = unit_scene.instantiate()
		unit.team = team
		board.add_child(unit)
		board.add_unit(unit, cells[team])
		units.append(unit)
	
	return units


func act(unit: Unit) -> void:
	_after(unit, randf_range(0.0, max_throw_delay), _attack.bind(unit))
	_after(unit, randf_range(0.0, max_move_delay), _move.bind(unit))


## Runs action after delay seconds.
func _after(unit: Unit, delay: float, action: Callable) -> void:
	unit.create_tween().tween_callback(action).set_delay(delay)


func _attack(unit: Unit) -> void:
	if unit.melee == null or not unit.melee.strike_adjacent():
		unit.attack.throw_at_nearest()


func _move(unit: Unit) -> void:
	var empty := unit.board.empty_hexes()
	if not empty.is_empty():
		unit.move_to(empty.pick_random())

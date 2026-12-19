class_name RealtimeMode
extends TeamsMode
## No turns and no rounds. Every unit acts as soon as it is free, and reinforcements from the lobby
## keep each team at units_per_team on the board. A team loses once it has no units on the board
## and nobody queued.

## Something about the queues or the units on the board changed.
signal roster_changed

@export_range(0.0, 5.0) var spawn_delay := 0.1 ## Seconds between a team's reinforcements.
@export_range(0.0, 1.0) var boost_dead_zone := 0.25 ## Strength gap needed before boosts start fading in.
@export_range(0.0, 1.0) var boost_full_gap := 0.5 ## Strength gap needed for full level boosts. 0.5 = 2:1
@export var strength_per_level := 0.5 ## How much a unit's level adds toward team strength.

var _board: GameBoard
var _lines: Array[Array] = [[], []] ## Per team, from _layout(). The last line is the back line.
var _cooling: Array[bool] = [false, false]
var _boost_credit: Array[float] = [0.0, 0.0] ## Average boost per team. 0.5 means every second unit gets +1.
var _snapshot: Array[int] = []


func _init() -> void:
	points_per_kill = 0  # the round's score is the winner's remaining units


## Row and column requests don't apply, units always spawn on the back line.
func join(team: int, username: String, user_id: String, _args := PackedStringArray()) -> void:
	super(team, username, user_id)


func spawn_units(board: GameBoard) -> Array[Unit]:
	_board = board
	board.friendly_fire = friendly_fire
	_cooling = [false, false]
	_boost_credit = [0.0, 0.0]
	_snapshot.clear()
	
	var units: Array[Unit] = []
	for team: int in [BLUE, RED]:
		_lines[team] = _layout(board, team)
		for i in units_per_team:  # fills the back line first, then spills forward
			var unit := _deploy(team, _lines[team].size())
			if unit:
				units.append(unit)
	return units


func tick(alive: Array[Unit]) -> void:
	alive.shuffle()  # nobody gets first pick of contested cells
	var count: Array[int] = [0, 0]
	for unit in alive:
		count[unit.team] += 1
		if unit.can_act():
			_act(unit)
	
	for team: int in [BLUE, RED]:
		if not _cooling[team] and count[team] < units_per_team and _deploy(team, 1) != null:
			_cooling[team] = true
			_board.get_tree().create_timer(spawn_delay).timeout.connect(func() -> void: _cooling[team] = false)
	
	_check_roster()


func is_round_over(_alive: Array[Unit]) -> bool:
	return remaining(BLUE) == 0 or remaining(RED) == 0


func winner(_alive: Array[Unit]) -> int:
	var blue := remaining(BLUE)
	var red := remaining(RED)
	if blue > 0 and red == 0:
		return BLUE
	return RED if red > 0 and blue == 0 else Unit.NO_TEAM


func round_points(team: int, _alive: Array[Unit]) -> int:
	return remaining(team)


## Units queued plus units alive on the board.
func remaining(team: int) -> int:
	var count: int = _lobby[team].size()
	for unit in _board.units():
		if unit.team == team:
			count += 1
	return count


## Each unit alternates attack and move, falling back to the other when one isn't possible.
func _act(unit: Unit) -> void:
	var attacked: bool = unit.get_meta(&"attacked", false)
	if attacked and _move(unit):
		attacked = false
	elif _attack(unit):
		attacked = true
	elif _move(unit):
		attacked = false
	unit.set_meta(&"attacked", attacked)


## Spawns the next queued chatter on a free cell of the back line, or up to depth lines forward.
## Returns null if the queue is empty or those lines are full.
func _deploy(team: int, depth: int) -> Unit:
	var queue: Dictionary = _lobby[team]
	var open := _open_cells(team, depth)
	if queue.is_empty() or open.is_empty():
		return null
	
	var user_id: String = queue.keys()[0]
	var request: Request = queue[user_id]
	queue.erase(user_id)
	var cell: Vector2i = open.pick_random()
	var unit := _board.spawn_unit(unit_scene, cell, team, request.username)
	if unit:
		_boost_credit[team] += _boost_levels(team)
		var levels := int(_boost_credit[team])
		if levels > 0:
			_boost_credit[team] -= levels
			unit.level_up(levels)
	return unit


## Average levels a new spawn should get based on how far behind in strength the team is.
## Scales on a log curve: 2:1 = +1, 4:1 = +2, 8:1 = +3.
func _boost_levels(team: int) -> float:
	var own := _strength(team)
	var other := _strength(1 - team)
	if other <= 0.0:
		return 0.0
	var gap := 1.0 - own / other
	if gap <= boost_dead_zone:
		return 0.0
	var fade := clampf(inverse_lerp(boost_dead_zone, boost_full_gap, gap), 0.0, 1.0)
	var ratio := other / maxf(own, 0.01)
	var levels := log(ratio) / log(2)
	return maxf(levels, 0.0) * fade


## Queued chatters count as 1 each. Living units count more the higher their level.
func _strength(team: int) -> float:
	var total := float(_lobby[team].size())
	for unit in _board.units():
		if unit.team == team and unit.state != Unit.State.DEAD:
			total += 1.0 + unit.level * strength_per_level
	return total


func _open_cells(team: int, depth: int) -> Array:
	var lines := _lines[team]
	for i in mini(depth, lines.size()):
		var open: Array = lines[lines.size() - 1 - i].filter(_board.is_empty)
		if not open.is_empty():
			return open
	return []


func _check_roster() -> void:
	var snapshot: Array[int] = [_lobby[BLUE].size(), _lobby[RED].size(), remaining(BLUE), remaining(RED)]
	if snapshot != _snapshot:
		_snapshot = snapshot
		roster_changed.emit()
